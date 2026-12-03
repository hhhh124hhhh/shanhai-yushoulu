"""Record real gameplay through keyboard events and assemble the player-combat evidence."""

import argparse
import csv
import json
import os
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from run_combat_space import ROOT, run


SCRIPT = Path("scripts/record_player_combat.gd")
FRAMES = {"actions": 900, "weapons": 870, "defense": 360, **{str(kind): 1110 for kind in range(5)}, "5": 1710}
NAMES = ["烛尾狐", "听岚鹿", "裂碑狰", "丹鬃驳", "鉴渊旋龟", "建木白泽"]


def metrics(path):
    with path.open(encoding="utf-8", newline="") as stream:
        rows = list(csv.DictReader(stream))
    last = rows[-1]
    styles = {}
    active = False
    for row in rows:
        starting = float(row["staff_age"]) >= 0
        if starting and not active:
            style = row["staff_style"]
            styles[style] = styles.get(style, 0) + 1
        active = starting
    return {
        "frames": len(rows), "end_frame": int(last["end_frame"]),
        "hero_hp": float(last["hp"]), "foe_hp": float(last["foe_hp"]),
        "staff_contacts": int(last["staff_contacts"]), "staff_starts": styles,
        "shots": int(last["shots"]), "shot_hits": int(last["shot_hits"]),
        "guards": int(last["guards"]), "followups": int(last["followups"]),
        "occluded_sec": round(sum(int(row["occluded"]) for row in rows) / 30, 3),
        "distance": round(sum(float(row["travel_m"]) for row in rows), 2),
        "weapons": sorted({row["weapon"] for row in rows}),
    }


def capture(engine, project, directory, version, mode, probe):
    stem = f"{version}-{mode}"
    log = directory / f"{stem}.log"
    csv_path = directory / f"{stem}.csv"
    with TemporaryDirectory(prefix="player-take-", dir=directory, ignore_cleanup_errors=True) as temporary:
        raw = Path(temporary) / "take.avi"
        env = {**os.environ, "APPDATA": temporary, "LOCALAPPDATA": temporary}
        command = [
            str(engine), "--path", str(project), "--fixed-fps", "30", "--disable-vsync",
            "--quit-after", str(FRAMES[mode] + 45),
        ]
        command += ["--headless"] if probe else ["--write-movie", str(raw), "--resolution", "960x540"]
        command += ["--script", f"res://{SCRIPT.as_posix()}", "--", "--playtest-test",
                    "--audio-seed=9137", f"--player-take={mode}", f"--player-csv={csv_path.as_posix()}"]
        run(command, log, env)
        content = log.read_text(encoding="utf-8", errors="replace")
        result = metrics(csv_path)
        if f"PLAYER TAKE {mode} frames={FRAMES[mode]}" not in content or result["frames"] != FRAMES[mode] or any(
            marker in content for marker in ("SCRIPT ERROR", "Program linking failed", "out of memory")
        ):
            raise ValueError(f"Unusable capture. See {log}")
        if not probe:
            trim = result["end_frame"]
            duration = FRAMES[mode] / 30
            if mode == "actions":
                duration = 10
            elif mode != "weapons" and trim >= 0:
                duration = min(duration, (trim + 60) / 30)
            encode(directory, stem, ["-i", str(raw), "-t", str(duration)])
        print(stem, json.dumps(result, ensure_ascii=False), flush=True)
    return result


def encode(directory, stem, arguments):
    run(["ffmpeg", "-y", *arguments, "-pix_fmt", "yuv420p", "-c:v", "libx264",
         "-preset", "fast", "-crf", "18", "-c:a", "aac", "-movflags", "+faststart",
         str(directory / f"{stem}.mp4")], directory / f"{stem}-encode.log")


