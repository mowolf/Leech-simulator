"""Generate original, deterministic suction/attachment Foley. No external samples."""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'game/assets'
RATE = 22050

def save(name, duration, generator):
    rng = random.Random(71)
    low = 0.0
    samples = []
    for i in range(int(RATE * duration)):
        t = i / RATE
        low = low * 0.83 + rng.uniform(-1, 1) * 0.17
        sample = max(-0.92, min(0.92, generator(t, low)))
        samples.append(struct.pack('<h', int(sample * 32767)))
    with wave.open(str(ROOT / name), 'wb') as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(b''.join(samples))

def suction(t, noise):
    envelope = math.sin(math.pi * t / 1.1) ** 2
    pulse = (0.5 + 0.5 * math.sin(2 * math.pi * 5.5 * t)) ** 2
    bubbles = math.sin(2 * math.pi * (130 * t + 23 * math.sin(13 * t) / 13))
    wet = math.sin(2 * math.pi * (310 * t - 65 * t * t))
    return envelope * (noise * 1.7 * pulse + bubbles * 0.17 * pulse + wet * 0.06)

def latch(t, noise):
    return math.sin(math.pi * min(t / 0.025, 1)) * 0.1 * noise if t < 0.025 else math.exp(-(t - 0.025) * 42) * (math.sin(2 * math.pi * (230 * t - 330 * t * t)) * 0.5 + noise * 0.5)

ROOT.mkdir(parents=True, exist_ok=True)
save('suction.wav', 1.1, suction)
save('latch.wav', 0.19, latch)
