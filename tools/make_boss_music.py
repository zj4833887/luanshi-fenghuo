#!/usr/bin/env python3
"""Synthesize the seven looping boss themes used by 《乱世烽火》.

The tracks are deterministic, stdlib-only 16-bit mono WAV files so they can be
regenerated on any machine without extra packages or copyrighted samples.
Each boss family gets its own tempo, mode, lead timbre and percussion feel.
"""

from __future__ import annotations

import argparse
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUT = ROOT / "assets" / "audio"

SAMPLE_RATE = 22050
DURATION_SECONDS = 8.0
TAU = math.pi * 2.0


def midi_to_hz(note: float) -> float:
    return 440.0 * (2.0 ** ((note - 69.0) / 12.0))


def scale_note(root_midi: int, scale: list[int], degree: int) -> float:
    octave, index = divmod(degree, len(scale))
    return float(root_midi + octave * 12 + scale[index])


def add_tone(
    buffer: list[float],
    start: float,
    duration: float,
    frequency: float,
    amplitude: float,
    wave_kind: str,
    attack: float = 0.012,
    release: float = 0.06,
    detune: float = 0.0,
) -> None:
    start_index = int(start * SAMPLE_RATE)
    frame_count = min(int(duration * SAMPLE_RATE), len(buffer) - start_index)
    if frame_count <= 0:
        return
    attack = max(attack, 0.001)
    release = max(release, 0.001)
    inv_sr = 1.0 / SAMPLE_RATE
    for index in range(frame_count):
        time_value = index * inv_sr
        envelope = min(time_value / attack, 1.0)
        remaining = duration - time_value
        if remaining < release:
            envelope *= max(remaining / release, 0.0)
        phase = TAU * frequency * time_value
        if wave_kind == "sine":
            value = math.sin(phase)
        elif wave_kind == "triangle":
            value = 2.0 * abs(2.0 * ((frequency * time_value) % 1.0) - 1.0) - 1.0
        elif wave_kind == "square":
            value = 1.0 if math.sin(phase) >= 0.0 else -1.0
        elif wave_kind == "saw":
            value = 2.0 * ((frequency * time_value) % 1.0) - 1.0
        else:
            value = math.sin(phase) + 0.35 * math.sin(phase * 2.0)
        if detune > 0.0:
            value += 0.45 * math.sin(phase * (1.0 + detune))
        buffer[start_index + index] += value * envelope * amplitude


def add_noise(
    buffer: list[float],
    start: float,
    duration: float,
    amplitude: float,
    rng: random.Random,
    decay: float = 18.0,
    lowpass: float = 0.0,
) -> None:
    start_index = int(start * SAMPLE_RATE)
    frame_count = min(int(duration * SAMPLE_RATE), len(buffer) - start_index)
    if frame_count <= 0:
        return
    smoothed = 0.0
    for index in range(frame_count):
        time_value = index / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        if lowpass > 0.0:
            smoothed += lowpass * (noise - smoothed)
            noise = smoothed
        envelope = math.exp(-decay * time_value)
        buffer[start_index + index] += noise * envelope * amplitude


def add_kick(
    buffer: list[float], start: float, amplitude: float, low_hz: float = 44.0
) -> None:
    start_index = int(start * SAMPLE_RATE)
    duration = 0.22
    frame_count = min(int(duration * SAMPLE_RATE), len(buffer) - start_index)
    if frame_count <= 0:
        return
    phase = 0.0
    for index in range(frame_count):
        time_value = index / SAMPLE_RATE
        progress = time_value / duration
        frequency = low_hz + 76.0 * math.exp(-progress * 12.0)
        phase += TAU * frequency / SAMPLE_RATE
        envelope = math.exp(-progress * 5.5)
        buffer[start_index + index] += math.sin(phase) * envelope * amplitude


def add_bell(
    buffer: list[float], start: float, duration: float, frequency: float, amplitude: float
) -> None:
    start_index = int(start * SAMPLE_RATE)
    frame_count = min(int(duration * SAMPLE_RATE), len(buffer) - start_index)
    if frame_count <= 0:
        return
    for index in range(frame_count):
        time_value = index / SAMPLE_RATE
        envelope = math.exp(-time_value * 3.2)
        phase = TAU * frequency * time_value
        value = (
            math.sin(phase)
            + 0.35 * math.sin(phase * 2.76)
            + 0.18 * math.sin(phase * 5.4)
        )
        buffer[start_index + index] += value * envelope * amplitude


