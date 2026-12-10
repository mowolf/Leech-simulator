"""Generate original, deterministic suction/attachment Foley. No external samples."""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'game/assets'
RATE = 22050

def save(name, duration, generator, rate=RATE, bits=16):
    rng = random.Random(71)
    low = 0.0
    samples = []
    for i in range(int(rate * duration)):
        t = i / rate
        low = low * 0.83 + rng.uniform(-1, 1) * 0.17
        sample = max(-0.92, min(0.92, generator(t, low)))
        samples.append(struct.pack('<h', int(sample * 32767)) if bits == 16 else bytes([max(0, min(255, int(sample * 127 + 128)))]))
    with wave.open(str(ROOT / name), 'wb') as wav:
        wav.setnchannels(1)
        wav.setsampwidth(bits // 8)
        wav.setframerate(rate)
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

# A seamless filtered-rain bed, and a short synthesized jungle-bird warning.
def rain_bed(t, noise):
    return noise * 0.7 + math.sin(2 * math.pi * 65 * t) * 0.015

def bird_call(t, noise):
    env = math.sin(math.pi * t / 0.65) ** 2
    chirp = math.sin(2 * math.pi * (1250 * t + 180 * math.sin(12 * t) / 12))
    return env * (chirp * 0.35 + noise * 0.10)

save('rain.wav', 3.0, rain_bed, rate=11025, bits=8)
save('bird.wav', 0.65, bird_call)
