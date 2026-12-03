"""Render the project's original procedural environmental and interaction audio."""

from pathlib import Path
import io
import subprocess
import wave

import numpy as np
from scipy.signal import butter, sosfilt


RATE = 44100
ROOT = Path(__file__).resolve().parents[1] / "assets" / "audio"
rng = np.random.default_rng(88435)


def time(seconds):
    return np.arange(round(RATE * seconds)) / RATE


def band(t, low, high):
    filt = butter(2, (low, high), fs=RATE, btype="bandpass", output="sos")
    out = sosfilt(filt, rng.standard_normal(t.size))
    return out / max(0.0001, np.std(out))


def ring(t, frequency, decay, offset=0.0, sweep=0.0):
    age = np.maximum(t - offset, 0)
    phase = 2 * np.pi * (frequency * age + sweep * age ** 2)
    return np.sin(phase) * np.minimum(age * 700, 1) * np.exp(-age * decay)


def texture(t, low, high, decay, offset=0.0):
    age = np.maximum(t - offset, 0)
    return band(t, low, high) * np.minimum(age * 490, 1) * np.exp(-age * decay)


def pulse(t, at, duration):
    age = np.clip((t - at) / duration, 0, 1)
    return np.sin(np.pi * age) ** 2


def loop(t, name):
    if name == "wind":
        gust = 0.51 + 0.2 * np.sin(t * 0.76) + 0.12 * np.sin(t * 1.63)
        return gust * (0.34 * band(t, 60, 210) + 0.14 * band(t, 440, 1750))
    if name == "rain":
        veil = 0.20 * band(t, 1100, 8700) + 0.13 * band(t, 400, 2100)
        for at in rng.uniform(0, t[-1], 180):
            start = int(at * RATE)
            length = min(2300, t.size - start)
            drop = time(length / RATE)
            veil[start:start + length] += rng.uniform(0.04, 0.44) * ring(drop, rng.uniform(580, 2500), 112, sweep=-660)
        return veil
    if name == "water":
        ripple = (0.38 + 0.13 * np.sin(t * 3.2) + 0.08 * np.sin(t * 6.2))
        current = ripple * band(t, 320, 2100) + 0.12 * band(t, 1750, 4600)
        for at in rng.uniform(0, t[-1], 90):
            start = int(at * RATE)
            length = min(3500, t.size - start)
            current[start:start + length] += 0.26 * ring(time(length / RATE), rng.uniform(340, 1060), 49, sweep=610)
        return current
    insects = (0.04 * band(t, 480, 2100))
    for at in rng.uniform(0, t[-1], 40):
        start = int(at * RATE)
        length = min(10000, t.size - start)
        age = time(length / RATE)
        insects[start:start + length] += (0.11 * ring(age, rng.uniform(2250, 3850), 11)
                                        * np.sin(2 * np.pi * rng.uniform(13, 24) * age) ** 2)
    return insects


def call(t, base, notes, beast=False):
    signal = np.zeros_like(t)
    for at, duration, lift in notes:
        age = np.maximum(t - at, 0)
        fundamental = base + lift * np.sin(np.pi * np.clip(age / duration, 0, 1))
        phase = np.cumsum(fundamental) * (2 * np.pi / RATE)
        voice = np.sin(phase) + 0.29 * np.sin(phase * 2) + 0.10 * np.sin(phase * 3)
        if beast:
            voice = voice * (0.79 + 0.21 * np.sin(age * 87)) + 0.09 * band(t, 420, 1900)
        signal += pulse(t, at, duration) * voice
    return signal


def strike(t, kind):
    if kind == "dodge":
        return (0.55 * band(t, 250, 4600) + 0.26 * band(t, 80, 610)) * pulse(t, 0, 0.36)
    if kind == "wood":
        return (0.64 * ring(t, 134, 38) + 0.30 * ring(t, 363, 62)
                + 0.23 * texture(t, 260, 4900, 55) + 0.26 * texture(t, 900, 5400, 62, 0.042))
    if kind == "mine":
        return (0.33 * ring(t, 208, 32) + 0.36 * ring(t, 1290, 57)
                + 0.48 * texture(t, 720, 5850, 75) + 0.23 * texture(t, 1200, 7600, 48, 0.039))
    if kind == "forge":
        return (0.32 * ring(t, 327, 22) + 0.46 * ring(t, 948, 17)
                + 0.32 * ring(t, 1439, 17) + 0.25 * ring(t, 2219, 26)
                + 0.18 * texture(t, 1700, 6800, 95))
    if kind == "hurt":
        return (0.62 * ring(t, 85, 24, sweep=-93) + 0.45 * texture(t, 105, 2700, 27)
                + 0.23 * ring(t, 391, 48))
    return (0.49 * ring(t, 106, 23, sweep=-55) + 0.31 * texture(t, 170, 5200, 36)
            + 0.29 * ring(t, 348, 46) + 0.18 * texture(t, 900, 4100, 48, 0.022))