def render_track(spec: dict) -> list[float]:
    bpm = float(spec["bpm"])
    beats = DURATION_SECONDS * bpm / 60.0
    total_steps = int(round(beats * 2.0))
    step_duration = DURATION_SECONDS / float(total_steps)
    root_midi = int(spec["root"])
    scale = spec["scale"]
    lead_pattern = spec["lead"]
    bass_pattern = spec["bass"]
    rng = random.Random(int(spec["seed"]))
    frame_count = int(SAMPLE_RATE * DURATION_SECONDS)
    buffer = [0.0] * frame_count

    for step in range(total_steps):
        step_start = step * step_duration
        beat_in_bar = step % 8

        lead_degree = lead_pattern[step % len(lead_pattern)]
        if lead_degree is not None:
            note_midi = scale_note(root_midi + 12, scale, int(lead_degree))
            add_tone(
                buffer,
                step_start,
                step_duration * 0.92,
                midi_to_hz(note_midi),
                float(spec["lead_amp"]),
                str(spec["lead_wave"]),
                attack=0.01,
                release=step_duration * 0.35,
                detune=0.004,
            )
            if bool(spec.get("octave_double", False)):
                add_tone(
                    buffer,
                    step_start,
                    step_duration * 0.72,
                    midi_to_hz(note_midi + 12),
                    float(spec["lead_amp"]) * 0.28,
                    "sine",
                )

        bass_degree = bass_pattern[step % len(bass_pattern)]
        if bass_degree is not None:
            bass_midi = scale_note(root_midi - 12, scale, int(bass_degree))
            add_tone(
                buffer,
                step_start,
                step_duration * 1.85,
                midi_to_hz(bass_midi),
                float(spec["bass_amp"]),
                str(spec["bass_wave"]),
                attack=0.02,
                release=0.08,
                detune=0.002,
            )

        style = str(spec["drums"])
        if style == "taiko":
            if beat_in_bar in (0, 4):
                add_kick(buffer, step_start, 0.34, 40.0)
            if beat_in_bar in (2, 6):
                add_noise(buffer, step_start, 0.12, 0.14, rng, 26.0, 0.28)
            if beat_in_bar == 7:
                add_noise(buffer, step_start, 0.07, 0.06, rng, 42.0, 0.8)
        elif style == "march":
            if beat_in_bar in (0, 2, 4, 6):
                add_kick(buffer, step_start, 0.26, 48.0)
            if beat_in_bar in (2, 6):
                add_noise(buffer, step_start, 0.16, 0.18, rng, 20.0, 0.2)
            if step % 2 == 1:
                add_noise(buffer, step_start, 0.04, 0.045, rng, 55.0, 0.9)
        elif style == "tribal":
            if beat_in_bar in (0, 3, 4, 7):
                add_kick(buffer, step_start, 0.3, 36.0 if beat_in_bar in (0, 4) else 54.0)
            if beat_in_bar in (2, 6):
                add_noise(buffer, step_start, 0.1, 0.12, rng, 30.0, 0.45)
        elif style == "clock":
            if step % 2 == 0:
                add_noise(buffer, step_start, 0.03, 0.055, rng, 75.0, 0.9)
            if beat_in_bar in (0, 4):
                add_kick(buffer, step_start, 0.2, 42.0)
        elif style == "flow":
            if beat_in_bar in (0, 4):
                add_kick(buffer, step_start, 0.22, 46.0)
            if beat_in_bar in (2, 6):
                add_noise(buffer, step_start, 0.1, 0.1, rng, 28.0, 0.55)
            if step % 4 == 2:
                add_bell(buffer, step_start, 0.7, midi_to_hz(scale_note(root_midi + 24, scale, 4)), 0.045)
        elif style == "icy":
            if beat_in_bar in (0, 4):
                add_kick(buffer, step_start, 0.18, 40.0)
            if step % 4 == 1:
                add_bell(buffer, step_start, 1.2, midi_to_hz(scale_note(root_midi + 24, scale, 2)), 0.055)
            if step % 8 == 6:
                add_noise(buffer, step_start, 0.35, 0.045, rng, 8.0, 0.7)

        if bool(spec.get("bells", False)) and beat_in_bar in (0, 6):
            bell_note = scale_note(root_midi + 24, scale, 4)
            add_bell(buffer, step_start, 0.85, midi_to_hz(bell_note), 0.05)

    # Keep the loop seam click-free.
    fade_in = int(0.006 * SAMPLE_RATE)
    fade_out = int(0.07 * SAMPLE_RATE)
    for index in range(fade_in):
        buffer[index] *= index / float(fade_in)
    for index in range(fade_out):
        buffer[frame_count - 1 - index] *= index / float(fade_out)

    peak = max(1e-6, max(abs(value) for value in buffer))
    gain = 0.86 / peak
    return [max(-0.96, min(0.96, value * gain)) for value in buffer]


