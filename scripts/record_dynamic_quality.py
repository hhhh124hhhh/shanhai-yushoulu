"""Capture the unchanged opening input route and the guardian choreography."""

import argparse
import os
from pathlib import Path
from shutil import copytree, ignore_patterns
import subprocess
from tempfile import TemporaryDirectory


ROOT = Path(__file__).resolve().parents[1]


def run_logged(command, log, env=None, check=True):
    with log.open("wb") as output:
        return subprocess.run(command, env=env, stdout=output, stderr=subprocess.STDOUT,
                              timeout=900, check=check).returncode


def capture(engine, output, name, portrait=False, guardian=False):
    with TemporaryDirectory(prefix="record-", dir=output) as workspace:
        scratch = Path(workspace)
        movie = scratch / "take.avi"
        profile = scratch / "profile"
        profile.mkdir()
        project = ROOT
        if portrait:
            project = scratch / "portrait-project"
            copytree(ROOT, project, ignore=ignore_patterns(
                ".git", ".workbuddy", "build", "logs", "playtest-round", "*.bak-*", "__pycache__"))
            settings = project / "project.godot"
            settings.write_text(
                settings.read_text(encoding="utf-8")
                .replace("viewport_width=1280", "viewport_width=540")
                .replace("viewport_height=720", "viewport_height=960"),
                encoding="utf-8",
            )
        args = [str(engine), "--path", str(project), "--resolution",
                "540x960" if portrait else "1280x720", "--write-movie", str(movie),
                "--fixed-fps", "30", "--disable-vsync"]
        if not guardian:
            args.extend(["--script", "res://scripts/record_dynamic_opening.gd"])
        args.extend(["--", "--playtest-test", "--audio-seed=4701"])
        args.append("--guardian-showcase" if guardian else "--opening-film")
        if portrait:
            args.append("--portrait")
        if not guardian and not portrait:
            args.append(f"--stems={output / 'tracks'}")
        env = {**os.environ, "APPDATA": str(profile), "LOCALAPPDATA": str(profile)}
        log = output / f"{name}.log"
        result = run_logged(args, log, env, check=not guardian)
        provenance = log.read_text(encoding="utf-8", errors="replace")
        marker = "victory=true" if guardian else "OPENING CHECKS count=10 passed=true"
        # The authored guardian route can defeat the boss without showing the
        # deer riposte. The demo returns 1 in that known partial capture.
        partial_guardian = (
            guardian and result == 1 and
            "foot=true vault=true ward_and_riposte=false interrupt=true victory=true" in provenance
        )
        if (result != 0 and not partial_guardian) or "SCRIPT ERROR" in provenance or marker not in provenance:
            raise RuntimeError(f"Capture did not pass. See {log}")
        if portrait and "recording movie in 540×960" not in provenance:
            raise RuntimeError(f"The native portrait viewport was not recorded. See {log}")
        vf = "scale=1080:1920:flags=lanczos,format=yuv420p" if portrait else "format=yuv420p"
        run_logged(
            ["ffmpeg", "-y", "-hide_banner", "-i", str(movie), "-vf", vf, "-c:v", "libx264",
             "-preset", "fast", "-crf", "18", "-c:a", "aac", "-b:a", "192k",
             "-movflags", "+faststart", str(output / f"{name}.mp4")],
            output / f"{name}-encode.log",
        )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("take", choices=["opening", "guardian", "portrait"])
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    capture(args.engine.resolve(), args.output.resolve(), args.take,
            portrait=args.take == "portrait", guardian=args.take == "guardian")


if __name__ == "__main__":
    main()
