"""Builds every sound effect and both music loops from scratch, so nothing is borrowed.

Run from the project root:  python3 tools/make_sounds.py
Needs numpy, and ffmpeg for the music (saved as .ogg so it stays small online).
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

SR = 32000
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/audio")
rng = np.random.default_rng(5)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def noise(sec):
    return rng.uniform(-1, 1, int(SR * sec))


def osc(freq, sec, kind="sine", duty=0.5):
    """freq is a number or an array as long as the sound, so pitch can slide."""
    f = np.broadcast_to(freq, len(t(sec))).astype(float)
    ph = np.cumsum(f) / SR
    x = ph % 1.0
    if kind == "square":
        return np.where(x < duty, 1.0, -1.0) - (2 * duty - 1)
    if kind == "saw":
        return 2 * x - 1
    if kind == "tri":
        return 4 * np.abs(x - 0.5) - 1
    return np.sin(2 * np.pi * ph)


def slide(a, b, sec, curve=1.0):
    n = len(t(sec))
    return a * (b / a) ** (np.linspace(0, 1, n) ** curve)


def decay(sec, k=6.0, attack=0.002):
    x = t(sec)
    return np.exp(-k * x / sec) * np.minimum(1, x / attack)


def low(x, cut):
    """Two passes of a one pole low pass, done as a short FFT filter."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / cut) ** 2), len(x))


def high(x, cut):
    return x - low(x, cut)


def mix(*parts):
    """Each part is (start in seconds, signal)."""
    n = max(int(s * SR) + len(x) for s, x in parts)
    y = np.zeros(n)
    for s, x in parts:
        i = int(s * SR)
        y[i:i + len(x)] += x
    return y


