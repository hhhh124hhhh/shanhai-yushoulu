"""Render original instrumental cues with the installed ACE-Step 1.5 model."""

from pathlib import Path
import argparse
import os
import subprocess
import sys

import numpy as np
import soundfile


CUES = {
    "title": (64, 72, 740301, "Intimate Chinese mythic adventure title, weathered guqin harmonics introducing a clear five-note rising motif, xiao answers, warm bowed strings open slowly like a distant mountain vista, chamber dynamics, tender and assured, restrained frame drum only in the middle, instrumental"),
    "valley": (68, 66, 740302, "Sparse acoustic exploration of a foggy Chinese mountain valley, a few soft guqin plucks answered by breathy xiao, light bowed harmonics, generous empty bars, delicate chamber recording, steady quiet dynamics without drums, instrumental"),
    "heights": (64, 75, 740303, "Chinese mythic mountain ridge exploration, clear high dizi calls with gaps, hand-played yangqin notes, soft warm cello undercurrent, spacious and light, distant scenery and long decays, no big drums or crescendos, instrumental"),
    "night": (63, 60, 740304, "Quiet moonlit Chinese woodland adventure, isolated guqin harmonics and low xiao with long pauses, faint bowed silk tone, very sparse, mysterious and restful, no percussion, no nature samples, instrumental"),
    "rain": (62, 61, 740305, "Quiet rainy mountain cue, sparse hollow xiao notes above gently plucked dark guqin, distant silk strings, widely spaced phrases, steady texture, no drums and no recorded rain, instrumental"),
    "ride": (62, 94, 740306, "Gentle adventurous horseback travel through Chinese mythic hills, small hand drum and light wooden percussion, agile plucked pipa ostinato, brief open xiao melody, chamber ensemble, buoyant steady movement, instrumental"),
    "camp": (58, 68, 740307, "Chinese mythic woodland camp at dusk, warm plucked ruan and a few yangqin tones, relaxed simple motif, soft wooden tapping with space for campfire and craft sounds, intimate acoustic folk chamber score, instrumental"),
    "danger": (48, 80, 740308, "Quiet Chinese mythic forest danger underscore, muted wooden pulse, bowed low silk string tension and short breathy xiao sounds, little melody, steady and restrained, no climaxes, instrumental"),
    "battle": (59, 112, 740309, "Agile Chinese mythic skirmish, muted struck wood and skin drums with syncopated pipa plucks, short erhu phrases, controlled attack transients, focused ensemble, steady combat groove, instrumental"),
    "boss": (65, 106, 740310, "Chinese mythic guardian duel, low ceremonial hide drums, bowed erhu and full low chamber strings, interlocking wooden accents, rising tense five note phrases, weighty and deliberate, consistent driving pulse, instrumental"),
    "ritual": (38, 64, 740311, "Quiet Chinese mythic covenant ritual, single struck bronze tone, sustained low bowed strings, guqin harmonic questions and xiao answers, luminous tender resolution, intimate and spacious, instrumental"),
    "chapter": (47, 67, 740312, "Chinese mythic adventure chapter ending, xiao and guqin offer a gentle resolving melody, warm chamber strings bloom then recede, dignified quiet closure without percussion or vocals, instrumental"),
}
LOOPING = {"title", "ride", "danger", "battle", "boss", "ritual"}


def prepare_cue(source, cue):
    """Trim model padding and form a continuous waveform at loop boundaries."""
    samples, rate = soundfile.read(source, dtype="float32", always_2d=True)
    step = rate // 20
    blocks = samples[: len(samples) // step * step].reshape(-1, step, samples.shape[1])
    rms = np.sqrt(np.mean(blocks ** 2, axis=(1, 2)))
    audible = np.flatnonzero(rms > max(0.0015, np.percentile(rms, 80) * 0.055))
    if audible.size:
        first = max(0, int(audible[0]) * step - step)
        last = min(len(samples), (int(audible[-1]) + 1) * step + step)
        samples = samples[first:last].copy()
    if cue in LOOPING:
        overlap = min(round(rate * (0.72 if cue in {"battle", "boss", "ride"} else 1.2)), len(samples) // 5)
        angle = np.linspace(0, np.pi / 2, overlap)[:, None]
        samples[:overlap] = samples[-overlap:] * np.cos(angle) + samples[:overlap] * np.sin(angle)
        samples = samples[:-overlap]
    else:
        fade = min(rate // 4, len(samples) // 3)
        samples[:fade] *= np.linspace(0, 1, fade)[:, None]
        samples[-fade:] *= np.linspace(1, 0, fade)[:, None]
    soundfile.write(source, samples, rate, subtype="FLOAT")
    return len(samples) / rate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ace_root", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("cues", nargs="*")
    args = parser.parse_args()
    ace_root = args.ace_root.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(ace_root))
    from acestep.handler import AceStepHandler
    from acestep.inference import GenerationConfig, GenerationParams, generate_music

    os.chdir(ace_root)
    handler = AceStepHandler()
    status, success = handler.initialize_service(
        project_root=str(ace_root), config_path="acestep-v15-turbo",
        device="cuda", offload_to_cpu=True, offload_dit_to_cpu=False,
    )
    if not success:
        raise RuntimeError(status)

    for cue in args.cues or CUES:
        destination = output / f"{cue}.ogg"
        if destination.exists():
            continue
        duration, bpm, seed, caption = CUES[cue]
        print(f"Rendering {cue} ({duration}s, seed {seed})", flush=True)
        result = generate_music(
            handler, None,
            GenerationParams(
                caption=caption, lyrics="[Instrumental]", instrumental=True,
                duration=duration, bpm=bpm, keyscale="D minor", timesignature="4",
                inference_steps=8, thinking=False, use_cot_metas=False,
                use_cot_caption=False, use_cot_language=False,
            ),
            GenerationConfig(batch_size=1, use_random_seed=False, seeds=[seed], audio_format="wav"),
            save_dir=str(output),
        )
        if not result.success or not result.audios:
            raise RuntimeError(result.status_message)
        source = Path(result.audios[0]["path"])
        seconds = prepare_cue(source, cue)
        filters = "highpass=f=36,loudnorm=I=-21:TP=-3:LRA=9"
        if cue in LOOPING:
            # A short edge envelope absorbs residual resampling and codec error at the joint.
            filters += f",afade=t=in:d=0.008,afade=t=out:st={seconds - 0.008:.6f}:d=0.008"
        # Leave ample headroom for environmental sounds and locally played effects.
        subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(source),
            "-af", filters,
            "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", str(destination),
        ], check=True)
        source.unlink()


if __name__ == "__main__":
    main()
