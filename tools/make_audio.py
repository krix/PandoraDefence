"""Synthesises every sound and the music of the prototype. Needs numpy and ffmpeg.

Usage: python3 tools/make_audio.py
"""
import pathlib
import subprocess
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def decay(x, speed):
    return np.exp(-x * speed)


def noise(n):
    return rng.uniform(-1, 1, n)


def band(signal, low, high):
    spectrum = np.fft.rfft(signal)
    freq = np.fft.rfftfreq(len(signal), 1 / RATE)
    shape = 1 / (1 + (low / np.maximum(freq, 1)) ** 4) / (1 + (freq / high) ** 4)
    return np.fft.irfft(spectrum * shape, len(signal))


def sweep(x, start, end, speed):
    freq = end + (start - end) * np.exp(-x * speed)
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE)


def pluck(freq, seconds, bright=0.5, damp=0.996):
    """Karplus-Strong string, used as a lyre."""
    n = int(RATE * seconds)
    size = int(RATE / freq)
    burst = noise(size)
    for _ in range(int((1 - bright) * 6) + 1):
        burst = (burst + np.roll(burst, 1)) / 2
    rows = [burst]
    for _ in range(n // size):
        rows.append(damp * 0.5 * (rows[-1] + np.roll(rows[-1], 1)))
    out = np.concatenate(rows)[:n]
    return out / np.max(np.abs(out)) * np.minimum(1, (n - np.arange(n)) / 2000)


def echo(signal, delay=0.11, feedback=0.35, count=4):
    step = int(RATE * delay)
    out = np.concatenate([signal, np.zeros(step * count)])
    for i in range(1, count + 1):
        out[step * i:step * i + len(signal)] += signal * feedback ** i
    return out


def mix(*parts):
    n = max(int(RATE * at) + len(s) for at, s in parts)
    out = np.zeros(n)
    for at, s in parts:
        i = int(RATE * at)
        out[i:i + len(s)] += s
    return out


def save(name, signal, peak=0.8):
    signal = signal / np.max(np.abs(signal)) * peak
    fade = min(len(signal), 400)
    signal[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((signal * 32767).astype("<i2").tobytes())


def notes(freqs, gap, seconds=1.2):
    return echo(mix(*[(i * gap, pluck(f, seconds, 0.8)) for i, f in enumerate(freqs)]))


def effects():
    x = t(0.18)
    save("arrow", band(noise(len(x)), 1500, 6000) * decay(x, 30) + 0.5 * sweep(x, 900, 300, 25) * decay(x, 28), 0.45)
    x = t(0.4)
    crackle = band(noise(len(x)), 800, 9000) * (noise(len(x)) > 0.3) * decay(x, 12)
    save("zap", crackle + 0.5 * np.sign(sweep(x, 1800, 90, 18)) * decay(x, 16), 0.5)
    x = t(0.6)
    save("water", band(noise(len(x)), 200, 1500) * np.sin(np.pi * np.minimum(1, x / 0.6)) ** 0.6 * decay(x, 5) + 0.3 * sweep(x, 200, 500, 6) * decay(x, 9), 0.4)
    x = t(0.3)
    save("wind", band(noise(len(x)), 1800, 5000) * np.sin(np.pi * x / 0.3) ** 2, 0.25)
    x = t(0.25)
    save("lava_shot", sweep(x, 220, 60, 14) * decay(x, 12) + 0.4 * band(noise(len(x)), 100, 900) * decay(x, 18), 0.55)
    x = t(0.8)
    save("explosion", sweep(x, 140, 35, 8) * decay(x, 5) + band(noise(len(x)), 40, 1400) * decay(x, 6), 0.7)
    save("steam", band(noise(len(x)), 1500, 9000) * decay(x, 6) + 0.6 * sweep(x, 160, 50, 10) * decay(x, 9), 0.55)
    save("freeze", mix(*[(i * 0.025, np.sin(2 * np.pi * f * t(0.5)) * decay(t(0.5), 10)) for i, f in enumerate([2093, 2637, 3136, 4186])]), 0.4)
    save("shatter", mix(*[(i * 0.018, np.sin(2 * np.pi * rng.uniform(2500, 7000) * t(0.25)) * decay(t(0.25), 22)) for i in range(12)]) + 0.5 * np.pad(band(noise(8000), 3000, 9000) * decay(t(8000 / RATE), 25), (0, int(RATE * 0.198) + int(RATE * 0.25) - 8000)), 0.45)
    x = t(0.35)
    save("build", sweep(x, 180, 70, 20) * decay(x, 14) + 0.5 * band(noise(len(x)), 300, 2500) * decay(x, 30), 0.7)
    save("sell", notes([880, 1175], 0.06, 0.4), 0.4)
    save("upgrade", notes([440, 554, 659, 880], 0.07, 0.9), 0.55)
    x = t(0.16)
    save("kill", sweep(x, 420, 110, 22) * decay(x, 22) + 0.3 * band(noise(len(x)), 500, 3000) * decay(x, 35), 0.35)
    x = t(0.9)
    save("leak", sweep(x, 240, 80, 3) * decay(x, 3.5) + 0.5 * sweep(x, 254, 85, 3) * decay(x, 3.5), 0.7)
    x = t(1.8)
    swell = np.minimum(1, x / 0.15) * np.minimum(1, (1.8 - x) / 0.6)
    horn = sum(np.sin(2 * np.pi * 146.8 * k * x + 0.3 * np.sin(2 * np.pi * 5 * x)) / k for k in range(1, 7))
    save("horn", echo(horn * swell, 0.2, 0.3, 3), 0.5)
    x = t(1.6)
    growl = np.sign(sweep(x, 95, 45, 1.5)) * (1 + 0.6 * np.sin(2 * np.pi * 27 * x))
    save("roar", band(growl + 0.8 * noise(len(x)), 50, 900) * np.minimum(1, x / 0.1) * decay(x, 1.6), 0.8)
    save("boon", notes([293.7, 440, 587.3, 740, 880], 0.09, 1.6), 0.6)
    save("pandora", echo(mix(*[(i * 0.12, pluck(f, 1.6, 0.4)) for i, f in enumerate([220, 207.7, 155.6, 146.8])]), 0.17, 0.5, 5), 0.65)
    save("petrify", band(noise(int(RATE * 0.7)), 80, 700) * decay(t(0.7), 5) * (1 + np.sign(np.sin(2 * np.pi * 21 * t(0.7)))), 0.7)
    x = t(0.06)
    save("click", np.sin(2 * np.pi * 700 * x) * decay(x, 70), 0.3)
    save("deny", np.sign(np.sin(2 * np.pi * 130 * t(0.16))) * decay(t(0.16), 14), 0.25)
    save("win", notes([293.7, 370, 440, 587.3, 740, 880, 1174.7], 0.13, 2.5), 0.7)
    save("lose", echo(mix(*[(i * 0.35, pluck(f, 2.4, 0.4)) for i, f in enumerate([293.7, 261.6, 220, 146.8])]), 0.25, 0.4, 4), 0.7)


def music():
    """A slow lyre piece in D Dorian over a drone; the end wraps into the start."""
    beat = 0.42
    bars = 32
    length = int(RATE * beat * 6 * bars)
    out = np.zeros((length, 2))
    scale = [146.83, 164.81, 174.61, 196.0, 220.0, 246.94, 261.63]

    def note(step):
        return scale[step % 7] * 2 ** (step // 7)

    def put(at, signal, gain, pan):
        i = (int(at * RATE) + np.arange(len(signal))) % length
        np.add.at(out, (i, 0), signal * gain * (1 - pan))
        np.add.at(out, (i, 1), signal * gain * pan)

    roots = [0, 0, 5, 4, 0, 3, 4, 0]
    step = 7
    for bar in range(bars):
        root = roots[bar % 8]
        start = bar * 6 * beat
        for k, offset in enumerate([0, 4, 7, 9, 7, 4]):
            put(start + k * beat, pluck(note(root + offset) / 2, 2.4, 0.45), 0.16 if k else 0.26, 0.35)
        if bar % 8 >= 2:
            pattern = [(0, 2), (2, 1), (3, 2), (5, 1)] if bar % 2 == 0 else [(0, 3), (3, 1), (4, 2)]
            for at, _ in pattern:
                step = int(np.clip(step + rng.choice([-2, -1, -1, 1, 1, 2]), 5, 14))
                tone = step if at else root + 7
                put(start + at * beat, echo(pluck(note(tone), 2.6, 0.75), beat * 1.5, 0.35, 3), 0.17, 0.65)
        if bar >= 8:
            hit = t(0.5)
            for at, gain in [(0, 0.30), (3, 0.16), (5, 0.10)]:
                put(start + at * beat, sweep(hit, 110, 55, 20) * decay(hit, 9), gain, 0.5)
    x = np.arange(length) / RATE
    cycle = 2 * np.pi * x / (length / RATE)
    for freq, pan in [(73.42, 0.45), (110.0, 0.55), (146.83, 0.5)]:
        whole = round(freq * length / RATE)
        tone = np.sin(whole * cycle) * (0.6 + 0.4 * np.sin(cycle * 4 + freq)) * 0.05
        out[:, 0] += tone * (1 - pan)
        out[:, 1] += tone * pan
    out = out / np.max(np.abs(out)) * 0.7
    raw = (out * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "4", str(OUT / "music.ogg")], input=raw, check=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    effects()
    music()