def assemble(directory):
    shutil.copy2(directory / "after-weapons.mp4", directory / "Shanhai-Weapon-Combat.mp4")
    concatenate(directory, "Shanhai-Player-Motion", ("after-actions", "after-defense"))
    encode(directory, "Shanhai-Player-Comparison", [
        "-i", str(directory / "before-actions.mp4"), "-i", str(directory / "after-actions.mp4"),
        "-filter_complex", r"[0:v]scale=640:360,drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text=BEFORE:x=18:y=13:fontsize=17:fontcolor=white:box=1:boxcolor=black@0.7[l];"
        r"[1:v]scale=640:360,drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text=AFTER:x=18:y=13:fontsize=17:fontcolor=white:box=1:boxcolor=black@0.7[r];[l][r]hstack[v]",
        "-map", "[v]", "-map", "1:a", "-map", "0:a", "-metadata:s:a:0", "title=AFTER",
        "-metadata:s:a:1", "title=BEFORE", "-shortest",
    ])
    playlist = directory / "six-fights.txt"
    playlist.write_text("".join(f"file 'after-{kind}.mp4'\n" for kind in range(6)), encoding="utf-8")
    run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(playlist), "-c", "copy",
         "-movflags", "+faststart", str(directory / "Shanhai-Six-Duels.mp4")], directory / "six-encode.log")
    playlist.unlink()
    encode(directory, "Shanhai-Xiaohongshu", [
        "-i", str(directory / "after-actions.mp4"), "-i", str(directory / "after-weapons.mp4"),
        "-i", str(directory / "after-4.mp4"),
        "-filter_complex", "[0:v]trim=start=2:end=9,setpts=PTS-STARTPTS[v0];"
        "[0:a]atrim=start=2:end=9,asetpts=PTS-STARTPTS[a0];"
        "[1:v]trim=start=1:end=7,setpts=PTS-STARTPTS[v1];"
        "[1:a]atrim=start=1:end=7,asetpts=PTS-STARTPTS[a1];"
        "[2:v]trim=start=3:end=13,setpts=PTS-STARTPTS[v2];"
        "[2:a]atrim=start=3:end=13,asetpts=PTS-STARTPTS[a2];"
        "[v0][a0][v1][a1][v2][a2]concat=n=3:v=1:a=1[v][a];"
        "[v]scale=1080:-2,pad=1080:1920:0:(oh-ih)/2:color=0x161e1d,"
        r"drawtext=fontfile='C\:/Windows/Fonts/msyh.ttc':text='山海驭兽录':x=(w-tw)/2:y=254:fontsize=77:fontcolor=0xf0dfbd,"
        r"drawtext=fontfile='C\:/Windows/Fonts/msyh.ttc':text='旅人战斗实机':x=(w-tw)/2:y=378:fontsize=39:fontcolor=0xacc2b5,"
        r"drawtext=fontfile='C\:/Windows/Fonts/msyh.ttc':text='跑停与下劈':x=(w-tw)/2:y=1356:fontsize=53:fontcolor=0xf0dfbd:enable='lt(t,7)',"
        r"drawtext=fontfile='C\:/Windows/Fonts/msyh.ttc':text='藤索远击':x=(w-tw)/2:y=1356:fontsize=53:fontcolor=0xf0dfbd:enable='between(t,7,12.99)',"
        r"drawtext=fontfile='C\:/Windows/Fonts/msyh.ttc':text='伙伴协攻':x=(w-tw)/2:y=1356:fontsize=53:fontcolor=0xf0dfbd:enable='gte(t,13)'[out]",
        "-map", "[out]", "-map", "[a]",
    ])


def concatenate(directory, name, segments):
    playlist = directory / f"{name}-playlist.txt"
    playlist.write_text("".join(f"file '{stem}.mp4'\n" for stem in segments), encoding="utf-8")
    try:
        run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(playlist), "-c", "copy",
             "-movflags", "+faststart", str(directory / f"{name}.mp4")], directory / f"{name}-encode.log")
    finally:
        playlist.unlink()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--mode", choices=FRAMES, nargs="+", default=list(FRAMES))
    parser.add_argument("--probe", action="store_true")
    parser.add_argument("--assemble-only", action="store_true")
    args = parser.parse_args()
    directory = args.output.resolve()
    directory.mkdir(parents=True, exist_ok=True)
    reference = args.reference.resolve()
    shutil.copy2(ROOT / SCRIPT, reference / SCRIPT)
    if not args.assemble_only:
        for mode in args.mode:
            versions = (("before", reference), ("after", ROOT)) if mode == "actions" else (("after", ROOT),)
            for label, project in versions:
                capture(args.engine.resolve(), project, directory, label, mode, args.probe)
    reports = {path.stem: metrics(path) for path in directory.glob("*.csv")}
    (directory / "player-metrics.json").write_text(json.dumps(reports, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if not args.probe and all((directory / f"after-{mode}.mp4").exists() for mode in FRAMES):
        assemble(directory)


if __name__ == "__main__":
    main()