def chime(t, notes):
    out = np.zeros_like(t)
    for at, hz, level in notes:
        for echo, weight in ((0, 1), (0.12, 0.15), (0.27, 0.08)):
            out += level * weight * (ring(t, hz, 3.0, at + echo)
                                    + 0.30 * ring(t, hz * 2.01, 5.5, at + echo)
                                    + 0.13 * ring(t, hz * 3.99, 11.0, at + echo))
    return out


def save(folder, name, samples, peak, seam=0):
    if seam:
        length = int(seam * RATE)
        blend = np.linspace(0, np.pi / 2, length)
        samples[:length] = samples[-length:] * np.cos(blend)[:, None] + samples[:length] * np.sin(blend)[:, None]
        samples = samples[:-length]
    else:
        length = min(RATE // 9, len(samples) // 3)
        samples[-length:] *= np.linspace(1, 0, length)[:, None]
    pcm = (samples * (peak * 32767 / max(0.0001, np.max(np.abs(samples))))).astype("<i2")
    data = io.BytesIO()
    with wave.open(data, "wb") as writer:
        writer.setparams((samples.shape[1], 2, RATE, len(samples), "NONE", "not compressed"))
        writer.writeframes(pcm.tobytes())
    target = ROOT / folder / (name + ".ogg")
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "wav", "-i", "pipe:0",
                    "-c:a", "libvorbis", "-q:a", "5", str(target)], input=data.getvalue(), check=True)


def main():
    for name, duration in (("wind", 23.0), ("rain", 28.0), ("water", 19.0), ("night", 26.0)):
        t = time(duration)
        source = loop(t, name)
        stereo = np.column_stack([source, source * 0.65 + loop(t, name) * 0.35])
        save("environment", name, stereo, 0.77, seam=1.2)
    bird_calls = (
        (1880, [(0.04, 0.13, 840), (0.25, 0.18, 540), (0.50, 0.12, -310)]),
        (2340, [(0.02, 0.11, 510), (0.18, 0.09, 980), (0.38, 0.19, -570)]),
        (1590, [(0.07, 0.23, 620), (0.42, 0.22, 320)]),
    )
    for index, (frequency, notes) in enumerate(bird_calls, 1):
        save("environment", f"bird_{index}", call(time(0.85), frequency, notes)[:, None], 0.56)
    save("environment", "beast", call(time(1.6), 420, [(0.1, 0.51, 116), (0.77, 0.42, -152)], True)[:, None], 0.63)
    for name in ("dodge", "wood", "mine", "forge", "hurt", "strike"):
        save("effects", name, strike(time(0.48), name)[:, None], 0.77)
    d, e, a, b = 293.665, 329.628, 440.0, 493.883
    chords = {
        "ui": (0.23, [(0, a * 2, 1.0), (0.028, d * 2, 0.17)]),
        "crafted": (1.45, [(0, d, 0.6), (0.13, a, 0.83), (0.28, d * 2, 0.67)]),
        "bonded": (2.95, [(0, d, 0.69), (0.15, a, 0.63), (0.41, e * 2, 0.49),
                          (0.64, d * 2, 0.79), (1.08, a, 0.40)]),
        "growth": (1.70, [(0, a, 0.56), (0.14, b, 0.55), (0.32, d * 2, 0.84)]),
        "chapter": (3.35, [(0, d / 2, 0.77), (0.22, d, 0.58), (0.44, a, 0.66),
                           (0.70, e * 2, 0.59), (1.1, d * 2, 0.88)]),
    }
    for name, (duration, notes) in chords.items():
        t = time(duration)
        signal = chime(t, notes)
        save("effects", name, signal[:, None], 0.29 if name == "ui" else 0.58)


if __name__ == "__main__":
    main()
