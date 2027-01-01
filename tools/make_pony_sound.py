"""Hooves and voices of the two ponies: assets/sfx/hoof_{hard,soft}_{0,1,2}.wav, horn_mucki.wav, horn_macki.wav.
The hooves are synthesised, both voices come from one recorded whinny (CC0, see assets/sfx/QUELLEN.md).
Usage from the project folder: python tools/make_pony_sound.py <folder with 437100_0.f32, the decoded recording, 44100 Hz mono>"""
import array, math, random, struct, sys

SR = 32000
TAU = math.tau


def save(name, b, peak):
    k = peak / max(map(abs, b))
    pcm = struct.pack("<%dh" % len(b), *(round(v * k * 32767) for v in b))
    body = b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16) + b"data" + struct.pack("<I", len(pcm)) + pcm
    open("assets/sfx/%s.wav" % name, "wb").write(b"RIFF" + struct.pack("<I", len(body)) + body)
    print(name, "%.2f s" % (len(b) / SR))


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


def whinny(rec, t0, t1, speed, low_cut, growl, drive):
    """Cuts one call out of the recording. speed < 1 = deeper and longer; growl adds the octave below."""
    n = round((t1 - t0) * SR / speed)
    out, dc, lp, ph = [], 0.0, 0.0, 0.0
    cut = 1 - math.exp(-TAU * low_cut / SR)
    for i in range(n):
        x = (t0 + i * speed / SR) * 44100
        q = int(x)
        v = rec[q] + (rec[q + 1] - rec[q]) * (x - q)
        dc += (v - dc) * cut  # rumble of the old film sound
        lp += (dc - lp) * cut
        v -= dc + (dc - lp)
        ph += TAU * 46 * (1 - .3 * i / n) / SR
        v *= 1 - growl * (.5 + .5 * math.sin(ph))
        out.append(v * min(i / (SR * .012), 1) * min((n - i) / (SR * .10), 1))
    k = 1 / max(map(abs, out))
    out = [math.tanh(v * k * drive) for v in out] + [0.0] * round(SR * .30)
    for d, g in ((.047, .20), (.083, .15), (.131, .11)):  # a little open air, so that it does not stop dead
        m = round(d * SR)
        for i in range(m, len(out)):
            out[i] += out[i - m] * g
    return [v * min((len(out) - i) / (SR * .08), 1) for i, v in enumerate(out)]


for n in range(3):
    save("hoof_hard_%d" % n, hoof(True, n), .7)
    save("hoof_soft_%d" % n, hoof(False, 10 + n), .7)
call = array.array("f", open(sys.argv[1] + "/437100_0.f32", "rb").read())
save("horn_mucki", whinny(call, 18.22, 19.24, 1.12, 140, 0, 2.0), .70)
save("horn_macki", whinny(call, 18.22, 19.24, .60, 70, .55, 2.6), .78)
