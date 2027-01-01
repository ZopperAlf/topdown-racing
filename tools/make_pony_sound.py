"""Hooves and voices of the two ponies: assets/sfx/hoof_{hard,soft}_{0,1,2}.wav, horn_mucki.wav, horn_macki.wav.
Everything synthesised, no samples. Usage from the project folder: python tools/make_pony_sound.py"""
import math, random, struct

SR = 32000
TAU = math.tau


def save(name, b, peak):
    k = peak / max(map(abs, b))
    pcm = struct.pack("<%dh" % len(b), *(round(v * k * 32767) for v in b))
    body = b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16) + b"data" + struct.pack("<I", len(pcm)) + pcm
    open("assets/sfx/%s.wav" % name, "wb").write(b"RIFF" + struct.pack("<I", len(body)) + body)
    print(name, "%.2f s" % (len(b) / SR))


class Band:
    """Resonance with gain 1 at its peak."""
    def __init__(s): s.a = s.b = s.x1 = s.x2 = 0.0

    def go(s, x, f, q):
        w = TAU * f / SR
        al = math.sin(w) / (2 * q)
        y = (al * (x - s.x2) + 2 * math.cos(w) * s.a - (1 - al) * s.b) / (1 + al)
        s.x2, s.x1, s.b, s.a = s.x1, x, s.a, y
        return y


def hoof(hard, seed):
    r = random.Random(seed)
    k = r.uniform(.92, 1.09)
    modes = [(190, .030, .9), (760, .016, .9), (1240, .012, .7), (2150, .007, .35)] if hard else [(82, .045, 1.0), (150, .030, .7), (310, .014, .25)]
    lp, out = 0.0, []
    for i in range(round(SR * (.13 if hard else .18))):
        t = i / SR
        lp += (r.uniform(-1, 1) - lp) * (.45 if hard else .10)
        v = sum(a * math.sin(TAU * f * k * t) * math.exp(-t / d) for f, d, a in modes)
        v += lp * (.9 * math.exp(-t / .004) if hard else 1.5 * math.exp(-t / .028))
        out.append(v * min(t / .0006, 1) * min((.13 if hard else .18) - t, .02) / .02)
    return out


def neigh(secs, curve, shake, rough, formants, seed):
    """Glottal pulses whose pitch jumps up, shakes and falls, through the resonances of a long throat."""
    r = random.Random(seed)
    bands = [Band() for _ in formants]
    ph = wob = lp = 0.0
    out = []
    for i in range(round(secs * SR)):
        t = i / SR
        u = t / secs
        for (a, fa), (b, fb) in zip(curve, curve[1:]):
            if a <= u <= b:
                f = fa * (fb / fa) ** ((u - a) / (b - a))
        rate = shake * (1.15 - .45 * u)
        wob += rate / SR
        deep = min(max((u - .16) / .2, 0), 1)
        s = math.sin(TAU * wob)
        f *= 1 + .085 * deep * s
        lp += (r.uniform(-1, 1) - lp) * .004
        f *= 1 + lp * 1.1
        ph += f / SR
        p = ph % 1.0
        src = (1 - 2 * p) + .5 * math.sin(TAU * p * 2) + rough * .6 * math.sin(TAU * ph * .5)
        breath = r.uniform(-1, 1) * (.10 + .55 * max(0, (u - .72) / .28) + rough * .25)
        x = src * (1 - .55 * deep * (.5 - .5 * s)) + breath
        v = sum(g * b.go(x, fo * (1 + .12 * math.sin(math.pi * min(u * 1.6, 1))), q) for b, (fo, q, g) in zip(bands, formants)) + .12 * x
        v = math.tanh(v * (1.3 + rough * 2))
        out.append(v * min(t / .03, 1) * min((1 - u) / .22, 1) ** 1.4)
    return out


for n in range(3):
    save("hoof_hard_%d" % n, hoof(True, n), .7)
    save("hoof_soft_%d" % n, hoof(False, 10 + n), .7)
save("horn_mucki", neigh(1.35, [(0, 620), (.10, 1180), (.35, 1060), (.75, 700), (1, 380)], 11.5, .05, [(900, 3, 1.0), (1750, 5, .8), (3100, 6, .5)], 5), .62)
save("horn_macki", neigh(1.75, [(0, 240), (.10, 560), (.40, 480), (.75, 270), (1, 120)], 9.0, .8, [(480, 3, 1.1), (1050, 4, .9), (2300, 5, .5)], 6), .72)
