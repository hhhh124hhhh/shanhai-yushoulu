"""Package the recorded gameplay and time-aligned audio comparisons."""

import argparse
import json
import os
from pathlib import Path
from shutil import copyfile
import subprocess
from tempfile import TemporaryDirectory


ROOT = Path(__file__).resolve().parents[1]
BUSES = ("Music", "Environment", "Foley", "Combat", "UI", "Accents")
VARIANTS = {"No Music": ("Music",), "No Environment": ("Environment",),
            "No Action": ("Foley", "Combat")}


def ffmpeg(*args, cwd):
    subprocess.run(["ffmpeg", "-y", "-nostdin", "-hide_banner", "-loglevel", "warning",
                    *args], cwd=cwd, check=True)


def duration(path):
    result = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                                      "-of", "json", str(path)])
    return float(json.loads(result)["format"]["duration"])


def audio_evidence(output):
    seconds = duration(output / "opening.mp4")
    names = ["Full game mix"]
    inputs = ["-i", "opening.mp4"]
    for name, excluded in VARIANTS.items():
        present = [bus for bus in BUSES if bus not in excluded]
        for bus in present:
            if duration(output / "tracks" / (bus + ".wav")) < seconds - 0.5:
                raise ValueError(f"The {bus} stem is shorter than the gameplay take.")
        target = f"tracks/{name.replace(' ', '-')}.m4a"
        sources = [arg for bus in present for arg in ("-i", f"tracks/{bus}.wav")]
        mix = f"amix=inputs={len(present)}:normalize=0,alimiter=limit=0.891:level=0:latency=1,apad"
        ffmpeg(*sources, "-filter_complex", mix, "-t", str(seconds), "-c:a", "aac",
               "-b:a", "192k", target, cwd=output)
        inputs.extend(("-i", target))
        names.append(name)
    mapping = ["-map", "0:v"]
    for index, name in enumerate(names):
        mapping.extend(("-map", f"{index}:a", f"-metadata:s:a:{index}", f"handler_name={name}"))
    ffmpeg(*inputs, *mapping, "-c", "copy", "-movflags", "+faststart",
           "Shanhai-Dynamic-Audio.mp4", cwd=output)


def video_evidence(output):
    reference = ROOT / "build" / "ui-opening" / "Shanhai-0.9.5-Opening.mp4"
    halves = (
        "[0:v]scale=640:360,drawtext=font=Arial:text=V0.9.5:x=14:y=14:"
        "fontsize=20:fontcolor=white:box=1:boxcolor=black@0.6[old];"
        "[1:v]scale=640:360,drawtext=font=Arial:text=Dynamic:x=14:y=14:"
        "fontsize=20:fontcolor=white:box=1:boxcolor=black@0.6[new];"
        "[old][new]hstack=shortest=1[v]"
    )
    ffmpeg("-i", str(reference), "-i", "opening.mp4", "-filter_complex", halves,
           "-map", "[v]", "-map", "1:a", "-map", "0:a",
           "-metadata:s:a:0", "handler_name=Dynamic", "-metadata:s:a:1", "handler_name=V0.9.5",
           "-shortest", "-c:v", "libx264", "-preset", "fast", "-crf", "18", "-c:a", "aac",
           "-movflags", "+faststart", "Shanhai-Dynamic-Comparison.mp4", cwd=output)

    sources = ["opening.mp4", "guardian.mp4", "chapter.mp4"]
    inputs = [arg for take in sources for arg in ("-i", take)]
    ffmpeg(*inputs, "-filter_complex", "[0:v][0:a][1:v][1:a][2:v][2:a]concat=n=3:v=1:a=1[v][a]",
           "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-preset", "fast", "-crf", "18",
           "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
           "Shanhai-Dynamic-Gameplay.mp4", cwd=output)

    ffmpeg("-ss", "5.3", "-i", "opening.mp4", "-i", "multi.mp4", "-ss", "11.5", "-i", "guardian.mp4",
           "-filter_complex", "[0:v][0:a][1:v][1:a][2:v][2:a]concat=n=3:v=1:a=1[v][a]",
           "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-preset", "fast",
           "-crf", "18", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
           "Shanhai-Dynamic-3D.mp4", cwd=output)


def social_evidence(output):
    with TemporaryDirectory(prefix="social-", dir=output) as workspace:
        font = Path(os.environ["WINDIR"]) / "Fonts" / "msyh.ttc"
        local_font = Path(workspace) / "caption.ttc"
        copyfile(font, local_font)
        caption = (
            f"drawtext=fontfile={local_font.relative_to(output).as_posix()}:"
            "text='这只九尾狐还能骑？':fontsize=60:fontcolor=white:borderw=3:bordercolor=black@0.7:"
            "x=(w-text_w)/2:y=h*0.36:enable='lt(t,2.6)'"
        )
        sequence = (
            "[0:v]trim=start=23.2:end=25.8,setpts=PTS-STARTPTS[hook];"
            "[0:a]atrim=start=23.2:end=25.8,asetpts=PTS-STARTPTS[hooka];"
            "[0:v]trim=start=3.2,setpts=PTS-STARTPTS[story];"
            "[0:a]atrim=start=3.2,asetpts=PTS-STARTPTS[storya];"
            "[hook][hooka][story][storya]concat=n=2:v=1:a=1[v][a];"
            f"[v]{caption}[outv];[a]loudnorm=I=-17:TP=-1.5:LRA=10[outa]"
        )
        ffmpeg("-i", "portrait.mp4", "-filter_complex", sequence, "-map", "[outv]", "-map", "[outa]",
               "-ar", "48000", "-c:v", "libx264", "-preset", "fast", "-crf", "18",
               "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
               "Shanhai-Xiaohongshu.mp4", cwd=output)
    ffmpeg("-ss", "0.8", "-i", "Shanhai-Xiaohongshu.mp4",
           "-frames:v", "1", "-q:v", "2", "Shanhai-Xiaohongshu-Cover.jpg", cwd=output)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    audio_evidence(output)
    video_evidence(output)
    social_evidence(output)


if __name__ == "__main__":
    main()
