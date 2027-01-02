"""Draws the liveries of the workshop -> assets/liveries/<car>_<design>.png (needs Pillow).

One picture holds three flat views of the car, 4.4 m long: from above (upper half, nose left), left side, right side.
The shader in scripts/car_model.gd projects them on. Sponsors are invented. Letters: Aileron (CC0), part of Pillow.
"""
import math, re, sys
from PIL import Image, ImageDraw, ImageFont

OUT, PX, SS = "assets/liveries/", 1024 / 4.4, 2  # px per metre, drawn twice as large
CREAM, INK, WHITE = "#f4ead2", "#14171c", "#ffffff"
# car: design, body, stripe colours, number, sponsor, second sponsor
SETS = {
    "firth_mk2": [
        ("streifen", "#f4ead2", ["#1f6f8b", "#e8742a", "#14171c"], "17", "KURVENÖL", "GRIPWERK"),
        ("zielflagge", "#1d5c3f", ["#f4ead2", "#f2b632"], "24", "SCHOTTERFIX", "STAUBFUNK"),
        ("abendrot", "#1b2230", ["#f2b632", "#e8742a", "#d9422c"], "86", "NADELÖHR", "KURVENÖL"),
        ("werksteam", "#f2b632", ["#14171c", "#f4ead2"], "7", "GRIPWERK", "STAUBFUNK"),
    ],
    "valenza_hf": [
        ("streifen", "#1c2f5c", ["#f4ead2", "#3fa7c9", "#d9422c"], "4", "STAUBFUNK", "NADELÖHR"),
        ("werksteam", "#f4ead2", ["#1d6b4f", "#f2b632"], "11", "SCHOTTERFIX", "GRIPWERK"),
        ("zacken", "#d9422c", ["#f4ead2", "#14171c", "#f2b632"], "33", "KURVENÖL", "STAUBFUNK"),
        ("abendrot", "#3a1d4a", ["#f7c948", "#f0743e", "#d83a6a"], "88", "GRIPWERK", "SCHOTTERFIX"),
    ],
    "sapporo_b22": [
        ("zacken", "#f4ead2", ["#1f4fa3", "#3fb7a3", "#14171c"], "22", "NADELÖHR", "GRIPWERK"),
        ("zielflagge", "#14171c", ["#f4ead2", "#3fb7a3"], "5", "STAUBFUNK", "KURVENÖL"),
        ("werksteam", "#d9422c", ["#f4ead2", "#14171c"], "19", "GRIPWERK", "NADELÖHR"),
        ("streifen", "#2b7f6b", ["#f4ead2", "#f2b632", "#14171c"], "41", "KURVENÖL", "SCHOTTERFIX"),
    ],
    "alpen_4s": [
        ("werksteam", "#f2b632", ["#1b2230", "#d9422c"], "1", "STAUBFUNK", "SCHOTTERFIX"),
        ("zacken", "#1b2230", ["#e8742a", "#f2b632", "#f4ead2"], "44", "SCHOTTERFIX", "KURVENÖL"),
        ("streifen", "#f4ead2", ["#7a1f2b", "#d9422c", "#f2b632"], "9", "NADELÖHR", "GRIPWERK"),
        ("zielflagge", "#2a5988", ["#f4ead2", "#f2b632"], "27", "GRIPWERK", "STAUBFUNK"),
    ],
    "monza_b4": [
        ("abendrot", "#14171c", ["#f2b632", "#e8742a", "#d9422c"], "99", "KURVENÖL", "NADELÖHR"),
        ("streifen", "#1d5c8f", ["#f4ead2", "#f2b632", "#d9422c"], "2", "GRIPWERK", "STAUBFUNK"),
        ("zacken", "#f4ead2", ["#d9422c", "#1b2230", "#3fa7c9"], "55", "STAUBFUNK", "NADELÖHR"),
        ("zielflagge", "#f2b632", ["#14171c", "#d9422c"], "13", "NADELÖHR", "SCHOTTERFIX"),
    ],
    "meteora_hf": [
        ("streifen", "#f4ead2", ["#1d6b4f", "#d9422c", "#14171c"], "14", "GRIPWERK", "STAUBFUNK"),
        ("zacken", "#d9422c", ["#f2b632", "#f4ead2", "#14171c"], "8", "NADELÖHR", "KURVENÖL"),
        ("werksteam", "#14171c", ["#f2b632", "#d9422c"], "3", "SCHOTTERFIX", "GRIPWERK"),
        ("abendrot", "#4a1d3a", ["#f7c948", "#f0743e", "#d83a6a"], "61", "STAUBFUNK", "NADELÖHR"),
    ],
    "bavaro_m": [
        ("streifen", "#f4ead2", ["#3fa7c9", "#1c2f5c", "#d9422c"], "10", "KURVENÖL", "STAUBFUNK"),
        ("zielflagge", "#1c2f5c", ["#f4ead2", "#3fa7c9"], "31", "NADELÖHR", "GRIPWERK"),
        ("werksteam", "#2b2f36", ["#3fb7a3", "#f4ead2"], "6", "STAUBFUNK", "SCHOTTERFIX"),
        ("abendrot", "#14171c", ["#f2b632", "#e8742a", "#d9422c"], "77", "SCHOTTERFIX", "KURVENÖL"),
    ],
    "hayate_evo": [
        ("zacken", "#f4ead2", ["#d9422c", "#14171c", "#f2b632"], "18", "SCHOTTERFIX", "NADELÖHR"),
        ("streifen", "#14171c", ["#d9422c", "#f4ead2", "#8a8f98"], "29", "GRIPWERK", "STAUBFUNK"),
        ("zielflagge", "#f2b632", ["#14171c", "#d9422c"], "36", "KURVENÖL", "GRIPWERK"),
        ("werksteam", "#1f4fa3", ["#f4ead2", "#d9422c"], "15", "STAUBFUNK", "KURVENÖL"),
    ],
    "zuffen_rs": [
        ("streifen", "#f4ead2", ["#1c2f5c", "#d9422c", "#f2b632"], "20", "STAUBFUNK", "KURVENÖL"),
        ("werksteam", "#e8742a", ["#9ccbe0", "#1b2230"], "23", "GRIPWERK", "SCHOTTERFIX"),
        ("zacken", "#1c2f5c", ["#f2b632", "#f4ead2", "#d9422c"], "47", "NADELÖHR", "GRIPWERK"),
        ("zielflagge", "#8a8f98", ["#14171c", "#d9422c"], "12", "KURVENÖL", "NADELÖHR"),
    ],
    "firth_rs2": [
        ("werksteam", "#f4ead2", ["#1c2f5c", "#3fa7c9"], "21", "SCHOTTERFIX", "GRIPWERK"),
        ("abendrot", "#1b2230", ["#3fb7a3", "#3fa7c9", "#f4ead2"], "66", "NADELÖHR", "STAUBFUNK"),
        ("streifen", "#1d5c3f", ["#f2b632", "#f4ead2", "#14171c"], "52", "KURVENÖL", "SCHOTTERFIX"),
        ("zacken", "#d9422c", ["#f4ead2", "#1b2230", "#f2b632"], "38", "GRIPWERK", "NADELÖHR"),
    ],
    "pixie_13": [
        ("streifen", "#d9422c", ["#f4ead2", "#14171c", "#f4ead2"], "37", "NADELÖHR", "STAUBFUNK"),
        ("zielflagge", "#1d5c3f", ["#f4ead2", "#f2b632"], "52", "KURVENÖL", "GRIPWERK"),
        ("werksteam", "#9ccbe0", ["#1b2230", "#e8742a"], "16", "STAUBFUNK", "SCHOTTERFIX"),
        ("zacken", "#f2b632", ["#14171c", "#d9422c", "#f4ead2"], "64", "GRIPWERK", "KURVENÖL"),
    ],
    "falke_gt": [
        ("streifen", "#14171c", ["#d9422c", "#8a8f98", "#f4ead2"], "28", "SCHOTTERFIX", "GRIPWERK"),
        ("werksteam", "#f4ead2", ["#1f4fa3", "#f2b632"], "34", "KURVENÖL", "NADELÖHR"),
        ("abendrot", "#1c2f5c", ["#f7c948", "#f0743e", "#d83a6a"], "72", "STAUBFUNK", "KURVENÖL"),
        ("zielflagge", "#d9422c", ["#14171c", "#f4ead2"], "49", "GRIPWERK", "STAUBFUNK"),
    ],
    "lyonne": [
        ("zacken", "#1f4fa3", ["#f2b632", "#f4ead2", "#d9422c"], "30", "GRIPWERK", "SCHOTTERFIX"),
        ("werksteam", "#f4ead2", ["#d9422c", "#14171c"], "25", "NADELÖHR", "STAUBFUNK"),
        ("streifen", "#8a8f98", ["#1c2f5c", "#f4ead2", "#d9422c"], "46", "KURVENÖL", "GRIPWERK"),
        ("abendrot", "#14171c", ["#3fb7a3", "#3fa7c9", "#f4ead2"], "91", "SCHOTTERFIX", "NADELÖHR"),
    ],
    "torino_37": [
        ("streifen", "#f4ead2", ["#1c2f5c", "#3fa7c9", "#d9422c"], "39", "STAUBFUNK", "KURVENÖL"),
        ("abendrot", "#1d5c3f", ["#f2b632", "#e8742a", "#f4ead2"], "58", "GRIPWERK", "NADELÖHR"),
        ("werksteam", "#1c2f5c", ["#f2b632", "#f4ead2"], "26", "SCHOTTERFIX", "GRIPWERK"),
        ("zacken", "#14171c", ["#d9422c", "#f4ead2", "#8a8f98"], "43", "KURVENÖL", "STAUBFUNK"),
    ],
    "lyonne_t": [
        ("werksteam", "#f2b632", ["#1c2f5c", "#d9422c"], "32", "KURVENÖL", "SCHOTTERFIX"),
        ("streifen", "#f4ead2", ["#3fa7c9", "#1c2f5c", "#f2b632"], "40", "GRIPWERK", "NADELÖHR"),
        ("zielflagge", "#1b2230", ["#d9422c", "#f4ead2"], "67", "STAUBFUNK", "GRIPWERK"),
        ("zacken", "#2b7f6b", ["#f4ead2", "#f2b632", "#14171c"], "50", "NADELÖHR", "KURVENÖL"),
    ],
}


