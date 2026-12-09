#!/usr/bin/env python3
"""Composes and renders MINE MILITIA's two original music loops.

    python3 tools/make_music.py      (needs numpy and ffmpeg)

Everything is synthesised here, so the game ships no third-party audio.
"""
import os
import subprocess
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "music")
rng = np.random.default_rng(11)


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12.0)


def env(n, attack, decay):
    t = np.arange(n) / RATE
    return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / decay)


def saw(freq, n, detune=0.0):
    t = np.arange(n) / RATE
    out = np.zeros(n)
    # a few harmonics only, which keeps the tone warm and free of aliasing
    for d in (-detune, detune):
        for h in range(1, 9):
            out += np.sin(2 * np.pi * freq * (1 + d) * h * t) / h
    return out * 0.3


def square(freq, n):
    t = np.arange(n) / RATE
    return sum(np.sin(2 * np.pi * freq * h * t) / h for h in (1, 3, 5, 7)) * 0.8


def kick():
    n = int(RATE * 0.32)
    t = np.arange(n) / RATE
    freq = 46 + 120 * np.exp(-t / 0.03)
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * env(n, 0.001, 0.12)


def noise(n):
    return rng.uniform(-1, 1, n)


def bright(x):
    return x - np.concatenate(([0.0], x[:-1]))


def snare():
    n = int(RATE * 0.22)
    t = np.arange(n) / RATE
    return bright(noise(n)) * env(n, 0.001, 0.06) * 0.7 + np.sin(2 * np.pi * 190 * t) * env(n, 0.001, 0.05) * 0.6


def hat(length=0.05):
    n = int(RATE * length)
    return bright(bright(noise(n))) * env(n, 0.001, length / 3) * 0.28


class Track:
    def __init__(self, bpm, bars):
        self.step = 60.0 / bpm / 4.0  # one sixteenth
        self.n = int(round(bars * 16 * self.step * RATE))
        self.left = np.zeros(self.n)
        self.right = np.zeros(self.n)

    def add(self, sixteenth, sound, gain=1.0, pan=0.0):
        start = int(round(sixteenth * self.step * RATE)) % self.n
        idx = (start + np.arange(len(sound))) % self.n  # tails wrap: seamless loop
        np.add.at(self.left, idx, sound * gain * min(1.0, 1.0 - pan))
        np.add.at(self.right, idx, sound * gain * min(1.0, 1.0 + pan))

    def note(self, sixteenth, midi, length, voice, gain, pan=0.0):
        n = int(length * self.step * RATE)
        if voice == "bass":
            sound = (saw(hz(midi), n) * 0.7 + np.sin(2 * np.pi * hz(midi) * np.arange(n) / RATE)) * env(n, 0.004, 0.25)
        elif voice == "lead":
            sound = square(hz(midi), n) * env(n, 0.006, 0.22)
        elif voice == "pluck":
            sound = saw(hz(midi), n, 0.003) * env(n, 0.002, 0.09)
        else:  # pad
            sound = saw(hz(midi), n, 0.006) * env(n, 0.12, 3.0)
        sound[-300:] *= np.linspace(1, 0, 300)
        self.add(sixteenth, sound, gain, pan)

    def save(self, name):
        mix = np.stack([self.left, self.right], axis=1)
        mix = np.tanh(mix * 0.9)
        mix *= 0.89 / np.max(np.abs(mix))
        path = os.path.join(OUT, name)
        with wave.open(path + ".wav", "wb") as f:
            f.setnchannels(2)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((mix * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path + ".wav", "-c:a", "libvorbis", "-q:a", "4", path + ".ogg"], check=True)
        os.remove(path + ".wav")
        print(name, round(self.n / RATE, 2), "seconds")


# D minor: Dm - Bb - F - C
CHORDS = [(38, [62, 65, 69]), (34, [58, 62, 65]), (41, [60, 65, 69]), (36, [60, 64, 67])]
HOOK = [  # (sixteenth within two bars, midi note, length)
    [(0, 74, 3), (3, 77, 3), (6, 81, 4), (12, 79, 2), (14, 77, 2), (16, 74, 6), (24, 72, 2), (26, 74, 4)],
    [(0, 81, 2), (2, 81, 2), (6, 79, 3), (10, 77, 3), (14, 76, 2), (16, 77, 3), (19, 76, 3), (22, 72, 6)],
]


def battle():
    """Driving 128 BPM loop: four-on-the-floor, off-beat bass and a hook."""
    t = Track(128, 32)
    for bar in range(32):
        at = bar * 16
        root, chord = CHORDS[bar % 4]
        part = (bar // 8) % 4  # intro groove, hook, breakdown, full
        for beat in range(4):
            if part != 2 or beat in (0, 2):
                t.add(at + beat * 4, kick(), 0.95)
            t.add(at + beat * 4 + 2, hat(0.09), 0.8, 0.3)
        for s in range(16):
            t.add(at + s, hat(), 0.5 if s % 2 else 0.3, -0.35)
        for s in (4, 12):
            t.add(at + s, snare(), 0.7)
        if bar % 8 == 7:  # fill into the next section
            for s in (10, 11, 13, 14, 15):
                t.add(at + s, snare(), 0.3 + s * 0.02)
        for s, up in ((2, 0), (3, 12), (6, 0), (10, 0), (11, 12), (14, 7)):
            t.note(at + s, root + up, 2, "bass", 0.42)
        for k, note in enumerate(chord):
            t.note(at, note, 16, "pad", 0.05 if part != 2 else 0.09, (k - 1) * 0.5)
        if part in (2, 3):
            for s in range(0, 16, 2):
                t.note(at + s, chord[(s // 2) % 3] + 12, 2, "pluck", 0.17, 0.45 if s % 4 else -0.45)
    for bar in range(0, 32, 2):
        if (bar // 8) % 4 in (1, 3):
            for s, note, length in HOOK[(bar // 2) % 2]:
                t.note(bar * 16 + s, note, length, "lead", 0.17)
                t.note(bar * 16 + s + 3, note, length, "lead", 0.05, 0.6)  # echo
    t.save("battle")


def menu():
    """Relaxed 96 BPM head-nodding loop for the lobby."""
    t = Track(96, 16)
    for bar in range(16):
        at = bar * 16
        root, chord = CHORDS[bar % 4]
        for s in (0, 7, 10):
            t.add(at + s, kick(), 0.8)
        for s in (4, 12):
            t.add(at + s, snare(), 0.5)
        for s in range(0, 16, 2):
            t.add(at + s + (0.25 if s % 4 else 0), hat(), 0.55, 0.3)
        for s, length, up in ((0, 4, 0), (7, 2, 0), (10, 3, 12), (14, 2, 7)):
            t.note(at + s, root + up, length, "bass", 0.38)
        for k, note in enumerate(chord):
            t.note(at, note, 16, "pad", 0.08, (k - 1) * 0.6)
            t.note(at + 6, note + 12, 3, "pluck", 0.1, 0.4)
        if bar >= 8:
            for s, k, up in ((0, 0, 12), (3, 1, 12), (8, 2, 12), (11, 1, 12), (13, 0, 24)):
                t.note(at + s, chord[k] + up, 3, "lead", 0.08, -0.25)
    t.save("menu")


battle()
menu()
