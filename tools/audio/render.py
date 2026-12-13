# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "scipy", "soundfile"]
# ///
"""Render the score, stingers and gameplay effects offline with uv run tools/audio/render.py."""

from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

ROOT = Path(__file__).resolve().parent
DEST = ROOT.parents[1] / "audio"
SR = 44100
BEAT = 0.75
TAU = 2 * np.pi
rng = np.random.default_rng(192)


def clock(seconds):
    return np.arange(round(SR * seconds)) / SR


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def band(s, low=38, high=13500):
    return signal.sosfilt(
        signal.butter(2, (low, high), btype="bandpass", output="sos", fs=SR), s
    )


def rms(s):
    return np.sqrt(np.mean(s**2))


def fade(t, attack, release):
    return np.minimum(1, t / attack) * np.clip((t[-1] - t) / release, 0, 1)


def bell(note, length=4.1):
    # A soft brass handbell. Fast, slightly inharmonic upper partials and a beating rim.
    t = clock(length)
    phase = TAU * hz(note) * t
    out = np.zeros_like(t)
    for ratio, strength, decay in (
        (0.5, 0.18, 1.35),
        (1, 0.66, 1),
        (1.002, 0.22, 1.6),
        (2.004, 0.3, 2.4),
        (2.711, 0.065, 4.2),
        (3.03, 0.082, 4),
        (4.16, 0.036, 6),
        (5.36, 0.029, 12),
    ):
        out += strength * np.sin(phase * ratio) * np.exp(-t * decay)
    out += 0.092 * band(rng.normal(size=len(t)), 600, 3800) * np.exp(-100 * t)
    return out * fade(t, 0.0035, length * 0.28)


def reed(note, length, vocal=False):
    # Small ensemble with unsynchronised bow changes and air noise.
    t = clock(length)
    out = np.zeros_like(t)
    drift = rng.uniform(0.08, 0.35)
    f = hz(note)
    for detune in (-0.003, 0, 0.0038):
        pitch = TAU * f * (1 + detune) * t + rng.uniform(0, TAU)
        pitch += np.sin(t * rng.uniform(28, 32)) * f * 0.00045
        pitch += np.sin(t * TAU * drift) * f * 0.0024
        for h in range(1, 11):
            amplitude = 1 / (h**1.45)
            if vocal:
                amplitude += 0.21 * np.exp(-(((f * h - 580) / 140) ** 2))
                amplitude += 0.12 * np.exp(-(((f * h - 1020) / 150) ** 2))
            out += amplitude * np.sin(pitch * h)
    out += 0.07 * band(rng.normal(size=len(t)), 950, 3350)
    out *= 1 + 0.2 * np.sin(t * TAU * drift + rng.uniform(0, TAU))
    return out * fade(t, min(0.85, length * 0.21), length * 0.32) / 3


def drum(freq):
    t = clock(1.25)
    phase = TAU * (freq * t + 1.45 * (1 - np.exp(-34 * t)))
    shell = np.sin(phase) + 0.38 * np.sin(1.59 * phase) * np.exp(-1.6 * t)
    skin = band(rng.normal(size=len(t)), 200, 4500)
    return (shell * np.exp(-4 * t) + 1.1 * skin * np.exp(-30 * t)) * fade(t, 0.002, 0.3)


def place(track, sound, seconds, level, pan=0):
    # Wrap note tails back into the downbeat, including the last chord's decay.
    pos = round(seconds * SR) % len(track)
    n = min(len(track) - pos, len(sound))
    stereo = sound[:, None] * (level * np.sqrt([1 - pan, 1 + pan]))
    track[pos : pos + n] += stereo[:n]
    if n < len(sound):
        track[: len(sound) - n] += stereo[n:]


def chapel(track, decay, wet, wrap=True):
    t = clock(decay)
    for side in range(2):
        tail = (
            band(rng.normal(size=len(t)), 160, 4200)
            * np.exp(-6 * t / decay)
            * fade(t, 0.07, 0.5)
        )
        tail[: int(0.018 * SR)] = 0.0
        tail *= wet / np.linalg.norm(tail)
        for delay, amount in (
            (0.034, 0.52),
            (0.077, 0.4),
            (0.126, 0.28),
            (0.255, 0.21),
        ):
            index = int((delay + side * 0.006) * SR)
            if index < len(tail):
                tail[index] += amount * wet
        echo = signal.oaconvolve(track[:, side], tail)
        track[:, side] += echo[: len(track)]
        if wrap:
            track[: len(tail) - 1, side] += echo[len(track) :]


