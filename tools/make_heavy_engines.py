"""Engines of the big diesel truck and of the heavy boxer twin: five loops each like those of scripts/engine_sound.gd, fully synthetic.
Usage from the project folder: python tools/make_heavy_engines.py
Every ignition is a pressure pulse with a burst of noise; exhaust, body and block ring behind it at their own fixed pitches.
Each loop is computed at the revs where the game uses it and stored faster, so these pitches are right while driving."""
import math, random, struct

LOOPS = {
    "koloss_4x4": {
        # crank revs at pitch 1.0, engine cycles per loop, share of a cycle where each cylinder fires, how hard it fires
        "base": 1450, "cycles": 14, "fire": [0, .168, .331, .5, .669, .834], "hard": [1, .90, .97, 1.06, .88, .95],
        "ring": [(58, .986, .30), (118, .982, .50), (235, .972, .85), (430, .955, .95), (760, .93, .75)],
        "knock": [(1350, .90, .9), (2150, .88, .8), (3100, .86, .5)],
        #            pitch  rough push knock hiss whistle [Hz, loudness] dirt loudness
        "idle":     (.32,  .11, .55, 1.00, .05, (0, 0), 1.2, .190),
        "load_lo":  (.75,  .07, 1.0, .62, .16, (1900, .030), 2.4, .190),
        "load_hi":  (1.35, .05, 1.0, .46, .26, (3300, .050), 2.8, .190),
        "coast_lo": (.75,  .16, .60, .22, .10, (1500, .012), 1.5, .190),
        "coast_hi": (1.35, .14, .62, .20, .16, (2500, .020), 1.7, .190),
    },
    "bison_1000": {
        "base": 3900, "cycles": 36, "fire": [0, .5], "hard": [1, .84],
        "ring": [(92, .984, .40), (186, .978, .75), (345, .965, .95), (640, .945, .85), (1150, .92, .55), (1900, .89, .28)],
        "knock": [(2600, .88, .5), (3900, .85, .4)],
        "idle":     (.30,  .12, .8, .30, .04, (0, 0), 1.3, .190),
        "load_lo":  (.85,  .05, 1.0, .20, .10, (0, 0), 2.6, .190),
        "load_hi":  (1.75, .04, 1.0, .16, .16, (0, 0), 3.0, .190),
        "coast_lo": (.85,  .22, .55, .16, .08, (0, 0), 1.6, .190),
        "coast_hi": (1.75, .18, .55, .14, .12, (0, 0), 1.8, .190),
    },
}

def ring(x, hz, r, rate):
    """Resonator over the loop: the first round only fills it, so the end fits the beginning."""
    r = r ** (24000 / rate)
    a, b, g = 2 * r * math.cos(math.tau * hz / rate), -r * r, (1 - r)
    y1 = y2 = 0.0
    out = []
    for turn in range(2):
        out = []
        for v in x:
            y = g * v + a * y1 + b * y2
            y2, y1 = y1, y
            out.append(y)
    return out

def level(x):
    return math.sqrt(sum(v * v for v in x) / len(x)) or 1.0

def loop(car, name):
    d = LOOPS[car]
    pitch, rough, push, knock, hiss, (whine, whine_loud), dirt, loud = d[name]
    store = 44100                                     # rate written into the file
    rate = store * pitch                              # rate at which the sound is computed
    if rate > 30000: store, rate = 30000 / pitch, 30000
    store = round(store)
    rate = store * pitch
    per = store * 120 / d["base"]                     # samples per engine cycle
    n = round(per * d["cycles"])
    rng = random.Random(car + name)
    bang, tick = [0.0] * n, [0.0] * n
    for c in range(d["cycles"]):
        for at, hard in zip(d["fire"], d["hard"]):
            t0 = (c + at + rng.gauss(0, .004)) * n / d["cycles"]
            amp = hard * max(.2, 1 + rng.gauss(0, rough)) * push
            i0 = math.ceil(t0)
            for k in range(int(rate * .016)):
                t = (i0 + k - t0) / rate
                bang[(i0 + k) % n] += amp * (math.exp(-t / .0022) * (1 - math.exp(-t / .0004)) * 2.2 - .28 * math.exp(-t / .006)) + amp * .30 * rng.gauss(0, 1) * math.exp(-t / .0035)
            for k in range(int(rate * .005)):
                tick[(i0 + k) % n] += amp * rng.gauss(0, 1) * math.exp(-k / rate / .0009)
    parts = [0.0] * n
    edge = [bang[i] - bang[i - 1] for i in range(n)]  # the steepness of the pulses rings, not their slow part: else only bass is left
    for hz, r, g in d["ring"]:
        y = ring(edge, hz, r, rate)
        k = g / level(y)
        parts = [p + v * k for p, v in zip(parts, y)]
    k = .22 / level(bang)
    parts = [p + v * k for p, v in zip(parts, bang)]
    for hz, r, g in d["knock"]:
        if hz < rate * .45:
            y = ring(tick, hz, r, rate)
            k = g * knock * .8 / level(y)
            parts = [p + v * k for p, v in zip(parts, y)]
    air = [rng.gauss(0, 1) for _ in range(n)]
    for hz in (900, 2400):
        if hz < rate * .45:
            y = ring(air, hz, .80, rate)
            k = hiss / level(y)
            parts = [p + v * k for p, v in zip(parts, y)]
    k = dirt / level(parts) * .4
    parts = [math.tanh(p * k) for p in parts]
    if whine_loud:                                    # turbo: whole waves per loop, breathing slowly
        w, k = round(whine * n / rate), whine_loud / .13 * level(parts)
        parts = [p + k * math.sin(math.tau * w * i / n + .9 * math.sin(math.tau * 2 * i / n)) for i, p in enumerate(parts)]
    mean = sum(parts) / n
    parts = [p - mean for p in parts]
    k = loud / level(parts)
    return store, [max(-1, min(1, p * k)) for p in parts]

for car in LOOPS:
    for name in ("idle", "load_lo", "load_hi", "coast_lo", "coast_hi"):
        rate, x = loop(car, name)
        pcm = struct.pack("<%dh" % len(x), *(round(v * 32767) for v in x))
        smpl = struct.pack("<9I6I", 0, 0, 1000000000 // rate, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(x) - 1, 0, 0)
        body = b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 1, rate, rate * 2, 2, 16) + b"data" + struct.pack("<I", len(pcm)) + pcm + b"smpl" + struct.pack("<I", len(smpl)) + smpl
        open("assets/sfx/eng_%s_%s.wav" % (car, name), "wb").write(b"RIFF" + struct.pack("<I", len(body)) + body)
        print(car, name, rate, len(x), "peak %.2f" % max(map(abs, x)))
