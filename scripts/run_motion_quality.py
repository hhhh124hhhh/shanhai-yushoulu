"""Capture the six creature performances and the three terrain stress cases."""

import argparse
from collections import defaultdict
import csv
import json
import os
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from run_combat_space import ROOT, run


SCRIPT = Path("scripts/record_motion_quality.gd")
TAKES = {"motion": 1440, "space": 900}


def capture(engine, project, folder, version, mode, headless):
    stem = f"{version}-{mode}"
    log = folder / f"{stem}.log"
    metrics = folder / f"{stem}.csv"
    with TemporaryDirectory(prefix="motion-", dir=folder, ignore_cleanup_errors=True) as temporary:
        raw = Path(temporary) / "take.avi"
        env = {**os.environ, "APPDATA": temporary, "LOCALAPPDATA": temporary}
        command = [str(engine), "--path", str(project), "--fixed-fps", "30", "--disable-vsync",
                   "--quit-after", str(TAKES[mode] + 30)]
        command += ["--headless"] if headless else ["--write-movie", str(raw), "--resolution", "1280x720"]
        command += ["--script", f"res://{SCRIPT.as_posix()}", "--", "--playtest-test", "--audio-seed=9137",
                    f"--quality={mode}", f"--metrics={metrics.as_posix()}"]
        run(command, log, env)
        content = log.read_text(encoding="utf-8", errors="replace")
        if f"QUALITY TAKE {mode} frames={TAKES[mode]}" not in content or any(
                marker in content for marker in ("SCRIPT ERROR", "Program linking failed", "out of memory")):
            raise ValueError(f"Unusable capture. See {log}")
        if not headless:
            run(["ffmpeg", "-y", "-i", str(raw), "-t", str(TAKES[mode] / 30), "-pix_fmt", "yuv420p",
                 "-c:v", "libx264", "-preset", "fast", "-crf", "18", "-c:a", "aac", "-movflags", "+faststart",
                 str(folder / f"{stem}.mp4")], folder / f"{stem}-encode.log")


def summarize(path):
    groups = defaultdict(list)
    with path.open(encoding="utf-8", newline="") as stream:
        for row in csv.DictReader(stream):
            groups[row.pop("case")].append({key: float(value) for key, value in row.items()})
    stats = {}
    for label, rows in groups.items():
        tells = [row for row in rows if row["foe_tell"]]
        stats[label] = {
            "frames": len(rows),
            "occluded_sec": round(sum(row["hero_occluded"] for row in rows) / 30, 3),
            "eye_inside_frames": int(sum(row["eye_solid"] for row in rows)),
            "zero_lanes_sec": round(sum(row["dodge_lanes"] == 0 for row in rows) / 30, 3),
            "overlap_sec": round(sum(row["overlap_m"] > .05 for row in rows) / 30, 3),
            "tell_frames": len(tells),
            "tell_visible_percent": round(100 * sum(row["tell_visible"] for row in tells) / len(tells), 2) if tells else None,
            "threat_panel_percent": round(100 * sum(row["threat_panel"] for row in tells) / len(tells), 2) if tells else None,
            "prompt_over_tell_frames": int(sum(row["prompt_over_tell"] for row in rows)),
            "travel_m": round(sum(row["foe_travel_m"] for row in rows), 2),
            "damage_to_hero": round(rows[0]["hero_hp"] - rows[-1]["hero_hp"], 2),
            "damage_to_foe": round(rows[0]["foe_hp"] - rows[-1]["foe_hp"], 2),
        }
    return stats


def assemble(folder):
    modes = list(TAKES)
    for mode in modes:
        filters = []
        for index, version in enumerate(("BEFORE", "AFTER")):
            filters.append(f"[{index}:v]scale=640:360,drawbox=x=0:y=0:w=iw:h=28:color=black@0.7:t=fill,"
                           rf"drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text='{version}':x=14:y=5:"
                           f"fontsize=17:fontcolor=white[v{index}]")
        filters.append("[v0][v1]hstack=inputs=2[v]")
        run(["ffmpeg", "-y", "-i", str(folder / f"before-{mode}.mp4"), "-i", str(folder / f"after-{mode}.mp4"),
             "-filter_complex", ";".join(filters), "-map", "[v]", "-map", "1:a", "-map", "0:a", "-c:v", "libx264",
             "-preset", "fast", "-crf", "18", "-c:a", "aac", str(folder / f"paired-{mode}.mp4")],
            folder / f"paired-{mode}.log")
    playlist = folder / "compare.txt"
    playlist.write_text("".join(f"file 'paired-{mode}.mp4'\n" for mode in modes), encoding="utf-8")
    run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(playlist), "-map", "0:v", "-map", "0:a",
         "-c", "copy", "-metadata:s:a:0", "title=AFTER", "-metadata:s:a:1", "title=BEFORE",
         "-disposition:a:0", "default", "-disposition:a:1", "0", "-movflags", "+faststart",
         str(folder / "Shanhai-Motion-Comparison.mp4")], folder / "comparison.log")
    playlist.unlink()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--version", choices=("before", "after", "both"), default="both")
    parser.add_argument("--modes", choices=tuple(TAKES), nargs="+", default=list(TAKES))
    parser.add_argument("--headless", action="store_true")
    parser.add_argument("--assemble", action="store_true")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    reference = args.reference.resolve()
    shutil.copy2(ROOT / SCRIPT, reference / SCRIPT)
    versions = {"before": reference, "after": ROOT}
    if not args.assemble:
        for version, project in versions.items():
            if args.version in (version, "both"):
                for mode in args.modes:
                    capture(args.engine.resolve(), project, output, version, mode, args.headless)
    if args.assemble or (args.version == "both" and not args.headless and len(args.modes) == len(TAKES)):
        assemble(output)
    results = {version: {mode: summarize(output / f"{version}-{mode}.csv") for mode in TAKES
                         if (output / f"{version}-{mode}.csv").exists()} for version in versions}
    (output / "metrics.json").write_text(json.dumps(results, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
