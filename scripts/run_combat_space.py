"""Record paired combat takes and summarize the per-frame measurements."""

import argparse
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory


ROOT = Path(__file__).resolve().parents[1]
MODES = ("solo", "ally", "ride", "multi")
STRESS = ("flank", "narrow", "switch")
SCRIPT = Path("scripts/record_combat_space.gd")


def run(command, log, env=None):
    with log.open("wb") as stream:
        subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT,
                       env=env, check=True, timeout=360)


def clean_capture(log, mode):
    if not log.is_file():
        return False
    text = log.read_text(encoding="utf-8", errors="replace")
    errors = ("SCRIPT ERROR", "Program linking failed", "out of memory")
    return f"COMBAT TAKE {mode} frames=600" in text and not any(marker in text for marker in errors)


def summarize(path):
    with path.open(newline="") as stream:
        rows = [{k: float(v) for k, v in row.items()} for row in csv.DictReader(stream)]
    if len(rows) != 600:
        raise ValueError(f"{path} has {len(rows)} samples")
    tells = sum(row["boss_tell"] for row in rows)
    runs = longest = 0
    for row in rows:
        runs = runs + 1 if row["hero_blocked"] else 0
        longest = max(runs, longest)
    boxes = sorted(row["max_model_box"] for row in rows)
    hostile_tells = sum(row["hostile_tells"] for row in rows)
    commits = {}
    for actor in ("boss", "shell", "light"):
        key = f"active_{actor}"
        commits[actor] = int(rows[0][key]) + sum(b[key] > a[key] for a, b in zip(rows, rows[1:]))
    return {
        "hero_occluded_sec": round(sum(row["hero_blocked"] for row in rows) / 30, 3),
        "longest_occlusion_sec": round(longest / 30, 3),
        "actor_box_p95_percent": round(boxes[math.ceil(len(boxes) * .95) - 1] * 100, 2),
        "actor_box_peak_percent": round(boxes[-1] * 100, 2),
        "overlap_sec_over_5cm": round(sum(row["overlap_m"] > .05 for row in rows) / 30, 3),
        "peak_overlap_m": round(max(row["overlap_m"] for row in rows), 3),
        "tell_frames": int(tells),
        "tell_readable_percent": round(100 * sum(row["readable_tell"] for row in rows) / tells, 2)
        if tells else None,
        "zero_dodge_lanes_sec": round(sum(row["dodge_lanes"] == 0 for row in rows) / 30, 3),
        "mounted_sec": round(sum(row["mounted"] for row in rows) / 30, 3),
        "ally_art_sec": round(sum(row["ally_attack"] for row in rows) / 30, 3),
        "staff_contacts": int(rows[-1]["staff_contacts"]),
        "end_player_hp": rows[-1]["hp"],
        "end_boss_hp": rows[-1]["boss_hp"],
        "hostile_tell_frames": int(hostile_tells),
        "hostile_tell_readable_percent": round(100 * sum(row["hostile_readable"] for row in rows) / hostile_tells, 2)
        if hostile_tells else None,
        "commits": commits,
        "two_foes_inside_3m_sec": round(sum(row["foes_inside_3m"] >= 2 for row in rows) / 30, 3),
        "boarding_sec": round(sum(row["mount_boarding"] for row in rows) / 30, 3),
    }


