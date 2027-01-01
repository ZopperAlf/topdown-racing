"""Horns of the cars for scripts/horn.gd. Everything synthesised, no samples, the melody is our own.
Usage from the project folder: python tools/make_horns.py
Held tones are loops: every frequency fits a whole number of times, so they close without a click."""
import math, random, struct

SR = 32000
TAU = math.tau


def reed(f, t, bright, centre, voices=1):
    """Metal diaphragm: many overtones with a resonance around centre (Hz)."""
    v = 0.0
    h = 1
    while h * f < 7500 and h <= 26:
        v += math.sin(TAU * f * h * t + h * h * .37) * h ** -bright * (.35 + math.exp(-((h * f - centre) / 900) ** 2) * 1.6)
        h += 1
    return v


def save(name, b, rms, loop):
    n = len(b)
    k = rms / math.sqrt(sum(v * v for v in b) / n)
    k = min(k, .95 / max(map(abs, b)))
    pcm = struct.pack("<%dh" % n, *(round(v * k * 32767) for v in b))
    body = b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16) + b"data" + struct.pack("<I", len(pcm)) + pcm
    if loop:
        smpl = struct.pack("<9I6I", 0, 0, 1000000000 // SR, 60, 0, 0, 0, 1, 0, 0, 0, 0, n - 1, 0, 0)
        body += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    open("assets/sfx/horn_%s.wav" % name, "wb").write(b"RIFF" + struct.pack("<I", len(body)) + body)
    print(name, "%.2f s" % (n / SR), "loop" if loop else "once", "jump %.3f" % (abs(b[0] - b[-1]) * k))


def held(tones, secs):  # (frequency, loudness, brightness, resonance)
    return [sum(a * reed(f, i / SR, br, c) for f, a, br, c in tones) * (1 + .06 * math.sin(TAU * 24 * i / SR)) for i in range(round(secs * SR))]


def note(b, at, secs, tones):
    s, n = round(at * SR), round(secs * SR)
    for i in range(n):
        if s + i < len(b):
            b[s + i] += min(1, i / (.008 * SR), (n - i) / (.03 * SR)) * sum(a * reed(f, i / SR, br, c) for f, a, br, c in tones)


save("stock", held([(400, 1, .75, 2300), (500, .9, .75, 2700)], .5), .17, True)
save("fanfare", held([(554, 1, .55, 2600), (698, .9, .55, 2900), (830, .8, .55, 3200)], .5), .17, True)
save("truck", held([(146, 1, .45, 900), (184, 1, .45, 1100), (220, .9, .45, 1300)], .5), .19, True)

b = [0.0] * round(1.5 * SR)  # two tones in turn
for at, f in ((0, 440), (.75, 588)):
    note(b, at, .75, [(f, 1, .7, 1900), (f * 2, .25, .8, 2400)])
save("tatue", b, .17, True)

b = [0.0] * round(2.05 * SR)  # own little call, two trumpets in thirds and sixths
for at, secs, m in ((0, .13, 67), (.15, .13, 72), (.30, .13, 76), (.45, .28, 79), (.77, .13, 76), (.92, .13, 81), (1.07, .13, 79), (1.22, .70, 84)):
    f = 440 * 2 ** ((m - 69) / 12)
    low = 440 * 2 ** ((m - (4 if m in (76, 81, 84) else 5) - 69) / 12)
    note(b, at, secs, [(f, 1, .6, 2600), (low, .7, .6, 2300)])
save("melodie", b, .16, False)

b = [0.0] * round(.62 * SR)  # rubber duck: a nasal squeak going down, twice
for at, secs, hi, lo in ((0, .22, 820, 610), (.29, .30, 900, 560)):
    s, ph = round(at * SR), 0.0
    n = round(secs * SR)
    for i in range(n):
        u = i / n
        f = lo + (hi - lo) * math.sin(math.pi * min(1, u * 1.25) ** .7) if u < .8 else lo
        ph += f / SR
        env = min(1, i / (.010 * SR)) * (1 - u) ** .5
        b[s + i] += env * sum(math.sin(TAU * ph * h) * h ** -.6 * (.3 + 1.5 * math.exp(-((h * f - 2000) / 700) ** 2)) for h in range(1, 8))
save("ente", b, .17, False)

b = [0.0] * round(1.3 * SR)  # bicycle bell, two strokes of the lever with several hits each
for base in (0, .30):
    for k in range(5):
        s, a = round((base + k * .036) * SR), (.5 + .5 * (k / 4))
        for i in range(len(b) - s):
            t = i / SR
            if t > .95:
                break
            b[s + i] += a * min(1, t / .001) * sum(g * math.sin(TAU * f * t) * math.exp(-d * t) for f, g, d in ((2093, 1, 6), (2104, .6, 6), (4870, .45, 11), (7900, .18, 22)))
n = round(.1 * SR)
for i in range(n):
    b[-1 - i] *= i / n
save("klingel", b, .12, False)