def save(name, x, peak=0.8):
    x = np.asarray(x, float)
    fade = min(len(x), int(SR * 0.008))
    x[-fade:] *= np.linspace(1, 0, fade)
    x = x / max(1e-6, np.abs(x).max()) * peak
    (OUT / "sfx").mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / "sfx" / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def note(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def chime(notes, step, sec, kind="tri", k=5.0):
    return mix(*[(i * step, osc(note(n), sec, kind) * decay(sec, k)) for i, n in enumerate(notes)])


def thump(sec=0.2, a=180, b=45, k=6):
    return osc(slide(a, b, sec, 0.5), sec) * decay(sec, k)


def growl(sec, a, b, rough=34):
    wob = 1 + 0.12 * np.sin(2 * np.pi * rough * t(sec))
    x = osc(slide(a, b, sec) * wob, sec, "saw") * 0.7 + osc(slide(a * 1.5, b * 1.4, sec) * wob, sec, "square", 0.3) * 0.3
    return low(x + noise(sec) * 0.15, 1400) * np.sin(np.pi * np.linspace(0, 1, len(x)) ** 0.6)


def effects():
    # typing: a dry key clack, the game raises its pitch as a word goes on
    save("key", mix((0, high(noise(0.03), 1800) * decay(0.03, 7)), (0, osc(slide(900, 420, 0.05), 0.05, "tri") * decay(0.05, 7) * 0.9), (0.028, high(noise(0.016), 3000) * decay(0.016, 6) * 0.35)), 0.55)
    save("key_wrong", low(osc(slide(190, 130, 0.17), 0.17, "square", 0.4), 1100) * decay(0.17, 3.5), 0.55)
    save("word_done", mix((0, chime([81, 88], 0.045, 0.16, "tri", 6)), (0, high(noise(0.05), 2500) * decay(0.05, 7) * 0.5)), 0.5)
    # gun
    save("shoot", mix((0, high(noise(0.12), 500) * decay(0.12, 8)), (0, thump(0.13, 260, 60, 6) * 1.1), (0, osc(slide(1500, 200, 0.05), 0.05, "square") * decay(0.05, 6) * 0.35)), 0.7)
    save("no_ammo", mix((0, high(noise(0.03), 2500) * decay(0.03, 8)), (0.05, high(noise(0.03), 3500) * decay(0.03, 8) * 0.6)), 0.5)
    save("reload", mix((0, high(noise(0.03), 2000) * decay(0.03, 7)), (0.05, osc(1200, 0.03, "square") * decay(0.03, 7) * 0.4), (0.06, high(noise(0.04), 1500) * decay(0.04, 7))), 0.45)
    save("jammed", mix(*[(i * 0.07, high(noise(0.04), 1200) * decay(0.04, 6) + low(osc(150 - i * 20, 0.04, "square"), 900) * decay(0.04, 5)) for i in range(4)]), 0.6)
    save("unjam", mix((0, high(noise(0.03), 1500) * decay(0.03, 6)), (0.06, chime([76, 83], 0.05, 0.14))), 0.5)
    # zombies
    save("hit", mix((0, low(noise(0.08), 1600) * decay(0.08, 7)), (0, thump(0.09, 220, 90, 5))), 0.6)
    save("kill", mix((0, low(noise(0.16), 2200) * decay(0.16, 6)), (0, osc(slide(620, 110, 0.2), 0.2, "square", 0.35) * decay(0.2, 4) * 0.5), (0.02, thump(0.2, 150, 40, 5))), 0.7)
    save("groan", growl(0.6, 120, 78), 0.55)
    save("roar", mix((0, growl(1.2, 105, 48, 27)), (0, low(noise(1.1), 500) * decay(1.1, 3) * 0.7)), 0.85)
    save("boss_down", mix((0, growl(1.3, 150, 30, 19)), (0.1, low(noise(1.4), 700) * decay(1.4, 3)), (0.1, thump(0.9, 130, 25, 3) * 1.4)), 0.9)
    # abilities
    save("ability_ready", chime([72, 76, 79, 84], 0.06, 0.32, "tri", 4), 0.6)
    save("spread", mix((0, high(noise(0.25), 350) * decay(0.25, 7)), (0, thump(0.25, 230, 42, 5) * 1.3)), 0.8)
    save("ricochet", mix((0, osc(slide(2600, 900, 0.22), 0.22, "sine") * decay(0.22, 4)), (0, high(noise(0.04), 3000) * decay(0.04, 8) * 0.5)), 0.5)
    save("freeze", mix((0, high(noise(0.5), 4500) * decay(0.5, 4) * 0.5), (0, chime([96, 91, 98, 103, 100], 0.05, 0.35, "sine", 5))), 0.6)
    save("pierce", mix((0, osc(slide(3000, 180, 0.3), 0.3, "saw") * decay(0.3, 6) * 0.6), (0, thump(0.25, 300, 50, 5)), (0, high(noise(0.2), 900) * decay(0.2, 8))), 0.75)
    save("explosion", mix((0, low(noise(0.9), 900) * decay(0.9, 5) * 1.6), (0, thump(0.6, 140, 26, 4) * 1.3), (0, high(noise(0.12), 1500) * decay(0.12, 7) * 0.5)), 0.9)
    save("heavy", mix((0, thump(0.45, 200, 30, 5) * 1.4), (0, low(noise(0.4), 1500) * decay(0.4, 7))), 0.85)
    save("homing", osc(slide(400, 1700, 0.3) * (1 + 0.05 * np.sin(2 * np.pi * 30 * t(0.3))), 0.3, "square", 0.3) * decay(0.3, 3), 0.45)
    save("shockwave", mix((0, low(noise(0.7), 600) * decay(0.7, 4)), (0, osc(slide(90, 420, 0.4), 0.4) * decay(0.4, 3)), (0, thump(0.5, 110, 30, 4))), 0.8)
    # base
    save("wall_hit", mix((0, low(noise(0.25), 700) * decay(0.25, 6)), (0, thump(0.25, 120, 40, 5) * 1.3), (0.03, osc(slide(320, 190, 0.1), 0.1, "square") * decay(0.1, 5) * 0.2)), 0.8)
    save("life_lost", mix((0, low(noise(0.9), 600) * decay(0.9, 4)), (0.0, low(osc(slide(330, 82, 0.8), 0.8, "saw"), 1500) * decay(0.8, 3))), 0.85)
    # supplies and menus
    save("supply_call", mix(*[(i * 0.13, osc(880 if i % 2 else 660, 0.09, "square", 0.25) * decay(0.09, 2)) for i in range(4)]), 0.35)
    save("supply_claim", chime([67, 72, 76, 79, 84], 0.05, 0.3, "tri", 4), 0.6)
    save("supply_expired", chime([67, 62, 57], 0.1, 0.22, "tri", 4), 0.5)
    save("click", mix((0, osc(slide(700, 380, 0.05), 0.05, "tri") * decay(0.05, 6)), (0, high(noise(0.02), 2500) * decay(0.02, 7) * 0.5)), 0.5)
    save("purchase", mix((0, chime([88, 93], 0.07, 0.35, "square", 7)), (0, high(noise(0.05), 4000) * decay(0.05, 7) * 0.4)), 0.4)
    save("pause", chime([76, 69], 0.08, 0.16), 0.5)
    save("resume", chime([69, 76], 0.08, 0.16), 0.5)
    save("count", osc(1320, 0.03, "square", 0.3) * decay(0.03, 5), 0.3)
    fan = [(0, 67), (0.13, 67), (0.26, 67), (0.39, 72), (0.65, 71), (0.78, 72), (0.91, 76)]
    lead = mix(*[(s, (osc(note(n), 0.5, "square", 0.3) + osc(note(n - 12), 0.5, "tri")) * decay(0.5, 4)) for s, n in fan])
    save("success", mix((0, lead), (0.91, sum(osc(note(n), 1.3, "tri") for n in (60, 64, 67, 72)) * decay(1.3, 3) * 0.7)), 0.7)
    save("game_over", mix(*[(i * 0.24, low((osc(note(n), 0.7, "saw") + osc(note(n - 12), 0.7, "square")) * decay(0.7, 3.5), 1600)) for i, n in enumerate((64, 62, 59, 52))]), 0.7)


# ---------------------------------------------------------------- music
class Song:
    def __init__(self, bpm, bars):
        self.beat = 60 / bpm
        self.n = int(round(SR * self.beat * 4 * bars))
        self.y = np.zeros((2, self.n))

    def add(self, beat, x, gain=1.0, pan=0.0):
        """Tails wrap round to the start, which keeps the loop seamless."""
        i = int(round(beat * self.beat * SR)) % self.n
        idx = (i + np.arange(len(x))) % self.n
        self.y[0, idx] += x * gain * (1 - max(0, pan))
        self.y[1, idx] += x * gain * (1 + min(0, pan))

    def echo(self, beats, amount):
        d = int(beats * self.beat * SR)
        a = np.roll(self.y, d, axis=1)[::-1] * amount
        self.y = self.y + a + np.roll(self.y, 2 * d, axis=1) * amount * amount

    def write(self, name, peak=0.75):
        y = np.tanh(self.y / np.abs(self.y).max() * 1.7)
        y = y / np.abs(y).max() * peak
        (OUT / "music").mkdir(parents=True, exist_ok=True)
        raw = (y.T * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", str(OUT / "music" / f"{name}.ogg")], input=raw, check=True)


KICK = thump(0.24, 170, 42, 6)
SNARE = mix((0, high(noise(0.18), 900) * decay(0.18, 7) * 0.7), (0, thump(0.12, 240, 130, 5) * 0.6))
HAT = high(noise(0.05), 6000) * decay(0.05, 7)
OPEN = high(noise(0.2), 6000) * decay(0.2, 5)


def bass(n, sec):
    return low(osc(note(n), sec, "saw") + osc(note(n) * 1.005, sec, "square", 0.35) * 0.6, 620) * decay(sec, 2.4, 0.004)


def pluck(n, sec, duty=0.25):
    return low(osc(note(n), sec, "square", duty), 3800) * decay(sec, 5, 0.003)


def pad(ns, sec):
    x = sum(osc(note(n) * d, sec, "saw") for n in ns for d in (0.997, 1.004))
    env = np.minimum(1, np.minimum(t(sec) / 0.35, (sec - t(sec)) / 0.35))
    return low(x, 900) * env


def fight():
    """132 bpm, D minor. Verse, lift, then a melody on top, 24 bars before it loops."""
    s = Song(132, 24)
    b = s.beat
    roots = [38, 38, 34, 36, 38, 38, 41, 33]
    chords = [(62, 65, 69), (62, 65, 69), (58, 62, 65), (60, 64, 67), (62, 65, 69), (62, 65, 69), (65, 69, 72), (57, 61, 64)]
    melody = {0: [(0, 74, 1), (1.5, 77, .5), (2, 81, 1.5)], 1: [(0, 79, 1), (1, 77, 1), (2, 74, 2)], 2: [(0, 77, 1), (1.5, 74, .5), (2, 70, 1.5)], 3: [(0, 72, 1), (1, 76, 1), (2, 79, 2)],
              4: [(0, 81, 1), (1.5, 79, .5), (2, 77, 1.5)], 5: [(0, 74, 1), (1, 77, 1), (2, 81, 2)], 6: [(0, 84, 1.5), (2, 81, 1), (3, 77, 1)], 7: [(0, 76, 1), (1, 73, 1), (2, 69, 2)]}
    for bar in range(24):
        at, part, i = bar * 4, bar // 8, bar % 8
        for k in (0, 1, 2, 3) if part else (0, 2):
            s.add(at + k, KICK, 1.0)
        if part == 0:
            s.add(at + 2.5, KICK, 0.7)
        for k in (1, 3):
            s.add(at + k, SNARE, 0.7)
        if i == 7:
            for k in range(4):
                s.add(at + 3 + k * 0.25, SNARE, 0.3 + k * 0.12)
        for k in range(8):
            s.add(at + k * 0.5, HAT if k % 2 == 0 or not part else OPEN, 0.22, 0.3)
        r = roots[i]
        for k, off in enumerate((0, 0, 12, 0, 0, 12, 0, 7)):
            s.add(at + k * 0.5, bass(r + off, b * 0.5), 0.55)
        c = chords[i]
        s.add(at, pad(c, b * 4), 0.05)
        if part:
            for k in range(16):
                n = (c + (c[0] + 12,))[(k * 3) % 4] + (12 if k % 8 > 5 else 0)
                s.add(at + k * 0.25, pluck(n, b * 0.4), 0.13, -0.5 if k % 2 else 0.5)
        else:
            for k in (0.5, 1.5, 2.5, 3.25):
                for n in c:
                    s.add(at + k, pluck(n, b * 0.3), 0.08, -0.2)
        if part == 2:
            for k, n, d in melody[i]:
                x = osc(note(n) * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t(d * b + 0.1))), d * b + 0.1, "square", 0.4)
                s.add(at + k, low(x, 2600) * decay(d * b + 0.1, 2, 0.01), 0.24)
    s.echo(0.75, 0.16)
    s.write("fight")


