"""Synthesize the radio sounds for Vaka 2: sfx/radio_static.wav (seamless loop) and sfx/gunshot.wav.

Filtered noise only, no samples, so no licensing questions.
  python3 tools/make_radio_sfx.py
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "sfx")
random.seed(11)


def save(name, s):
    peak = max(1e-6, max(abs(v) for v in s))
    k = 0.9 / peak if peak > 0.9 else 1.0
    with wave.open(os.path.join(OUT, name + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in s))


def static(dur=4.0):
    n = int(RATE * dur)
    lo = hi = 0.0
    out = []
    crack = 0.0
    for i in range(n):
        t = i / n
        x = random.uniform(-1, 1)
        lo += 0.35 * (x - lo)          # drop the harsh top
        hi += 0.02 * (lo - hi)         # drop the rumble
        band = lo - hi
        if random.random() < 0.0009:
            crack = random.uniform(0.5, 1.0)
        crack *= 0.993
        pop = crack * random.uniform(-1, 1)
        # slow wobble that returns to its start, so the loop is seamless
        wob = 0.75 + 0.25 * math.sin(2 * math.pi * 3 * t) * math.sin(2 * math.pi * 1 * t)
        out.append((band * 0.5 * wob + pop * 0.35))
    # crossfade the ends for a clean loop
    f = int(RATE * 0.05)
    for i in range(f):
        a = i / f
        out[i] = out[i] * a + out[n - f + i] * (1 - a)
    return out[: n - f]


def gunshot():
    n = int(RATE * 1.2)
    out = []
    lo = 0.0
    for i in range(n):
        t = i / RATE
        x = random.uniform(-1, 1)
        lo += 0.5 * (x - lo)
        crack = x * math.exp(-t / 0.012)
        body = lo * math.exp(-t / 0.08) * 0.8
        thump = math.sin(2 * math.pi * (70 - 30 * t) * t) * math.exp(-t / 0.12) * 0.9
        tail = lo * math.exp(-t / 0.45) * 0.12
        out.append(crack + body + thump + tail)
    return out


save("radio_static", static())
save("gunshot", gunshot())
print("ok")