def save(name, data, loop=False, level=0.12):
    # Keep peaks below full scale, including when several voices share a beat.
    for side in range(data.shape[1]):
        data[:, side] = band(data[:, side], 30, 15700)
    data = np.tanh(data * (level / rms(data))) * 0.84
    path = DEST / (name + (".ogg" if loop else ".wav"))
    with sf.SoundFile(path, "w", SR, 2, subtype="VORBIS" if loop else "PCM_16") as out:
        for start in range(0, len(data), 4096):
            out.write(data[start : start + 4096])
    print(
        f"{name:12s} {len(data) / SR:6.2f} s  RMS {20 * np.log10(rms(data)):5.1f} dB",
        flush=True,
    )


def score():
    # "Last Tide" — four phrases in D minor. Each row spans two measures.
    # The left hand, bell melody, and answering viola are separately voiced.
    phrases = [
        (38, [50, 57, 64, 65], [(0, 74), (1.5, 69), (2, 76), (3.5, 77), (6, 72)]),
        (34, [46, 53, 57, 62], [(0, 74), (3, 69), (5.5, 65), (6.5, 69)]),
        (31, [50, 55, 58, 65], [(0, 70), (1.5, 69), (2, 67), (4.5, 62)]),
        (33, [52, 57, 61, 64], [(0, 64), (2.5, 73), (6, 69)]),
        (
            38,
            [50, 53, 57, 64],
            [(0, 74), (1.5, 69), (2, 76), (3.5, 77), (5, 81), (6, 79)],
        ),
        (36, [48, 55, 60, 64], [(0, 76), (3, 72), (4.5, 67), (7, 64)]),
        (34, [46, 53, 58, 62], [(0, 65), (2.5, 69), (3, 70), (5, 74)]),
        (33, [45, 52, 61, 64], [(0, 73), (4, 69), (6, 64)]),
        (29, [48, 53, 57, 64], [(0, 69), (2, 72), (4.5, 77), (6, 81)]),
        (36, [48, 52, 55, 62], [(0, 79), (1, 76), (3, 72), (6, 67)]),
        (31, [46, 53, 58, 62], [(0, 70), (1.5, 74), (2, 77), (5, 74)]),
        (38, [50, 57, 62, 65], [(0, 69), (1, 65), (4, 62)]),
        (34, [46, 53, 60, 62], [(0, 74), (1.5, 65), (2, 72), (4, 74), (6, 81)]),
        (31, [50, 55, 58, 65], [(0, 79), (2, 77), (3.5, 74), (6, 70)]),
        (33, [45, 52, 61, 64], [(0, 69), (2.5, 73), (5, 76), (6.5, 73)]),
        (38, [50, 53, 57, 62], [(0, 74), (5.5, 69)]),
    ]
    tide = np.zeros((round(SR * len(phrases) * 8 * BEAT), 2), dtype=np.float32)
    pulse = np.zeros_like(tide)
    for i, (bass, chord, melody) in enumerate(phrases):
        start = BEAT * 8 * i
        place(tide, reed(bass, 7.8), start - 0.4, 0.54)
        for j, note in enumerate(chord):
            place(
                tide,
                reed(note, 7.6, j > 1),
                start - 0.5 + 0.18 * j,
                0.2,
                (-1) ** j * 0.56,
            )
        for j, (beat, note) in enumerate(melody):
            onset = start + BEAT * beat + rng.uniform(-0.015, 0.015)
            place(tide, bell(note), onset, 0.33 if j else 0.47, 0.13)
            if 4 <= i <= 13 and j in (0, len(melody) - 1):
                place(tide, reed(note - 12, 3.0, vocal=True), onset - 0.15, 0.29, -0.23)
        if i % 4 == 0:
            place(tide, bell(50, 6), start, 0.54, -0.24)

        # The matching combat stem has its own room and can enter on any beat.
        for j, beat in enumerate([0, 1.5, 3, 4, 5.5, 6.5, 7]):
            place(
                pulse,
                drum([66, 119, 98, 71, 143, 98, 119][j]),
                start + BEAT * beat,
                [0.94, 0.38, 0.54, 0.86, 0.33, 0.45, 0.28][j],
                (j % 3 - 1) * 0.28,
            )
        for j in range(16):
            if j in (5, 11) or (i % 4 == 3 and j > 13):
                continue
            note = [bass + 12, chord[1], chord[0], chord[2]][j % 4]
            t = clock(0.42)
            pluck = bell(note, 0.42) * np.exp(-t * 6)
            place(
                pulse,
                pluck,
                start + j * BEAT / 2,
                0.49 if j % 3 == 0 else 0.28,
                (-1) ** j * 0.37,
            )
    chapel(tide, 4.85, 0.55)
    chapel(pulse, 2.6, 0.43)
    save("tide", tide, True, 0.166)
    save("pulse", pulse, True, 0.171)