def measures():
    """scripts/car_dims.gd, written by tools/make_cars.py"""
    out = {}
    for m in re.finditer(r'"(\w+)": (\{.*\}),\n', open("scripts/car_dims.gd", encoding="utf8").read()):
        out[m[1]] = eval(m[2], {"true": True, "false": False})
    return out


DIMS = measures()


def font(size): return ImageFont.load_default(size)


def light(c): return sum(int(c[i:i + 2], 16) * w for i, w in ((1, .3), (3, .59), (5, .11))) > 140


class View:
    """Draws in metres; `flip` turns the shapes around, but never the letters."""
    def __init__(self, w, h, body, flip=False):
        self.w, self.h, self.flip, self.k = w, h, flip, PX * SS
        self.img = Image.new("RGB", (round(w * self.k), round(h * self.k)), body)
        self.d = ImageDraw.Draw(self.img)
    def p(self, x, y): return ((self.w - x if self.flip else x) * self.k, y * self.k)
    def poly(self, pts, c): self.d.polygon([self.p(*q) for q in pts], fill=c)
    def circle(self, x, y, r, c, line=None):
        a, b = self.p(x, y); r *= self.k
        self.d.ellipse((a - r, b - r, a + r, b + r), fill=c, outline=line, width=round(0.022 * self.k))
    def text(self, x, y, t, size, c, width=None, bold=0.05, turned=False):
        if turned:  # readable from the other side
            layer = View(self.w, self.h, "#000000"); layer.text(x, y, t, size, WHITE, width, bold)
            mask = layer.img.convert("L").rotate(180, center=self.p(x, y), resample=Image.Resampling.BICUBIC)
            self.img.paste(c, (0, 0), mask)
            return
        size *= self.k
        f = font(size)
        if width:
            f = font(min(size, size * width * self.k / f.getlength(t)))
        cx, cy = self.p(x, y); plain = t.replace("Ö", "O"); dot = f.size * .085
        self.d.text((cx, cy), plain, font=f, fill=c, anchor="mm", stroke_width=round(f.size * bold), stroke_fill=c)
        for i, ch in enumerate(t):  # the font has no umlauts
            if ch == "Ö":
                mid = cx - f.getlength(plain) / 2 + (f.getlength(plain[:i]) + f.getlength(plain[:i + 1])) / 2
                for dx in (-.16, .16):
                    a, b = mid + dx * f.size, cy - f.size * .52
                    self.d.ellipse((a - dot, b - dot, a + dot, b + dot), fill=c)
    def plate(self, x, y, num, r, c=CREAM, ink=INK):
        self.circle(x, y, r, c, ink)
        self.text(x, y, num, r * (1.25 if len(num) < 2 else 1.1), ink, bold=0.07)


