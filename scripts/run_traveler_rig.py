"""Capture the production rig and a matched, unedited staff-combat encounter."""

import argparse
import csv
import json
import os
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from run_combat_space import ROOT, run
from run_player_combat import encode


DRIVER = Path("scripts/record_player_combat.gd")


def capture(engine, project, directory, name, *, studio=False, headless=False):
    log = directory / f"{name}.log"
    measurements = directory / f"{name}.csv"
    frames = 540 if studio else 900
    recorder = "scripts/record_traveler_rig.gd" if studio else DRIVER.as_posix()
    with TemporaryDirectory(prefix="capture-", dir=directory, ignore_cleanup_errors=True) as scratch:
        raw = Path(scratch) / "take.avi"
        env = {**os.environ, "APPDATA": scratch, "LOCALAPPDATA": scratch}
        command = [str(engine), "--path", str(project), "--fixed-fps", "30", "--disable-vsync",
                   "--quit-after", str(frames + 35)]
        command += ["--headless"] if headless else [
            "--write-movie", str(raw), "--resolution", "1280x720"
        ]
        command += ["--script", f"res://{recorder}", "--", "--playtest-test", "--audio-seed=9137",
                    "--player-take=staff-duel", f"--player-csv={measurements.as_posix()}"]
        run(command, log, env)
        content = log.read_text(encoding="utf-8", errors="replace")
        expected = f"RIG TAKE frames={frames}" if studio else f"PLAYER TAKE staff-duel frames={frames}"
        if expected not in content or any(error in content for error in (
            "SCRIPT ERROR", "Program linking failed", "out of memory", "Quaternion must be normalized"
        )):
            raise ValueError(f"Capture did not pass. See {log}")
        duration = frames / 30
        result = {}
        if not studio:
            result = summarize(measurements)
            if result["end_frame"] >= 0:
                duration = min(duration, (result["end_frame"] + 70) / 30)
        if not headless:
            encode(directory, name, ["-i", str(raw), "-t", f"{duration:.3f}"])
        print(name, result if result else expected, flush=True)
        return result


def summarize(path):
    with path.open(encoding="utf-8", newline="") as stream:
        rows = list(csv.DictReader(stream))
    end = rows[-1]
    swings = [float(row["grip_gap_m"]) for row in rows if float(row["staff_age"]) >= 0]
    return {
        "frames": len(rows), "end_frame": int(end["end_frame"]), "hero_hp": float(end["hp"]),
        "foe_hp": float(end["foe_hp"]), "contacts": int(end["staff_contacts"]),
        "guards": int(end["guards"]), "followups": int(end["followups"]),
        "footfalls": sum(int(row["footfalls"]) for row in rows),
        "camera_obstruction_frames": sum(int(row["occluded"]) for row in rows),
        "max_staff_wrist_gap_cm": round(100 * max(swings), 2) if swings else None,
        "mean_staff_wrist_gap_cm": round(100 * sum(swings) / len(swings), 2) if swings else None,
    }


def assemble(directory):
    before, after = (directory / f"{name}.mp4" for name in ("Before-Staff-Duel", "Shanhai-Staff-Duel"))
    font = r"C\:/Windows/Fonts/arial.ttf"
    overlay = f"drawtext=fontfile='{font}':x=15:y=12:fontsize=17:fontcolor=white:box=1:boxcolor=black@0.75"
    filters = (
        f"[0:v]scale=640:360,{overlay}:text=BEFORE,tpad=stop_mode=clone:stop_duration=4[l];"
        f"[1:v]scale=640:360,{overlay}:text=AFTER[r];[l][r]hstack=shortest=1[v]"
    )
    encode(directory, "Shanhai-Staff-Rig-Comparison", [
        "-i", str(before), "-i", str(after), "-filter_complex", filters, "-map", "[v]",
        "-map", "1:a", "-map", "0:a", "-metadata:s:a:0", "title=AFTER",
        "-metadata:s:a:1", "title=BEFORE", "-disposition:a:0", "default", "-disposition:a:1", "0",
    ])
    data = {label: summarize(directory / f"{name}.csv") for label, name in (
        ("before", "Before-Staff-Duel"), ("after", "Shanhai-Staff-Duel")
    )}
    (directory / "rig-metrics.json").write_text(json.dumps(data, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", required=True, type=Path)
    parser.add_argument("--reference", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--mode", choices=("all", "studio", "duel", "assemble"), default="all")
    parser.add_argument("--headless", action="store_true")
    args = parser.parse_args()
    engine, reference, directory = args.engine.resolve(), args.reference.resolve(), args.output.resolve()
    directory.mkdir(parents=True, exist_ok=True)
    if args.mode in ("all", "studio"):
        capture(engine, ROOT, directory, "Shanhai-Traveler-Rig", studio=True, headless=args.headless)
    if args.mode in ("all", "duel"):
        shutil.copy2(ROOT / DRIVER, reference / DRIVER)
        capture(engine, reference, directory, "Before-Staff-Duel", headless=args.headless)
        capture(engine, ROOT, directory, "Shanhai-Staff-Duel", headless=args.headless)
    if args.mode in ("all", "assemble") and not args.headless:
        assemble(directory)


if __name__ == "__main__":
    main()
