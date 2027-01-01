"""Electric motor of the e-scooter: five loops like those of the engines (scripts/engine_sound.gd), fully synthetic.
Usage from the project folder: python tools/make_scooter_sound.py
All tones are whole numbers of Hz in one second, so the loops close without a click."""
import math, random, struct

RATE, N = 24000, 24000
#          motor whine                                    hiss  loudness (rms)
LAYERS = {
    "idle": ([(120, 1.0), (240, .35)], .00, .010),
    "load_lo": ([(240, .55), (480, 1.0), (960, .34), (1440, .20), (2880, .10)], .10, .085),
    "load_hi": ([(240, .35), (480, .80), (960, .55), (1440, .42), (2880, .22), (3360, .12)], .14, .095),
    "coast_lo": ([(240, .8), (480, .6), (960, .12)], .12, .050),
    "coast_hi": ([(240, .6), (480, .7), (960, .28), (1440, .10)], .16, .055),
}
for name, (tones, hiss, loud) in LAYERS.items():
    rng = random.Random(name)
    tones = [(f, a, rng.random() * math.tau) for f, a in tones]
    tones += [(rng.randrange(700, 3000), hiss * .12, rng.random() * math.tau) for _ in range(60 if hiss else 0)]
    wob = rng.random() * math.tau
    x = [sum(a * math.sin(math.tau * f * i / RATE + p + .25 * math.sin(math.tau * 7 * i / RATE + wob)) for f, a, p in tones)
         * (1 + .10 * math.sin(math.tau * 30 * i / RATE)) for i in range(N)]
    k = loud / math.sqrt(sum(v * v for v in x) / N)
    pcm = struct.pack("<%dh" % N, *(round(max(-1, min(1, v * k)) * 32767) for v in x))
    smpl = struct.pack("<9I6I", 0, 0, 1000000000 // RATE, 60, 0, 0, 0, 1, 0, 0, 0, 0, N - 1, 0, 0)
    body = b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 1, RATE, RATE * 2, 2, 16) + b"data" + struct.pack("<I", len(pcm)) + pcm + b"smpl" + struct.pack("<I", len(smpl)) + smpl
    open("assets/sfx/eng_e_scooter_%s.wav" % name, "wb").write(b"RIFF" + struct.pack("<I", len(body)) + body)
