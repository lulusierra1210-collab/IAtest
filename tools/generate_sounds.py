#!/usr/bin/env python3
"""Fabrique les effets sonores originaux du jeu dans assets/sounds/ (numpy seul).

Relancer ce script écrase les fichiers WAV remplacés à la main.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(7)


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def sweep(start, end, seconds, shape="sine"):
    t = time(seconds)
    frequency = start * (end / start) ** (t / seconds)
    phase = 2 * np.pi * np.cumsum(frequency) / RATE
    wave_ = np.sin(phase)
    if shape == "square":
        wave_ = np.tanh(wave_ * 4.0)
    return wave_


def noise(seconds, smoothing=1):
    raw = rng.uniform(-1.0, 1.0, int(RATE * seconds))
    if smoothing > 1:
        raw = np.convolve(raw, np.ones(smoothing) / smoothing, mode="same")
        raw /= np.max(np.abs(raw))
    return raw


def envelope(signal, attack=0.004, decay=4.0):
    t = np.arange(len(signal)) / RATE
    length = len(signal) / RATE
    shape = np.minimum(1.0, t / attack) * np.exp(-decay * t / length)
    # Fondu final pour éviter les clics.
    shape *= np.minimum(1.0, (length - t) / 0.008)
    return signal * shape


def notes(frequencies, seconds, decay=3.0):
    return np.concatenate([envelope(sweep(f, f, seconds) + 0.3 * sweep(f * 2, f * 2, seconds), 0.01, decay) for f in frequencies])


def save(name, signal, peak):
    signal = signal / np.max(np.abs(signal)) * peak
    data = (signal * 32767).astype("<i2").tobytes()
    with wave.open(str(OUT / f"{name}.wav"), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(data)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    save("shot_republic", envelope(sweep(1500, 420, 0.11) + 0.25 * noise(0.11), 0.002, 5.0), 0.5)
    save("shot_droid", envelope(sweep(760, 230, 0.12, "square") + 0.2 * noise(0.12, 3), 0.002, 4.5), 0.4)
    save("explosion", envelope(noise(0.9, 14) + 0.8 * sweep(120, 35, 0.9) + 0.4 * noise(0.9, 3) * np.exp(-time(0.9) * 12), 0.003, 4.5), 0.85)
    save("throw", envelope(noise(0.22, 5) * sweep(8, 14, 0.22), 0.08, 2.0), 0.3)
    save("down", envelope(sweep(190, 70, 0.22) + 0.5 * noise(0.22, 10), 0.003, 4.0), 0.55)
    save("order", notes([660, 880], 0.055, 2.0), 0.3)
    save("revive", notes([523, 659, 784], 0.09), 0.35)
    save("capture", notes([440, 660], 0.18), 0.45)
    save("alert", notes([520, 390, 520, 390], 0.11, 1.5), 0.4)
    save("victory", notes([392, 494, 587, 494, 784], 0.16, 2.5), 0.5)
    save("defeat", notes([392, 330, 262, 196], 0.24, 2.5), 0.5)


if __name__ == "__main__":
    main()
