"""Generate the original jungle score and arcade effects. No external samples, stdlib only.

The three music layers share one length and tempo so the game can fade them in and out live.
"""
import array
import math
import random
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'game/assets'
RATE = 22050
STEP = 2363  # one sixteenth at 140 BPM, in whole samples
STEPS = 16 * 16
TOTAL = STEP * STEPS
rng = random.Random(140)


def save(name, samples, peak):
    top = max(1e-6, max(abs(s) for s in samples))
    data = array.array('h', (int(math.tanh(s / top * 1.3) / math.tanh(1.3) * peak * 32767) for s in samples))
    with wave.open(str(ROOT / name), 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(data.tobytes())


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


cache = {}


def render(kind, note, seconds):
    key = (kind, note, seconds)
    if key in cache:
        return cache[key]
    f, out, low = hz(note), [], 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        w = 2 * math.pi * f * t
        white = rng.uniform(-1, 1)
        low = low * 0.8 + white * 0.2
        end = min(1, (seconds - t) * 80)
        if kind == 'marimba':
            s = (math.sin(w) + 0.45 * math.sin(3.93 * w) * math.exp(-t * 22) + 0.15 * math.sin(9.2 * w) * math.exp(-t * 45)) * math.exp(-t * 7)
        elif kind == 'bass':
            s = math.tanh(2.2 * math.sin(w + 0.6 * math.sin(w) * math.exp(-t * 9))) * math.exp(-t * 3.2)
        elif kind == 'flute':
            vib = 0.12 * math.sin(2 * math.pi * 5.2 * t)
            s = (math.sin(w + vib) + 0.25 * math.sin(2 * w + vib) + low * 0.35) * min(1, t * 14) * min(1, (seconds - t) * 6)
        elif kind == 'pad':
            s = (math.sin(w) + 0.6 * math.sin(w * 1.004) + 0.3 * math.sin(2.003 * w)) * min(1, t * 1.5) * min(1, (seconds - t) * 1.5)
        elif kind == 'drum':
            s = math.sin(2 * math.pi * (f * t + f * 0.09 * (1 - math.exp(-t * 28)) / 1.0)) * math.exp(-t * 9) + low * math.exp(-t * 60)
        elif kind == 'shaker':
            s = (white - low) * math.exp(-((t - 0.012) * 60) ** 2)
        elif kind == 'clap':
            s = (white - low * 0.5) * (math.exp(-t * 28) + 0.6 * math.exp(-abs(t - 0.013) * 200))
        elif kind == 'brass':
            s = sum(math.sin(k * w) / k for k in range(1, 7)) * min(1, t * 40) * math.exp(-t * 4)
        out.append(s * end)
    cache[key] = out
    return out


def blank():
    return [0.0] * TOTAL


def add(track, step, kind, note, seconds, gain):
    at = int(step * STEP)
    for i, s in enumerate(render(kind, note, seconds)):
        track[(at + i) % TOTAL] += s * gain  # tails wrap, making a seamless loop


# A minor pentatonic with a two-bar progression: Am, C, G, Em.
ROOTS = [45, 45, 48, 48, 43, 43, 40, 43]
ambient, groove, danger = blank(), blank(), blank()
for bar in range(16):
    base, root = bar * 16, ROOTS[bar % 8]
    if bar % 2 == 0:
        chord = {45: (57, 60, 64), 48: (55, 60, 64), 43: (55, 59, 62), 40: (52, 59, 64)}[root]
        for n in chord:
            add(ambient, base, 'pad', n, 3.6, 0.16)
    for s in range(0, 16, 2):
        add(ambient, base + s, 'shaker', 60, 0.05, 0.10 if s % 4 else 0.05)

HOOK = [(0, 69), (3, 72), (6, 74), (8, 76), (11, 74), (14, 72), (16, 74), (19, 72), (22, 69), (24, 67), (27, 69), (30, 64)]
ANSWER = [(0, 67), (3, 69), (6, 72), (8, 74), (11, 72), (14, 69), (16, 67), (18, 64), (20, 67), (24, 69), (27, 67), (30, 62)]
for phrase in range(8):
    line = HOOK if phrase % 2 == 0 else ANSWER
    for s, n in line:
        add(groove, phrase * 32 + s, 'marimba', n, 0.6, 0.5)
        if phrase in (3, 7):
            add(groove, phrase * 32 + s, 'marimba', n + 12, 0.4, 0.2)
for s, n, length in [(64, 76, 1.2), (76, 79, 0.5), (80, 81, 1.6), (96, 79, 0.9), (104, 76, 0.9), (112, 74, 1.5), (192, 81, 1.2), (204, 84, 0.5), (208, 81, 1.6), (224, 79, 0.9), (232, 76, 0.9), (240, 74, 1.5)]:
    add(ambient, s, 'flute', n, length, 0.22)
for bar in range(16):
    base, root = bar * 16, ROOTS[bar % 8]
    for s, up in [(0, 0), (3, 0), (6, 12), (8, 0), (11, 7), (14, 12)]:
        add(groove, base + s, 'bass', root - 12 + up, 0.32, 0.5)
    for s in (0, 6, 8) if bar % 2 else (0, 4, 8, 12):
        add(groove, base + s, 'drum', 33, 0.35, 0.95)
    for s, n in [(3, 50), (7, 45), (10, 50), (11, 52), (14, 45)]:
        add(groove, base + s, 'drum', n, 0.25, 0.4)
    for s in (4, 12):
        add(groove, base + s, 'clap', 60, 0.16, 0.28)
    for s in range(16):
        add(groove, base + s, 'shaker', 60, 0.05, 0.16 if s % 4 == 2 else 0.07)
    # Danger: taiko sixteenths and a chromatic brass growl.
    for s in (0, 2, 3, 6, 8, 10, 11, 14):
        add(danger, base + s, 'drum', 38 if s % 4 else 31, 0.3, 0.8)
    for s in range(0, 16, 1):
        add(danger, base + s, 'shaker', 60, 0.05, 0.2 if s % 2 else 0.1)
    for s, up in [(0, 0), (6, 1), (12, 0)]:
        add(danger, base + s, 'brass', root + up, 0.5, 0.34)
        add(danger, base + s, 'brass', root + 7 + up, 0.5, 0.2)
    if bar % 4 == 3:
        for s in range(8, 16):
            add(danger, base + s, 'drum', 40 + s, 0.2, 0.5)

save('music_ambient.wav', ambient, 0.55)
save('music_groove.wav', groove, 0.85)
save('music_danger.wav', danger, 0.75)


def effect(name, seconds, fn, peak=0.8):
    low, out = 0.0, []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        white = rng.uniform(-1, 1)
        low = low * 0.85 + white * 0.15
        out.append(fn(t, white, low) * min(1, (seconds - t) * 60))
    save(name, out, peak)


def tone(f, t):
    return math.sin(2 * math.pi * f * t)


def notes(sequence, each, decay):
    def fn(t, white, low):
        return sum(tone(hz(n), t - i * each) * math.exp(-(t - i * each) * decay) for i, n in enumerate(sequence) if t >= i * each)
    return fn


effect('lunge.wav', 0.22, lambda t, w, l: (l * 2 + 0.4 * tone(180 + 900 * t, t)) * math.sin(math.pi * t / 0.22) ** 1.5)
effect('chomp.wav', 0.13, lambda t, w, l: (l * 2.5 + tone(260 - 900 * t, t)) * math.exp(-t * 32))
effect('pickup.wav', 0.10, lambda t, w, l: tone(880 + 2600 * t, t) * math.exp(-t * 35), 0.5)
effect('levelup.wav', 0.9, notes([69, 72, 76, 81, 84], 0.075, 6))
effect('tier.wav', 1.4, notes([57, 64, 69, 72, 76, 81, 88], 0.09, 4))
effect('hurt.wav', 0.2, lambda t, w, l: (tone(150 - 280 * t, t) + l) * math.exp(-t * 16))
effect('frog.wav', 0.42, lambda t, w, l: math.tanh(3 * tone(125 + 60 * t, t) * (0.5 + 0.5 * tone(38, t))) * math.sin(math.pi * t / 0.42))
effect('hiss.wav', 0.6, lambda t, w, l: (w - l) * math.sin(math.pi * t / 0.6) ** 0.7 * (0.75 + 0.25 * tone(27, t)), 0.5)
effect('roar.wav', 1.1, lambda t, w, l: math.tanh(2.5 * (tone(70 - 18 * t, t) * (0.6 + 0.4 * tone(23, t)) + l * 1.5)) * math.sin(math.pi * min(1, t / 1.1) ** 0.6))
effect('zap.wav', 0.25, lambda t, w, l: (w * 0.7 + math.tanh(4 * tone(900 - 2600 * t, t))) * math.exp(-t * 18), 0.5)
effect('defeat.wav', 1.4, notes([69, 65, 62, 57, 50], 0.17, 4))