def stingers():
    for name, notes, spacing, length in (
        ("ui", [74], 0, 0.21),
        ("loot", [81, 86], 0.062, 0.9),
        ("level", [62, 69, 74, 77, 81], 0.096, 2.8),
        ("win", [50, 57, 62, 69, 74, 76, 78, 81, 86], 0.196, 5.6),
    ):
        mix = np.zeros((round(length * SR), 2))
        for j, note in enumerate(notes):
            delay = j * spacing
            place(
                mix,
                bell(note, min(length - delay, 3)),
                delay,
                0.6,
                (j % 2 - 0.5) * 0.42,
            )
            if name == "win" and j in (0, 1, 2, 6):
                place(mix, reed(note - 12, length - delay), delay, 0.40, 0.1)
        chapel(mix, min(2.6, length), 0.45, False)
        mix *= fade(clock(length), 0.002, length * 0.28)[:, None]
        save(name, mix, level=0.095)


def staff():
    # The repeated bolt is broad-band and short to avoid a pitched metronome.
    t = clock(0.43)
    dust = band(rng.normal(size=len(t)), 600, 5000)
    sweep = np.sin(TAU * (380 * t + 28 * (1 - np.exp(-28 * t))))
    shot = (dust + sweep * 0.32) * np.exp(-t * 16) * fade(t, 0.016, 0.2)
    mix = np.zeros((len(t), 2))
    place(mix, shot, 0, 1)
    chapel(mix, 0.42, 0.28, False)
    save("star", mix, level=0.092)
    mix = np.zeros((SR * 4, 2))
    place(mix, bell(50, 4), 0, 1)
    place(mix, bell(57, 3.9), 0.04, 0.58, -0.27)
    place(mix, bell(62, 3.9), 0.066, 0.29, 0.4)
    chapel(mix, 3.6, 0.61, False)
    mix *= fade(clock(4), 0.003, 1.2)[:, None]
    save("bell", mix, level=0.098)


LANDSCAPES = {"orchard", "kiln", "cavern", "glass", "summit"}
ADDITIONS = LANDSCAPES | {"crab", "hart", "drake", "manta", "weaver", "stride"}


def effects(added=False):
    tones = {
        "fire": 50,
        "lightning": 69,
        "ice": 81,
        "water": 62,
        "wind": 65,
        "void": 38,
        "earth": 43,
        "nature": 57,
        "blink": 74,
    }
    for path in sorted((ROOT / "masters").glob("*.mp3")):
        name = path.stem
        if (name in ADDITIONS) != added:
            continue
        s, rate = sf.read(path, always_2d=True)
        assert SR == rate
        if s.shape[1] == 1:
            s = np.repeat(s, 2, axis=1)
        if name == "harbor" or name in LANDSCAPES:
            n = int(0.4 * SR)
            x = np.linspace(0, 1, n)[:, None]
            s[-n:] = s[-n:] * (1 - x) + s[:n] * x
            save(name, s[n:], True, 0.105)
            continue
        # Align the impact, leaving a little space for the attack of the cast.
        onset = np.argmax(abs(s).max(axis=1) > np.max(abs(s)) * 0.08)
        s = s[max(0, onset - int(0.024 * SR)) :]
        s *= fade(np.arange(len(s)) / SR, 0.001, 0.064)[:, None] / rms(s)
        mix = np.pad(s, ((0, int(0.38 * SR)), (0, 0)))
        if name in tones:
            # Give each element a related pitch, even during overlapping casts.
            tone = tones[name]
            place(mix, bell(tone, 0.71), 0, 0.98)
            place(mix, bell(tone + 7, 0.64), 0.033, 0.64, 0.28)
        if name in ("earth", "fire", "lightning", "hurt", "kill", "void"):
            place(mix, drum(81)[: int(0.52 * SR)], 0.012, 0.87)
        chapel(mix, min(1.2, len(mix) / SR), 0.27, False)
        mix *= fade(np.arange(len(mix)) / SR, 0.001, 0.15)[:, None]
        save(name, mix, level=0.105)


if __name__ == "__main__":
    DEST.mkdir(exist_ok=True)
    # Keep the original random sequence for the shipped musical score.
    effects(added=True)
    rng = np.random.default_rng(192)
    effects()
    stingers()
    score()
    staff()