def side(v, design, col, num, sp, body, d0, d1):
    # x: metres from the nose tip line, y: from 1.2 m above ground downwards; doors about 1.45..2.9, panel y 0.38..0.9
    ink = INK if light(body) else CREAM
    if design == "streifen":
        for i, c in enumerate(col):
            o = i * 0.13
            v.poly([(0, .50 + o), (1.3, .50 + o), (2.5, .36 + o), (4.4, .36 + o), (4.4, .26 + o), (2.45, .26 + o), (1.25, .40 + o), (0, .40 + o)], c)
    elif design == "werksteam":
        v.poly([(0, .78), (1.5, .78), (2.9, .36), (4.4, .36), (4.4, 1.1), (0, 1.1)], col[0])
        v.poly([(0, .78), (1.5, .78), (2.9, .36), (4.4, .36), (4.4, .29), (2.86, .29), (1.47, .71), (0, .71)], col[1])
    elif design == "zacken":
        for i, c in enumerate(col):
            o = 0.42 * i
            v.poly([(2.85 + o, 1.1), (3.25 + o, .62), (3.03 + o, .62), (3.55 + o, .2), (4.4, .2), (4.4, 1.1)], c)
        v.poly([(0, .62), (.95, .48), (.7, .66), (1.45, .58), (0, .82)], col[0])
    elif design == "zielflagge":
        q = 0.13
        for a in range(13):
            for b in range(6):
                if (a + b) % 2 == 0 and (a > 4 or (a * 7 + b * 5) % 5 < a + 1):
                    x = 3.02 + a * q
                    v.poly([(x, .30 + b * q), (x + q, .30 + b * q), (x + q, .43 + b * q), (x, .43 + b * q)], col[0])
        v.poly([(0, .84), (4.4, .84), (4.4, .90), (0, .90)], col[1])
    elif design == "abendrot":
        for i in range(7):
            y = .30 + i * .105; c = col[min(i * len(col) // 7, 2)]; x = 3.36 - i * .05
            v.poly([(x, y), (4.4, y), (4.4, y + .085 - i * .007), (x - .1, y + .085 - i * .007)], c)
        v.poly([(0, .80), (1.3, .80), (1.25, .84), (0, .84)], col[1])
    r = .19
    v.plate(d0 + r, .60, num, r)
    w = d1 - d0 - 2 * r - .06
    if w > .3:
        v.text(d1 - w / 2, {"streifen": .77, "zielflagge": .50}.get(design, .68), sp, .15, ink if design != "werksteam" else (INK if light(col[0]) else CREAM), w)


def top(v, d, design, col, num, sp, sp2, body):
    # x: 0..2.2 across (middle 1.1), y: metres from the nose
    ink = INK if light(body) else CREAM
    m = 1.1
    h0, h1 = d["hood"][0] + 2.2, d["hood"][2] + 2.2; mid = (h0 + h1) / 2; r0, r1 = d["roof"][0] + 2.2, d["roof"][1] + 2.2
    if design == "streifen":
        for i, c in enumerate(col):
            o = .17 * i
            v.poly([(.18 + o, 0), (.33 + o, 0), (.33 + o, .5), (1.30 + o, 2.2), (1.30 + o, 4.4), (1.15 + o, 4.4), (1.15 + o, 2.25), (.18 + o, .55)], c)
    elif design == "werksteam":
        v.poly([(m - .62, 0), (m + .62, 0), (m, 1.62)], col[0]); v.poly([(0, 3.15), (2.2, 3.15), (2.2, 4.4), (0, 4.4)], col[0])
        v.poly([(0, 3.07), (2.2, 3.07), (2.2, 3.15), (0, 3.15)], col[1])
        v.poly([(m - .72, 0), (m - .62, 0), (m, 1.62), (m, 1.86)], col[1]); v.poly([(m + .72, 0), (m + .62, 0), (m, 1.62), (m, 1.86)], col[1])
    elif design == "zacken":
        for i, c in enumerate(col):
            o = .36 * i
            v.poly([(0, .95 - o), (.75, 1.25 - o), (.55, .95 - o), (1.45, 1.2 - o), (1.25, .85 - o), (2.2, 1.15 - o), (2.2, .80 - o), (1.05, .5 - o), (1.25, .8 - o), (.35, .6 - o), (.5, .9 - o), (0, .7 - o)], c)
            v.poly([(0, 3.5 + o * .7), (1.0, 3.25 + o * .7), (.85, 3.5 + o * .7), (2.2, 3.15 + o * .7), (2.2, 3.4 + o * .7), (.6, 3.8 + o * .7), (.8, 3.5 + o * .7), (0, 3.7 + o * .7)], c)
    elif design == "zielflagge":
        q = .15
        v.poly([(m - .30, 0), (m + .30, 0), (m + .30, 4.4), (m - .30, 4.4)], col[1]); v.poly([(m - .24, 0), (m + .24, 0), (m + .24, 4.4), (m - .24, 4.4)], body)
        for a in range(16):
            for b in range(9):
                if (a + b) % 2 == 0:
                    v.poly([(a * q - .1, 3.15 + b * q), (a * q + q - .1, 3.15 + b * q), (a * q + q - .1, 3.15 + q + b * q), (a * q - .1, 3.15 + q + b * q)], col[0])
    elif design == "abendrot":
        v.circle(m, mid, .40, col[1])
        for i in range(7):
            y = mid - .36 + i * .118
            v.poly([(m - .7, y), (m + .7, y), (m + .7, y + .02 + .009 * (6 - i)), (m - .7, y + .02 + .009 * (6 - i))], body)
        for i, c in enumerate(col):
            v.poly([(0, 3.25 + i * .2), (2.2, 3.25 + i * .2), (2.2, 3.37 + i * .2), (0, 3.37 + i * .2)], c)
    v.plate(m, (r0 + r1) / 2 + .02, num, min(.38, (r1 - r0) / 2 + .01))
    if design in ("streifen", "werksteam") and d["boot"] and d["boot"][1] - d["boot"][0] > .3:  # engine covers have slats instead
        v.text(m - (.33 if design == "streifen" else 0), sum(d["boot"]) / 2 + 2.2, sp2, .16, ink if design == "streifen" else (INK if light(col[0]) else CREAM), .56 if design == "streifen" else .80)
    # on the bonnet to be read from the front; roof and boot from behind, like the camera in the race
    spot = {"streifen": (.20, mid, .13, .46), "zielflagge": (0, mid, .12, .42), "werksteam": (0, h0 + .16, .12, .46)}.get(design)
    if spot:
        x, y, size, width = spot
        v.text(m + x, y, sp, size, ink if design != "werksteam" else (INK if light(col[0]) else CREAM), width, turned=True)


def main():
    for car, sets in SETS.items():
        for design, body, col, num, sp, sp2 in sets:
            out = Image.new("RGB", (1024, 1024), body); d = DIMS[car]; r = .36 * d["wheel"][1] + .15
            doors = (d["arch"][0] + 2.2 + r, d["arch"][1] + 2.2 - r)
            t = View(2.2, 4.4, body); top(t, DIMS[car], design, col, num, sp, sp2, body)
            out.paste(t.img.transpose(Image.Transpose.TRANSPOSE).resize((1024, 512), Image.Resampling.LANCZOS), (0, 0))
            for i in range(2):
                s = View(4.4, 1.1, body, flip=i == 1); side(s, design, col, num, sp, body, *doors)
                out.paste(s.img.resize((1024, 256), Image.Resampling.LANCZOS), (0, 512 + 256 * i))
            out.quantize(64, dither=Image.Dither.NONE).save(f"{OUT}{car}_{design}.png", optimize=True)


main()