def write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SAMPLE_RATE)
        payload = bytearray()
        for value in samples:
            payload.extend(struct.pack("<h", int(value * 32767.0)))
        handle.writeframes(bytes(payload))


TRACKS = {
    "music_boss_zhangjiao": {
        "bpm": 105,
        "root": 50,
        "scale": [0, 2, 3, 5, 7, 8, 10],
        "lead": [0, None, 2, 3, None, 2, 4, None, 3, None, 2, 0, None, 1, 2, None],
        "bass": [0, None, 0, None, -3, None, 1, None],
        "lead_wave": "triangle",
        "bass_wave": "sine",
        "lead_amp": 0.26,
        "bass_amp": 0.28,
        "drums": "taiko",
        "bells": True,
        "seed": 101,
    },
    "music_boss_lvbu": {
        "bpm": 135,
        "root": 52,
        "scale": [0, 2, 3, 5, 7, 8, 10],
        "lead": [0, 0, 3, None, 4, 3, 2, None, 0, 0, 3, 4, None, 5, 4, 3],
        "bass": [0, 0, None, 0, -2, -2, None, 1],
        "lead_wave": "saw",
        "bass_wave": "square",
        "lead_amp": 0.2,
        "bass_amp": 0.22,
        "drums": "march",
        "seed": 202,
    },
    "music_boss_yanliang_wenchou": {
        "bpm": 120,
        "root": 45,
        "scale": [0, 2, 3, 5, 7, 8, 10],
        "lead": [0, 2, 4, 2, 5, 4, 2, 0, 1, 3, 5, 3, 6, 5, 3, 1],
        "bass": [0, None, 0, 1, -2, None, -2, 0],
        "lead_wave": "triangle",
        "bass_wave": "triangle",
        "lead_amp": 0.23,
        "bass_amp": 0.24,
        "drums": "march",
        "octave_double": True,
        "seed": 303,
    },
    "music_boss_zhouyu": {
        "bpm": 112.5,
        "root": 54,
        "scale": [0, 2, 4, 5, 7, 9, 11],
        "lead": [0, 2, 4, 5, 4, 2, 0, None, 1, 3, 5, 6, 5, 3, 1, None],
        "bass": [0, None, 2, None, -2, None, 1, None],
        "lead_wave": "sine",
        "bass_wave": "triangle",
        "lead_amp": 0.26,
        "bass_amp": 0.24,
        "drums": "flow",
        "bells": True,
        "seed": 404,
    },
    "music_boss_simayi": {
        "bpm": 90,
        "root": 48,
        "scale": [0, 2, 3, 5, 7, 8, 11],
        "lead": [0, None, 1, None, 3, None, 2, None, 0, None, 4, None, 3, None, 1, None],
        "bass": [0, None, 0, None, -2, None, -2, None],
        "lead_wave": "square",
        "bass_wave": "saw",
        "lead_amp": 0.16,
        "bass_amp": 0.25,
        "drums": "clock",
        "seed": 505,
    },
    "music_boss_menghuo": {
        "bpm": 127.5,
        "root": 43,
        "scale": [0, 2, 3, 5, 7, 10],
        "lead": [0, 1, 2, 1, 3, 2, 1, 0, 2, 3, 4, 3, 2, 1, 0, None],
        "bass": [0, None, 1, None, 0, None, -2, None],
        "lead_wave": "triangle",
        "bass_wave": "sine",
        "lead_amp": 0.24,
        "bass_amp": 0.27,
        "drums": "tribal",
        "seed": 606,
    },
    "music_boss_zuoci": {
        "bpm": 97.5,
        "root": 47,
        "scale": [0, 2, 3, 5, 7, 8, 10],
        "lead": [0, None, 2, 4, None, 3, None, 1, 0, None, 2, 5, None, 4, None, 2],
        "bass": [0, None, None, 1, -2, None, None, 0],
        "lead_wave": "sine",
        "bass_wave": "triangle",
        "lead_amp": 0.22,
        "bass_amp": 0.22,
        "drums": "icy",
        "bells": True,
        "octave_double": True,
        "seed": 707,
    },
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    for name, spec in TRACKS.items():
        samples = render_track(spec)
        path = args.out / f"{name}.wav"
        write_wav(path, samples)
        print(f"wrote {path} ({path.stat().st_size / 1024:.0f} KB)")


if __name__ == "__main__":
    main()