def capture(engine, variant, project, mode, output, movie):
    prefix = output / f"{variant}-{mode}"
    csv_path = prefix.with_suffix(".csv")
    log = prefix.with_suffix(".log")
    with TemporaryDirectory(prefix="fight-", dir=output) as temp:
        profile = Path(temp)
        env = {**os.environ, "APPDATA": str(profile), "LOCALAPPDATA": str(profile)}
        raw = profile / "take.avi"
        args = [str(engine), "--path", str(project), "--fixed-fps", "30", "--disable-vsync"]
        args += ["--write-movie", str(raw), "--resolution", "1280x720"] if movie else ["--headless"]
        args += ["--script", f"res://{SCRIPT.as_posix()}", "--", "--playtest-test",
                 "--audio-seed=4701", f"--fight={mode}", f"--metrics={csv_path.as_posix()}"]
        run(args, log, env)
        if not clean_capture(log, mode):
            raise RuntimeError(f"Capture did not finish cleanly. See {log}")
        if movie:
            run(["ffmpeg", "-y", "-i", str(raw), "-vf", "format=yuv420p",
                 "-t", "20", "-c:v", "libx264", "-preset", "fast", "-crf", "18",
                 "-c:a", "aac", "-movflags", "+faststart", str(prefix.with_suffix(".mp4"))],
                prefix.with_name(prefix.name + "-encode.log"))
    return summarize(csv_path)


def assemble(output, modes):
    pairs = []
    for mode in modes:
        pair = output / f"{mode}-pair.mp4"
        title = {"solo": "SOLO", "ally": "FOX COMPANION", "ride": "MOUNTED", "multi": "MULTIPLE LARGE BEASTS",
                 "flank": "FLANK ENTRY", "narrow": "NARROW PASS", "switch": "MOUNT TRANSITIONS"}[mode]
        labels = []
        for i, version in enumerate(("BEFORE", "AFTER")):
            labels.append(
                f"[{i}:v]scale=640:360,drawbox=x=0:y=0:w=iw:h=29:color=black@0.65:t=fill,"
                rf"drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text='{version}  /  {title}':"
                f"x=14:y=6:fontsize=17:fontcolor=white[v{i}]"
            )
        run(["ffmpeg", "-y", "-i", str(output / f"before-{mode}.mp4"),
             "-i", str(output / f"after-{mode}.mp4"), "-filter_complex",
             ";".join(labels + ["[v0][v1]hstack=inputs=2[v]"]),
             "-map", "[v]", "-map", "1:a", "-c:v", "libx264", "-preset", "fast",
             "-crf", "18", "-c:a", "aac", str(pair)], output / f"{mode}-pair.log")
        pairs.append(pair)
    showcase = [output / f"after-{mode}.mp4" for mode in modes if mode in MODES]
    for names, dest in [(pairs, "Shanhai-Combat-Comparison.mp4"),
                        (showcase, "Shanhai-Combat-Showcase.mp4")]:
        if not names:
            continue
        playlist = output / "concat.txt"
        playlist.write_text("".join(f"file '{path.name}'\n" for path in names), encoding="utf-8")
        run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(playlist),
             "-c", "copy", "-movflags", "+faststart", str(output / dest)],
            output / (Path(dest).stem + ".log"))
        playlist.unlink()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", required=True, type=Path)
    parser.add_argument("--reference", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--headless", action="store_true")
    parser.add_argument("--reuse", action="store_true")
    parser.add_argument("--modes", choices=MODES + STRESS, nargs="+", default=MODES + STRESS)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if args.reference:
        reference = args.reference.resolve()
        (reference / SCRIPT.parent).mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / SCRIPT, reference / SCRIPT)
    projects = {"before": args.reference.resolve(), "after": ROOT} if args.reference else {"after": ROOT}
    result = {}
    for version, project in projects.items():
        result[version] = {}
        for mode in args.modes:
            csv_path = output / f"{version}-{mode}.csv"
            movie_path = output / f"{version}-{mode}.mp4"
            if (args.reuse and csv_path.exists() and (args.headless or movie_path.exists())
                    and clean_capture(csv_path.with_suffix(".log"), mode)):
                result[version][mode] = summarize(csv_path)
            else:
                result[version][mode] = capture(args.engine.resolve(), version, project, mode, output, not args.headless)
    result["capture_script_sha256"] = hashlib.sha256((ROOT / SCRIPT).read_bytes()).hexdigest()
    (output / "metrics.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    if args.reference and not args.headless:
        assemble(output, args.modes)


if __name__ == "__main__":
    main()