def menu():
    """92 bpm, same key and a calmer mood: walking bass, soft organ and a little whistle tune."""
    s = Song(92, 16)
    b = s.beat
    roots = [38, 34, 41, 36, 38, 34, 43, 45]
    chords = [(62, 65, 69), (58, 62, 65), (60, 65, 69), (60, 64, 67), (62, 65, 69), (58, 62, 65), (62, 67, 70), (61, 64, 69)]
    tune = [(0, 69, 1), (1, 74, 1), (2, 77, 1.5), (3.5, 76, .5), (4, 74, 2), (6, 70, 2), (8, 72, 1), (9, 77, 1), (10, 81, 1.5), (11.5, 79, .5), (12, 76, 3),
            (16, 69, 1), (17, 74, 1), (18, 77, 1.5), (19.5, 79, .5), (20, 81, 2), (22, 77, 2), (24, 82, 1.5), (25.5, 81, .5), (26, 79, 2), (28, 76, 1.5), (29.5, 73, .5), (30, 69, 2)]
    for bar in range(16):
        at, i = bar * 4, bar % 8
        s.add(at, KICK, 0.7)
        s.add(at + 2.5, KICK, 0.45)
        s.add(at + 2, SNARE, 0.35)
        for k in range(8):
            s.add(at + k * 0.5 + (0.08 if k % 2 else 0), HAT, 0.13 if k % 2 else 0.2, 0.3)
        r = roots[i]
        for k, off in ((0, 0), (1, 7), (2, 12), (3, 7)):
            s.add(at + k, bass(r + off, b * 0.8), 0.45)
        s.add(at, pad(chords[i], b * 4), 0.07)
        for k in (1, 3):
            for n in chords[i]:
                s.add(at + k + 0.08, pluck(n, b * 0.35, 0.4), 0.07, -0.3)
    for off in (32,):
        for k, n, d in tune:
            sec = d * b + 0.15
            x = osc(note(n) * (1 + 0.006 * np.sin(2 * np.pi * 5 * t(sec))), sec, "sine") + 0.25 * osc(note(n) * 2, sec, "tri")
            s.add(off + k, x * decay(sec, 1.6, 0.03), 0.26, 0.15)
    s.echo(0.75, 0.22)
    s.write("menu", 0.7)


if __name__ == "__main__":
    effects()
    fight()
    menu()
