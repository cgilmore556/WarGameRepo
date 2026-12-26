#!/usr/bin/env python3
"""Procedurally synthesize CC0-equivalent WAV sound effects for Desert Valley RTS."""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

OUT = Path("/workspace/assets/audio")
OUT.mkdir(parents=True, exist_ok=True)
SR = 22050


def write_wav(name: str, samples: np.ndarray) -> None:
    samples = np.clip(samples, -1.0, 1.0)
    pcm = (samples * 32767.0).astype(np.int16)
    path = OUT / name
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"wrote {path} ({len(samples)/SR:.2f}s)")


def env(n: int, attack=0.01, release=0.2) -> np.ndarray:
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    r = np.clip((t[-1] - t) / max(release, 1e-4), 0, 1)
    return a * r


def noise(n: int) -> np.ndarray:
    return np.random.default_rng(7).uniform(-1, 1, n)


def tone(n: int, freq: float, phase=0.0) -> np.ndarray:
    t = np.arange(n) / SR
    return np.sin(2 * math.pi * freq * t + phase)


def click():
    n = int(0.08 * SR)
    s = tone(n, 1400) * 0.35 + tone(n, 2200) * 0.15
    s *= env(n, 0.002, 0.06)
    write_wav("ui_click.wav", s)


def radio():
    n = int(0.18 * SR)
    s = tone(n, 880) * 0.25 + tone(n, 1320) * 0.18
    s *= env(n, 0.005, 0.12)
    write_wav("radio_confirm.wav", s)


def rifle():
    n = int(0.22 * SR)
    burst = np.zeros(n)
    rng = np.random.default_rng(11)
    for i, start in enumerate((0.0, 0.055, 0.11)):
        a = int(start * SR)
        m = int(0.05 * SR)
        shot = rng.uniform(-1, 1, m) * np.linspace(1, 0, m)
        shot += np.sin(2 * math.pi * 180 * np.arange(m) / SR) * np.linspace(0.6, 0, m)
        burst[a : a + m] += shot * 0.7
    write_wav("rifle_burst.wav", burst)


def cannon():
    n = int(0.7 * SR)
    t = np.arange(n) / SR
    boom = np.sin(2 * math.pi * 55 * t) * np.exp(-t * 6)
    crack = noise(n) * np.exp(-t * 18) * 0.7
    body = np.sin(2 * math.pi * 90 * t) * np.exp(-t * 8) * 0.5
    write_wav("tank_cannon.wav", boom * 0.9 + crack + body)


def rocket():
    n = int(0.85 * SR)
    t = np.arange(n) / SR
    whoosh = noise(n) * np.clip(t * 4, 0, 1) * np.exp(-t * 2.2)
    hiss = np.sin(2 * math.pi * (420 + 180 * t) * t) * np.exp(-t * 1.8) * 0.25
    write_wav("rocket_launch.wav", whoosh * 0.55 + hiss)


def explosion(name="explosion.wav", dur=0.9, deep=70):
    n = int(dur * SR)
    t = np.arange(n) / SR
    boom = np.sin(2 * math.pi * deep * t) * np.exp(-t * 4.5)
    rumble = noise(n) * np.exp(-t * 3.2)
    crack = noise(n) * np.exp(-t * 22) * 0.8
    write_wav(name, boom * 0.85 + rumble * 0.55 + crack * 0.4)


def heli_loop():
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    chop = (np.sin(2 * math.pi * 18 * t) ** 8) * 0.55
    whir = np.sin(2 * math.pi * 90 * t) * 0.12
    air = noise(n) * 0.08
    s = chop + whir + air
    # fade loop edges
    fade = int(0.04 * SR)
    s[:fade] *= np.linspace(0, 1, fade)
    s[-fade:] *= np.linspace(1, 0, fade)
    write_wav("heli_rotor.wav", s)


def place():
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    s = np.sin(2 * math.pi * 220 * t) * np.exp(-t * 8) * 0.4
    s += noise(n) * np.exp(-t * 14) * 0.2
    write_wav("building_place.wav", s)


def sting(name, freqs, dur=1.1):
    n = int(dur * SR)
    s = np.zeros(n)
    for i, f in enumerate(freqs):
        start = int(i * 0.16 * SR)
        m = n - start
        tt = np.arange(m) / SR
        s[start:] += np.sin(2 * math.pi * f * tt) * np.exp(-tt * 2.4) * 0.28
    write_wav(name, s)


def harvest():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    s = noise(n) * np.exp(-t * 6) * 0.25
    s += np.sin(2 * math.pi * 140 * t) * np.exp(-t * 7) * 0.2
    write_wav("harvest.wav", s)


def autocannon():
    n = int(0.18 * SR)
    rng = np.random.default_rng(3)
    s = rng.uniform(-1, 1, n) * np.linspace(1, 0, n)
    s += np.sin(2 * math.pi * 240 * np.arange(n) / SR) * np.linspace(0.4, 0, n)
    write_wav("autocannon.wav", s * 0.7)


if __name__ == "__main__":
    click()
    radio()
    rifle()
    cannon()
    rocket()
    explosion()
    explosion("explosion_heavy.wav", 1.2, 48)
    heli_loop()
    place()
    sting("victory.wav", [392, 494, 587, 784], 1.4)
    sting("defeat.wav", [330, 262, 196, 147], 1.5)
    harvest()
    autocannon()
    print("audio done")
