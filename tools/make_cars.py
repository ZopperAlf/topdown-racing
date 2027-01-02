"""Builds all cars -> assets/models/car_<id>.glb and car_wheel.glb, and their measures -> scripts/car_dims.gd.
Usage from the project folder: blender --background --factory-startup --python tools/make_cars.py [-- <id> <id> ..]
Coordinates are those of the game: x right, y up, z back, metres. Every car is one set of numbers in CARS, close to the size of
real cars of its time. The names of the parts matter: scripts/car_parts.gd hides, widens or recolours them in the workshop.
"""
import bpy, bmesh, math, sys
from mathutils import Vector

MATS = {  # colour, metallic, roughness; Body, Accent, Mudflap and Taillight are tinted by the game
    "Body": ("C9421F", .16, .28), "Accent": ("F4F1E8", .05, .34), "Dark": ("15171B", 0, .7), "Steel": ("A9AEB6", .65, .34),
    "Glass": ("1A2834", .35, .10), "Headlight": ("FFF4D8", 0, .2), "Taillight": ("C0261A", 0, .4), "Amber": ("F0A020", 0, .4),
    "Mudflap": ("8C2E18", 0, .8), "Plate": ("E9E5DC", 0, .5), "Tire": ("17181B", 0, .92),
}
TYRE_R, TYRE_W = .36, .115  # of car_wheel.glb at scale 1: radius, half width

# nose, tail: z of the ends. hw: half width. top: [z, y] upper edge of the body from nose to tail. taper: how much narrower the ends are
# bow, rake: how round the nose is from above, how far it leans back; bowr, raker: the same for the tail
# cab: cowl, roof front, roof rear, foot of the rear window, height, half width below, half width of the roof
# side: borders of the side windows [z below, z above, is the field behind it a window]; wheels: [z front, z rear, scale]
# fl: fenders [how far out front, rear, height of the blend, squareness]
CARS = {
    "firth_mk2": dict(nose=-1.98, tail=2.00, hw=.80, top=[(-1.98, .76), (-1.90, .80), (-.66, .88), (1.20, .88), (1.92, .85), (2.00, .81)], taper=(.05, .05), bow=.05, rake=.04, bowr=.03, raker=-.03,
        cab=(-.66, -.12, .74, 1.20, 1.325, .735, .585), side=[(.16, .18, 1), (.84, .64, 0)], wheels=(-1.20, 1.18, .88), fl=(.025, .025, .07, 2), doors=(-.52, .44)),
    "valenza_hf": dict(nose=-1.95, tail=1.93, hw=.855, top=[(-1.95, .77), (-1.88, .81), (-.74, .885), (1.60, .90), (1.85, .88), (1.93, .82)], taper=(.05, .04), bow=.06, rake=.05, bowr=.04, raker=-.02,
        cab=(-.74, -.14, 1.28, 1.74, 1.32, .785, .635), side=[(.16, .18, 1), (.94, .88, 1), (1.24, 1.10, 0)], wheels=(-1.25, 1.22, .92), fl=(.055, .055, .10, 2.6), doors=(-.56, .17, .84)),
    "sapporo_b22": dict(nose=-2.16, tail=2.16, hw=.875, top=[(-2.16, .68), (-2.08, .73), (-1.60, .80), (-.76, .895), (1.40, .91), (2.06, .90), (2.16, .83)], taper=(.10, .07), bow=.13, rake=.10, bowr=.07, raker=-.04,
        cab=(-.78, -.06, .78, 1.38, 1.325, .795, .615), side=[(.18, .20, 1), (.86, .72, 1), (1.02, .80, 0)], wheels=(-1.29, 1.25, .93), fl=(.045, .05, .12, 2), doors=(-.56, .19, .84)),
    "alpen_4s": dict(nose=-2.06, tail=2.06, hw=.90, top=[(-2.06, .77), (-1.98, .81), (-.74, .895), (1.26, .90), (1.98, .88), (2.06, .83)], taper=(.05, .05), bow=.05, rake=.05, bowr=.04, raker=-.04,
        cab=(-.74, -.10, .70, 1.30, 1.31, .80, .625), side=[(.24, .26, 1), (.88, .66, 0)], wheels=(-1.24, 1.02, .95), fl=(.07, .07, .09, 4.5), doors=(-.54, .48)),
    "monza_b4": dict(nose=-2.05, tail=2.06, hw=.90, top=[(-2.05, .56), (-1.98, .60), (-1.50, .69), (-.92, .77), (-.30, .81), (1.20, .86), (1.96, .84), (2.06, .78)], taper=(.10, .05), bow=.12, rake=.12, bowr=.04, raker=-.05,
        cab=(-.94, -.12, .50, 1.34, 1.185, .775, .585), side=[(.42, .34, 1), (.80, .52, 0)], wheels=(-1.24, 1.22, .92), fl=(.055, .075, .12, 2.2), doors=(-.62, .40), hump=[(-1.24, .55, .055)]),
    "meteora_hf": dict(nose=-1.86, tail=1.86, hw=.875, top=[(-1.86, .50), (-1.80, .535), (-1.30, .66), (-.70, .765), (-.20, .80), (1.10, .83), (1.78, .84), (1.86, .80)], taper=(.13, .05), bow=.16, rake=.12, bowr=.03, raker=-.10,
        cab=(-.76, .02, .34, .96, 1.125, .765, .555), side=[(.40, .30, 0), (.66, .36, 0)], wheels=(-1.10, 1.10, .89), fl=(.045, .085, .13, 2.2), doors=(-.50, .42), hump=[(-1.10, .55, .075)], cbow=(.24, .03)),
    "bavaro_m": dict(nose=-2.15, tail=2.15, hw=.845, top=[(-2.15, .76), (-2.07, .80), (-.68, .885), (1.30, .89), (2.07, .875), (2.15, .82)], taper=(.06, .05), bow=.05, rake=-.03, bowr=.03, raker=-.03,
        cab=(-.70, -.08, .78, 1.28, 1.315, .76, .60), side=[(.26, .26, 1), (.94, .72, 0)], wheels=(-1.33, 1.23, .92), fl=(.065, .07, .08, 4.0), doors=(-.56, .52)),
    "hayate_evo": dict(nose=-2.16, tail=2.14, hw=.88, top=[(-2.16, .70), (-2.08, .745), (-1.60, .81), (-.76, .90), (1.40, .93), (2.05, .93), (2.14, .87)], taper=(.06, .05), bow=.07, rake=.06, bowr=.04, raker=-.03,
        cab=(-.78, -.10, .80, 1.34, 1.33, .79, .625), side=[(.18, .20, 1), (.88, .74, 1), (1.04, .82, 0)], wheels=(-1.30, 1.21, .94), fl=(.055, .060, .10, 2.8), doors=(-.56, .19, .84)),
    "zuffen_rs": dict(nose=-2.08, tail=2.10, hw=.855, top=[(-2.08, .60), (-2.00, .655), (-1.50, .745), (-.70, .85), (1.10, .86), (1.55, .83), (2.02, .71), (2.10, .64)], taper=(.13, .10), bow=.16, rake=.06, bowr=.12, raker=-.05,
        cab=(-.70, -.10, .40, 1.66, 1.285, .745, .575), side=[(.34, .32, 1), (1.02, .52, 0)], wheels=(-1.13, 1.16, .93), fl=(.045, .105, .15, 2.1), doors=(-.50, .48), hump=[(-1.62, .85, .095)], cbow=(.11, .10)),
    "firth_rs2": dict(nose=-2.00, tail=2.02, hw=.90, top=[(-2.00, .64), (-1.92, .69), (-1.50, .765), (-1.00, .835), (-.30, .87), (1.30, .88), (1.94, .84), (2.02, .78)], taper=(.13, .08), bow=.17, rake=.12, bowr=.09, raker=-.05,
        cab=(-1.02, -.26, .50, 1.20, 1.265, .775, .595), side=[(.34, .28, 1), (.72, .48, 0)], wheels=(-1.27, 1.25, .94), fl=(.045, .055, .14, 2.0), doors=(-.66, .34), cbow=(.16, .05)),
    "pixie_13": dict(nose=-1.60, tail=1.58, hw=.735, top=[(-1.60, .74), (-1.53, .785), (-.72, .865), (1.28, .875), (1.50, .86), (1.58, .80)], taper=(.07, .06), bow=.09, rake=.05, bowr=.05, raker=-.01,
        cab=(-.72, -.34, .98, 1.38, 1.30, .675, .570), side=[(.30, .31, 1), (1.08, .93, 0)], wheels=(-1.06, 1.05, .80), fl=(.045, .045, .06, 2.0), doors=(-.50, .36), two_tone=True),
    "falke_gt": dict(nose=-1.99, tail=1.97, hw=.835, top=[(-1.99, .77), (-1.91, .81), (-.76, .90), (1.58, .915), (1.87, .89), (1.97, .82)], taper=(.06, .05), bow=.07, rake=.05, bowr=.04, raker=-.02,
        cab=(-.76, -.12, 1.24, 1.74, 1.335, .770, .625), side=[(.36, .36, 1), (1.04, .94, 0)], wheels=(-1.25, 1.21, .92), fl=(.040, .040, .07, 2.6), doors=(-.58, .50)),
    "lyonne": dict(nose=-1.95, tail=1.92, hw=.865, top=[(-1.95, .66), (-1.87, .725), (-1.40, .815), (-.88, .905), (1.50, .935), (1.82, .905), (1.92, .83)], taper=(.12, .07), bow=.15, rake=.11, bowr=.08, raker=-.03,
        cab=(-.92, -.10, 1.14, 1.72, 1.335, .785, .615), side=[(.26, .26, 1), (1.02, .90, 0)], wheels=(-1.23, 1.23, .94), fl=(.050, .060, .12, 2.2), doors=(-.62, .42), cbow=(.14, .05)),
    "torino_37": dict(nose=-1.97, tail=1.97, hw=.90, top=[(-1.97, .56), (-1.89, .60), (-1.40, .70), (-.86, .785), (-.20, .82), (1.20, .865), (1.88, .855), (1.97, .79)], taper=(.11, .05), bow=.13, rake=.12, bowr=.03, raker=-.06,
        cab=(-.88, -.06, .46, 1.02, 1.205, .775, .580), side=[(.40, .34, 1), (.72, .45, 0)], wheels=(-1.22, 1.22, .94), fl=(.055, .085, .13, 2.2), doors=(-.58, .42), hump=[(-1.22, .55, .055), (1.22, .60, .030)], cbow=(.18, .03)),
    "lyonne_t": dict(nose=-1.93, tail=1.90, hw=.865, top=[(-1.93, .72), (-1.85, .775), (-.84, .89), (1.48, .905), (1.80, .885), (1.90, .82)], taper=(.08, .06), bow=.09, rake=.10, bowr=.05, raker=-.02,
        cab=(-.86, -.14, 1.10, 1.66, 1.325, .780, .625), side=[(.28, .29, 1), (.98, .88, 0)], wheels=(-1.26, 1.24, .95), fl=(.070, .105, .12, 2.8), doors=(-.64, .42)),
}


def B(v): return Vector((v[0], -v[2], v[1]))  # game -> Blender
def lerp(a, b, t): return a + (b - a) * t
def clamp(v, a=0.0, b=1.0): return max(a, min(b, v))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n, (c, met, rough) in MATS.items():
        m = bpy.data.materials.new("Mat_" + n)
        m.use_nodes = True
        p = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
        p.inputs["Base Color"].default_value = [pow(int(c[i:i + 2], 16) / 255, 2.2) for i in (0, 2, 4)] + [1]
        p.inputs["Metallic"].default_value = met
        p.inputs["Roughness"].default_value = rough


def finish(name, bm, mats, smooth=28.0, bevel=0.0):
    """bmesh in game coordinates -> object"""
    for v in bm.verts:
        v.co = B(v.co)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats:
        me.materials.append(bpy.data.materials["Mat_" + m])
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if bevel:
        mod = o.modifiers.new("b", "BEVEL"); mod.width = bevel; mod.segments = 1; mod.limit_method = "ANGLE"; mod.angle_limit = math.radians(35)
        use(o); bpy.ops.object.modifier_apply(modifier=mod.name)
    use(o); bpy.ops.object.shade_auto_smooth(angle=math.radians(smooth))
    for mod in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o


def use(o):
    for x in bpy.context.selected_objects:
        x.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o


def grid(bm, rows, mat=0, closed=False):
    """faces between rows of points"""
    vs = [[bm.verts.new(p) for p in r] for r in rows]
    out = []
    for a in range(len(vs) - 1):
        n = len(vs[a])
        for i in range(n if closed else n - 1):
            f = bm.faces.new((vs[a][i], vs[a][(i + 1) % n], vs[a + 1][(i + 1) % n], vs[a + 1][i])); f.material_index = mat
            out.append(f)
    return vs, out


def solid(name, rows, mat, smooth=28.0, bevel=0.0):
    """closed tube through rings of points"""
    bm = bmesh.new(); vs, _ = grid(bm, rows, closed=True)
    bm.faces.new(vs[0]); bm.faces.new(vs[-1])
    return finish(name, bm, [mat], smooth, bevel)


def box(name, c, s, m, bevel=.008, tilt=0.0, yaw=0.0):
    rows = []
    for z in (-.5, .5):
        r = []
        for x, y in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)):
            px, py, pz = x * s[0], y * s[1], z * s[2]
            a = math.radians(tilt); py, pz = py * math.cos(a) - pz * math.sin(a), py * math.sin(a) + pz * math.cos(a)
            a = math.radians(yaw); px, pz = px * math.cos(a) + pz * math.sin(a), -px * math.sin(a) + pz * math.cos(a)
            r.append((px + c[0], py + c[1], pz + c[2]))
        rows.append(r)
    return solid(name, rows, m, 28.0, min(bevel, min(s) * .3))


def tube(name, c, r, l, m, n=14, r2=None, axis="z"):
    rows = []
    for t, q in ((-.5, r), (.5, r if r2 is None else r2)):
        ring = []
        for i in range(n):
            a = math.tau * i / n; u, v, w = math.cos(a) * q, math.sin(a) * q, t * l
            ring.append({"z": (c[0] + u, c[1] + v, c[2] + w), "x": (c[0] + w, c[1] + u, c[2] + v), "y": (c[0] + u, c[1] + w, c[2] + v)}[axis])
        rows.append(ring)
    return solid(name, rows, m, 40.0)


def both(f, *a, **k):
    """the same on both sides: f(name, side, ...)"""
    for s, n in ((1, "R"), (-1, "L")):
        f(n, s, *a, **k)


class Car:
    def __init__(self, c):
        self.__dict__.update(c)
        self.zf, self.zr, self.ws = c["wheels"]
        self.wy = .35 * self.ws
        self.low = c.get("low", .23)
        self.arch = TYRE_R * self.ws + .035
        # tyres end just inside of the fenders
        self.wx = self.hw + min(self.fl[0], self.fl[1]) - TYRE_W * self.ws - .005

    # ---- the surface of the body ----
    def w(self, z):
        a = clamp((z - self.nose) / .95); b = clamp((self.tail - z) / .95)
        return self.hw * (1 - self.taper[0] * (1 - a) ** 2.2 - self.taper[1] * (1 - b) ** 2.2)

    def t(self, z):
        p = self.top
        if z <= p[0][0]: return p[0][1]
        for (a, ya), (b, yb) in zip(p, p[1:]):
            if z <= b: return lerp(ya, yb, (z - a) / (b - a))
        return p[-1][1]

    def push(self, x, y, z):
        """roundness of nose and tail"""
        a = clamp(1 - (z - self.nose) / .55); b = clamp(1 - (self.tail - z) / .55)
        q = (x / self.hw) ** 2; h = max(0, y - .42)
        return z + a * (self.bow * q + self.rake * h / .4) - b * (self.bowr * q - self.raker * h / .4)

    def half(self, z):
        w, t, l = self.w(z), self.t(z), self.low
        end = min(z - self.nose, self.tail - z)
        up = .05 * clamp(1 - end / .5)
        crown = .030; h = 0.0
        for zc, ln, hh in self.__dict__.get("hump", ()):  # wings that stand higher than the bonnet
            q = clamp(1 - abs(z - zc) / ln); h = max(h, hh * q * q * (3 - 2 * q))
        t += h
        return [(w - .09, l + up), (w - .022, l + .07 + up), (w, lerp(l, t, .48)), (w - .006, t - .125), (w - .022, t - .060), (w - .052, t - .020), (w - .105, t), (w * .55, t + crown * .75 - h * .9), (0, t + crown - h)]

    def side_x(self, z, y):
        h = self.half(z)[:7]
        for (xa, ya), (xb, yb) in zip(h, h[1:]):
            if y <= yb: return lerp(xa, xb, clamp((y - ya) / max(yb - ya, 1e-4)))
        return h[-1][0]

    def top_y(self, x, z):
        h = self.half(z)[5:]
        x = abs(x)
        for (xa, ya), (xb, yb) in zip(h, h[1:]):
            if x >= xb: return lerp(yb, ya, clamp((x - xb) / max(xa - xb, 1e-4)))
        return h[-1][1]

    def nz(self, x, y): return self.push(x, y, self.nose)
    def tz(self, x, y): return self.push(x, y, self.tail)

    # ---- big parts ----
    def hull(self):
        zs = sorted({self.nose, self.nose + .035, self.nose + .12, self.nose + .26, self.tail - .035, self.tail - .12, self.tail - .26, *[z for z, _ in self.top], *[self.nose + .42 + i * .22 for i in range(40) if self.nose + .42 + i * .22 < self.tail - .36]})
        zs = [z for i, z in enumerate(zs) if i == 0 or z - zs[i - 1] > .02]
        bm = bmesh.new(); rows = []
        for z in zs:
            k = .965 if z in (zs[0], zs[-1]) else 1.0
            h = [(x * k, y if y < .5 or k == 1 else y - .018) for x, y in self.half(z)]
            rows.append([(x, y, self.push(x, y, z)) for x, y in h] + [(-x, y, self.push(x, y, z)) for x, y in reversed(h[:-1])])
        vs, _ = grid(bm, rows)
        for r in range(len(vs) - 1):  # underside
            bm.faces.new((vs[r][0], vs[r][-1], vs[r + 1][-1], vs[r + 1][0])).material_index = 1
        n = len(vs[0])
        for end, f in ((0, self.nz), (-1, self.tz)):  # nose and tail, round from above
            cols = [1, .6, .2, -.2, -.6, -1]; prev = None
            for i in range(n // 2):
                a, b = vs[end][i], vs[end][n - 1 - i]
                row = [a] + [bm.verts.new((a.co.x * c, a.co.y, f(a.co.x * c, a.co.y))) for c in cols[1:-1]] + [b]
                if prev:
                    for j in range(5):
                        bm.faces.new((prev[j], prev[j + 1], row[j + 1], row[j]))
                prev = row
            bm.faces.new(prev + [vs[end][n // 2]])
        for x in [v for v in bm.verts if not v.link_faces]:
            bm.verts.remove(x)
        o = finish("Hull", bm, ["Body", "Dark"])
        for z in (self.zf, self.zr):
            for s in (-1, 1):
                ring = [(math.cos(math.tau * i / 30) * self.arch + self.wy, math.sin(math.tau * i / 30) * self.arch + z) for i in range(30)]
                cut = solid("cut", [[(s * x, y, q) for y, q in ring] for x in (self.hw - .33, self.hw + .3)], "Dark")
                m = o.modifiers.new("cut", "BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"; m.solver = "EXACT"
                try: m.material_mode = "TRANSFER"
                except AttributeError: pass
                use(o); bpy.ops.object.modifier_apply(modifier=m.name); bpy.data.objects.remove(cut)

    def cabin(self):
        cowl, rf, rr, rb, top, wb, wt = self.cab
        bf, br = self.__dict__.get("cbow", (.10, .05))
        bm = bmesh.new()
        kw = .955  # the roof is a little narrower at its ends
        low = [(0, cowl - bf), (wb * .58, cowl - bf * .62), (wb * .97, cowl + .07)]
        up = [(0, rf - bf * .55), (wt * .58, rf - bf * .30), (wt * kw, rf + .055)]
        for zb, zt, _ in self.side:
            low.append((wb, zb)); up.append((wt, zt))
        k = len(low)
        low += [(wb * .95, rb - .07), (wb * .58, rb + br * .5), (0, rb + br)]
        up += [(wt * .94, rr - .04), (wt * .58, rr + br * .3), (0, rr + br * .5)]
        edge = top - .045
        def ring(pts, y):
            r = [(x, y(x, z), z) for x, z in pts]
            return r + [(-x, q, z) for x, q, z in reversed(r[1:-1])]
        r0 = ring(low, lambda x, z: self.t(z) - .012 if abs(x) > .3 else self.top_y(x, z) - .012)
        r1 = ring(up, lambda x, z: edge + .018 * (1 - (x / wt) ** 2))
        mid = (rf + rr) / 2; ln = (rr - rf) / 2
        r2 = [(x * .86, top - .010 + .008 * (1 - (x / wt) ** 2), mid + (z - mid) * (1 - .07 / ln)) for x, _, z in r1]
        r3 = [(x * .45, top + .006, mid + (z - mid) * .62) for x, _, z in r1]
        vs, fs = grid(bm, [r0, r1, r2, r3], closed=True)
        bm.faces.new(vs[3])
        n = len(r0)
        wall = fs[:n]
        glass = [[wall[i] for i in (0, 1, n - 2, n - 1)]]  # windscreen, then the sides
        flags = [1] + [f for _, _, f in self.side]
        for i, f in enumerate(flags):
            if f:
                glass += [[wall[2 + i]], [wall[n - 3 - i]]]
        glass.append([wall[i] for i in (k, k + 1, n - 2 - k, n - 1 - k)])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for j, region in enumerate(glass):
            th = .040 if j in (0, len(glass) - 1) else .030
            bmesh.ops.inset_region(bm, faces=region, thickness=th, depth=-.010, use_even_offset=True)
            for f in region:
                f.material_index = 1
        finish("Cabin", bm, ["Body", "Glass"], 24)
        if self.__dict__.get("two_tone"):  # roof in the second colour, goes with the stripes when the car gets painted
            bm = bmesh.new(); g = .009
            skin = [[(x + math.copysign(g, x) if abs(x) > .001 else 0, y + g, z + math.copysign(g, z - mid)) for x, y, z in r] for r in (r1, r2, r3)]
            vs, _ = grid(bm, [[(x * .97, y - .012, mid + (z - mid) * .97) for x, y, z in r1], *skin], closed=True)
            bm.faces.new(vs[0]); bm.faces.new(vs[-1]); finish("Stripe_Roof", bm, ["Accent"], 24)
        for s in (-1, 1):  # wipers
            a, b = (s * .05 - .12, .10), (s * .05 + .30, .17)
            rows = []
            for x, f in (a, b):
                q = (x / wb) ** 2
                z = lerp(cowl - bf + bf * q, rf - bf * .55, f); y = lerp(self.t(cowl) + .02, edge, f)
                rows.append([(x, y + .010, z - .012), (x, y + .020, z - .008), (x, y + .016, z + .002), (x, y + .004, z - .004)])
            solid("Wiper_%d" % s, rows, "Dark")

    def flare(self, n, s, z0, out, sq, tag):
        """blends out of the body towards the edge of the wheel arch"""
        r0 = self.arch - .012; blend = self.fl[2]; bm = bmesh.new(); rows = []
        for i in range(23):
            a = math.radians(-14 + 208 * i / 22); ca, sa = math.cos(a), math.sin(a)
            e = (abs(ca) ** sq + abs(sa) ** sq) ** (-1 / sq) if sq > 2 else 1.0
            e = lerp(1.0, e, .75)
            def at(r, d):
                y, z = self.wy + sa * r, z0 + ca * r
                y = min(y, self.t(z) - .030)
                return y, z, (self.side_x(z, y) + d)
            rim = max(self.side_x(z0 + ca * r0, self.wy + sa * r0), self.side_x(z0, self.wy + r0)) + out
            y, z, _ = at(r0, 0); row = [(s * (self.hw - .30), y, z), (s * rim, y, z)]
            y, z, _ = at(r0 + .022, 0); row.append((s * rim, y, z))
            y, z, x = at((r0 + .022 + blend * .45) * e, 0); row.append((s * lerp(rim, x, .22), y, z))
            y, z, x = at((r0 + .03 + blend) * e, 0); row.append((s * (x - .012), y, z))
            rows.append(row)
        vs, fs = grid(bm, rows)
        for f in fs[::4]:
            f.material_index = 1
        finish("Flare%s_%s" % (tag, n), bm, ["Body", "Dark"], 40)

    def bumper(self, name, front, y0, y1, out, mat, reach=.30, depth=.10):
        """goes round the corners and ends before the wheels"""
        f = self.nz if front else self.tz; sg = -1 if front else 1
        end = (self.zf - self.arch - .03) if front else (self.zr + self.arch + .03)
        tip = self.nose if front else self.tail
        stop = clamp(tip - sg * reach, min(tip, end), max(tip, end)); ym = (y0 + y1) / 2
        path = [(x, f(x, ym) + sg * out) for x in [self.hw * q for q in (0, .35, .65, .84)]]
        w0 = self.side_x(tip - sg * .12, ym)
        path += [(w0 * .955 + out * .5, f(w0 * .95, ym) + sg * out * .55), (self.side_x(tip - sg * .16, ym) + out * .62, tip - sg * .13), (self.side_x(stop, ym) + .012, stop)]
        path = [(-x, z) for x, z in reversed(path[1:])] + path
        rows = []
        for x, z in path:
            d = Vector((x, 0, (z - (tip - sg * .9)) * 1.0)); k = abs(x) / self.hw
            inx = x * (1 - depth / self.hw * clamp((k - .7) / .3)); inz = z - sg * depth * clamp((1.06 - k) / .2, .0, 1)
            c = min(.022, (y1 - y0) * .25)
            rows.append([(inx, y0, inz), (lerp(x, inx, .3), y0, lerp(z, inz, .3)), (x, y0 + c, z), (x, y1 - c, z), (lerp(x, inx, .3), y1, lerp(z, inz, .3)), (inx, y1, inz)])
        return solid(name, rows, mat, 32)

    # ---- pieces that lie on the body ----
    def face(self, name, x0, x1, y0, y1, mat, out=.012, front=True, deep=.03, mirror=True, slant=0.0, n=4):
        """panel on the nose or the tail. slant: outer end higher"""
        f = self.nz if front else self.tz; sg = -1 if front else 1
        for s in ((1, -1) if mirror else (1,)):
            rows = []
            for i in range(n + 1):
                x = lerp(x0, x1, i / n); a, b = y0 + slant * i / n, y1 + slant * .5 * i / n
                zo = [f(x, y) + sg * out for y in (a, b)]
                rows.append([(s * x, a, zo[0]), (s * x, b, zo[1]), (s * x, b, zo[1] - sg * (out + deep)), (s * x, a, zo[0] - sg * (out + deep))])
            solid(name + ("" if not mirror else ("_R" if s > 0 else "_L")), rows, mat, 20)

    def round(self, name, x, y, r, mat="Headlight", out=.010, front=True, rim="Dark", mirror=True):
        f = self.nz if front else self.tz; sg = -1 if front else 1
        for s in ((1, -1) if mirror else (1,)):
            z = f(x, y); t = "" if not mirror else ("_R" if s > 0 else "_L")
            if rim:
                tube(name + "Rim" + t, (s * x, y, z + sg * (out - .03)), r * 1.16, .08, rim, 18)
            tube(name + t, (s * x, y, z + sg * (out + .018)), r, .03, mat, 18, None if front else None)

    def strip_side(self, name, z0, z1, y0, y1, mat, out=.006, n=6):
        for s in (1, -1):
            rows = []
            for i in range(n + 1):
                z = lerp(z0, z1, i / n)
                a, b = self.side_x(z, y0), self.side_x(z, y1)
                rows.append([(s * (a + out), y0, z), (s * (b + out), y1, z), (s * (b - .01), y1, z), (s * (a - .01), y0, z)])
            solid("%s_%s" % (name, "R" if s > 0 else "L"), rows, mat)

    def gap(self, name, z, y0, y1, lean=0.0):
        for s in (1, -1):
            rows = []
            for i in range(6):
                y = lerp(y0, y1, i / 5); q = z + lean * i / 5; x = self.side_x(q, y)
                rows.append([(s * (x + .003), y, q - .006), (s * (x + .003), y, q + .006), (s * (x - .01), y, q + .006), (s * (x - .01), y, q - .006)])
            solid("%s_%s" % (name, "R" if s > 0 else "L"), rows, "Dark")

    def lid(self, name, x, z0, z1, mat="Body", up=.012, x1=None, n=8, round_=.05, seam=True):
        """bonnet, boot lid or a field on them; a dark seam around it"""
        x1 = x if x1 is None else x1
        def sheet(nm, grow, up_, m):
            rows = []
            for i in range(n + 1):
                t = i / n; z = lerp(z0 - grow, z1 + grow, t); w = lerp(x, x1, t) + grow
                if i in (0, n): w -= round_
                xs = [w, w * .6, w * .2, -w * .2, -w * .6, -w]
                rows.append([(q, self.top_y(q, z) + up_, self.push(q, .8, z)) for q in xs] + [(q, self.top_y(q, z) - .02, self.push(q, .8, z)) for q in reversed(xs)])
            solid(nm, rows, m)
        sheet(name, 0, up, mat)
        if seam: sheet(name + "Seam", .009, up - .006, "Dark")

    def on_top(self, name, x, z, sx, sz, h, mat="Dark", bevel=.006, mirror=False, lift=0.0):
        for s in ((1, -1) if mirror else (1,)):
            sl = math.degrees(math.atan2(self.top_y(x, z + .1) - self.top_y(x, z - .1), .2))
            box(name + ("" if not mirror else ("_R" if s > 0 else "_L")), (s * x, self.top_y(x, z) + h / 2 + lift, z), (sx, h, sz), mat, bevel, -sl)

    # ---- what every car has ----
    def common(self, mirrors="Body", flaps=True, skirt="Dark", handles=True, antenna=True):
        cowl, rf, rr, rb, top, wb, wt = self.cab
        self.hull(); self.cabin()
        for z, o, tag in ((self.zf, self.fl[0], "F"), (self.zr, self.fl[1], "R")):
            both(self.flare, z, o, self.fl[3], tag)
        a, b = self.zf + self.arch + .02, self.zr - self.arch - .02
        for s, n in ((1, "R"), (-1, "L")):
            x = self.hw
            rows = [[(s * (x - .12), .17, z), (s * (x - .03), .175, z), (s * (x + .004), .215, z), (s * (x - .010), .285, z), (s * (x - .12), .285, z)] for z in (a, b)]
            solid("Skirt_" + n, rows, skirt)
            mz = cowl + .22
            box("Mirror_" + n, (s * (wb + .085), self.t(mz) + .070, mz), (.15, .085, .075), mirrors, .022, 0, s * -14)
            box("MirrorFoot_" + n, (s * (wb + .010), self.t(mz) + .030, mz + .015), (.08, .025, .05), "Dark")
            if flaps:
                box("Flap_" + n, (s * (self.wx + .005), .245, self.zr + self.arch + .05), (.20, .22, .016), "Mudflap", .004, 6)
        ds = self.doors
        for i, z in enumerate(ds):
            self.gap("DoorGap%d" % i, z, .31, self.t(z) - .030)
            if handles and i:
                self.strip_side("Handle%d" % i, z - .17, z - .055, self.t(z) - .165, self.t(z) - .140, "Dark", .016, 2)
        box("Under", (0, .215, (self.nose + self.tail) / 2), (self.hw * 1.5, .07, self.tail - self.nose - .70), "Dark")
        if antenna:
            tube("Antenna", (wt * .55, top + .15, rr - .10), .006, .30, "Dark", 6, None, "y")

    def plate(self, front, y, out):
        f = self.nz if front else self.tz; sg = -1 if front else 1
        box("Bump%s_Plate" % ("F" if front else "R"), (0, y, f(0, y) + sg * (out + .008)), (.44 if front else .46, .095, .014), "Plate", .003)

    def pipes(self, xs, r=.032, y=.235, l=.20):
        for i, x in enumerate(xs):
            z = self.tail + .03
            tube("Exh_%d" % i, (x, y, z - l / 2 + .03), r, l, "Steel", 12)
            tube("ExhIn_%d" % i, (x, y, z + .031), r * .78, .006, "Dark", 12)

    def spare_parts(self):
        """for the workshop, they follow the round nose and tail. CarModel leaves out everything called Alt_ until it is bought"""
        n = "Alt_front_rallye_"; hi = min(.49, self.t(self.nose) - .10); w = self.w(self.nose + .1)
        self.bumper(n + "Skirt", True, .17, hi, .070, "Body", .5); self.bumper(n + "Splitter", True, .125, .158, .135, "Dark", .5, .16)
        self.face(n + "Mouth", 0, w * .48, .225, hi - .10, "Dark", .074, n=3)
        for y in (.255, .295):
            self.face(n + "Bar%d" % (y * 1000), 0, w * .47, y - .005, y + .005, "Steel", .080, n=3)
        self.round(n + "Lamp", w * .72, lerp(.17, hi, .52), .070, "Amber", .060)
        n = "Alt_rear_diffuser_"
        self.bumper(n + "Skirt", False, .30, .52, .062, "Body", .5); self.bumper(n + "Low", False, .175, .298, .035, "Dark", .5)
        for x in (.12, .34, .56):
            both(lambda k, s: box(n + "Fin%d_%s" % (x * 100, k), (s * x, .215, self.tail + .035), (.022, .15, .22), "Dark", .004))

    def lip(self, z, w, h, m="Dark", tilt=-16, l=.10):
        """small spoiler on the edge of the boot"""
        box("Wing_Lip", (0, self.t(z) + h / 2 + .012, z), (w * 2, h, l), m, .010, tilt)


# ---------- the cars ----------

def firth_mk2(c):
    c.common(mirrors="Dark")
    c.lid("Hood", .64, -1.84, -.80, x1=.68)
    c.lid("Boot", .62, 1.34, 1.90, x1=.60)
    c.face("Grille", 0, .71, .53, .715, "Dark", .004, mirror=True, n=3)
    for y in (.575, .622, .669):
        c.face("GrilleBar%d" % (y * 1000), 0, .42, y - .005, y + .005, "Steel", .010, n=2)
    c.round("Head", .565, .622, .088, rim="Steel", out=.012)
    c.face("Amber", .60, .715, .435, .485, "Amber", .010, n=1)
    c.bumper("BumpF", True, .36, .455, .055, "Steel"); c.bumper("BumpR", False, .36, .455, .055, "Steel")
    c.plate(True, .405, .055); c.plate(False, .585, .004)
    c.face("Tail", .46, .72, .55, .685, "Taillight", .008, False, n=2); c.face("TailAmber", .36, .455, .55, .685, "Amber", .008, False, n=1)
    c.strip_side("Stripe", -.78, .78, .470, .500, "Accent", .008)
    c.on_top("HoodTop", .30, -.90, .22, .035, .008, mirror=True)
    c.lip(1.90, .66, .035)
    c.pipes([-.46])


def valenza_hf(c):
    c.common(skirt="Body")
    c.lid("Hood", .68, -1.82, -.88, x1=.72)
    c.on_top("HoodTop_Bulge", 0, -1.28, .74, .78, .030, "Body", .022)
    for z in (-1.52, -1.42):
        c.on_top("HoodTop_Vent%d" % (z * -100), .24, z, .30, .055, .006, mirror=True, lift=.030)
    c.face("Grille", 0, .74, .565, .715, "Dark", .004, n=3)
    c.face("GrilleFrame", 0, .33, .700, .715, "Steel", .012, n=2); c.face("GrilleBar", 0, .010, .57, .705, "Steel", .012, n=1)
    c.round("HeadIn", .435, .640, .066, out=.008, rim="Steel"); c.round("HeadOut", .625, .640, .078, out=.008, rim="Steel")
    c.bumper("BumpF", True, .27, .505, .045, "Body"); c.bumper("BumpR", False, .29, .50, .045, "Body")
    c.face("BumpF_Mouth", 0, .44, .315, .425, "Dark", .050, n=3); c.round("BumpF_Fog", .60, .375, .055, "Amber", .046)
    c.plate(True, .470, .046); c.plate(False, .600, .004)
    c.face("Tail", .47, .775, .555, .735, "Taillight", .008, False, n=3); c.face("TailAmber", .47, .775, .735, .775, "Amber", .008, False, n=3)
    c.strip_side("Stripe", -.80, .78, .500, .525, "Accent", .008)
    c.strip_side("Mould", -.80, .78, .440, .480, "Dark", .008)
    top, rr, wt = c.cab[4], c.cab[2], c.cab[6]
    box("Wing_Roof", (0, top - .022, rr + .050), (wt * 1.80, .026, .17), "Body", .008, 9)
    c.pipes([.42, .50], .028)


def sapporo_b22(c):
    c.common(skirt="Body")
    c.lid("Hood", .62, -1.98, -.90, x1=.73)
    c.on_top("HoodTop_Scoop", 0, -1.20, .52, .42, .060, "Body", .024)
    c.on_top("HoodTop_Mouth", 0, -1.415, .44, .02, .040, "Dark", .003, lift=.012)
    c.on_top("HoodTop_Slit", .45, -1.38, .17, .18, .006, mirror=True)
    c.lid("Boot", .66, 1.50, 2.04, x1=.64)
    c.face("Grille", 0, .30, .545, .640, "Dark", .004, n=2); c.face("GrilleBar", 0, .29, .586, .600, "Steel", .012, n=2)
    c.face("Head", .36, .735, .540, .650, "Headlight", .006, n=4, slant=.012); c.face("Amber", .745, .800, .555, .650, "Amber", .006, n=1)
    c.bumper("BumpF", True, .21, .500, .050, "Body", .5); c.bumper("BumpR", False, .24, .52, .045, "Body", .5)
    c.face("BumpF_Mouth", 0, .40, .285, .425, "Dark", .054, n=3); c.round("BumpF_Fog", .575, .355, .078, "Amber", .046)
    c.plate(True, .455, .052); c.plate(False, .620, .004)
    c.face("Tail", .44, .795, .580, .735, "Taillight", .008, False, n=3); c.face("TailAmber", .44, .56, .735, .770, "Amber", .008, False, n=1)
    c.strip_side("Stripe", -.80, .78, .470, .500, "Accent", .008)
    y = c.t(1.98)
    box("Wing_Top", (0, y + .165, 1.97), (1.40, .030, .21), "Body", .010, -6)
    both(lambda n, s: box("Wing_Leg_" + n, (s * .62, y + .075, 1.97), (.045, .17, .15), "Body", .010, -6))
    c.pipes([.47], .048)


def alpen_4s(c):
    c.common(skirt="Body")
    c.lid("Hood", .70, -1.93, -.88, x1=.74)
    for x in (.16, .48):
        c.on_top("HoodTop_Slot%d" % (x * 100), x, -1.72, .22, .05, .006, mirror=True)
    c.on_top("HoodTop_Vent", 0, -1.06, .62, .24, .006)
    for i in range(4):
        c.on_top("HoodTop_Rib%d" % i, 0, -1.14 + .055 * i, .58, .018, .018, "Body", .003)
    c.lid("Boot", .70, 1.42, 1.96, x1=.69)
    c.face("Grille", 0, .385, .565, .715, "Dark", .006, n=3)
    for y in (.60, .64, .68):
        c.face("GrilleBar%d" % (y * 1000), 0, .38, y - .004, y + .004, "Steel", .011, n=2)
    c.face("HeadBed", .395, .835, .565, .720, "Dark", .004, n=3)
    c.face("HeadIn", .410, .585, .580, .705, "Headlight", .012, n=2); c.face("HeadOut", .600, .775, .580, .705, "Headlight", .012, n=2); c.face("Amber", .785, .830, .580, .705, "Amber", .012, n=1)
    c.bumper("BumpF", True, .26, .515, .060, "Body"); c.bumper("BumpR", False, .28, .515, .055, "Body")
    c.face("BumpF_Mouth", 0, .58, .300, .400, "Dark", .064, n=3); c.face("BumpF_Trim", 0, .62, .455, .490, "Dark", .064, n=4); c.face("BumpR_Trim", 0, .62, .455, .490, "Dark", .059, False, n=4)
    c.plate(True, .435, .066); c.plate(False, .635, .012)
    c.face("TailBand", 0, .40, .560, .740, "Dark", .004, False, n=2)
    c.face("Tail", .41, .825, .560, .740, "Taillight", .008, False, n=4); c.face("TailAmber", .66, .825, .700, .740, "Amber", .014, False, n=2)
    c.strip_side("Stripe", -.76, .56, .520, .550, "Accent", .008)
    c.on_top("Wing_Lip", 0, 1.93, 1.36, .15, .045, "Dark", .014)
    c.pipes([-.44, .44], .040)


def monza_b4(c):
    c.common(skirt="Dark")
    c.lid("Hood", .44, -1.74, -1.10, x1=.60)
    c.on_top("HoodTop_Vent", .24, -1.30, .28, .15, .006, mirror=True)
    for i in range(3):
        c.on_top("HoodTop_Rib%d" % i, .24, -1.345 + .05 * i, .28, .016, .016, "Body", .003, mirror=True)
    c.face("Grille", 0, .40, .345, .440, "Dark", .004, n=3)
    c.face("HeadBed", .47, .795, .415, .530, "Dark", .003, n=3)
    c.round("Head", .580, .470, .050, out=.006, rim=None); c.round("HeadOut", .700, .470, .050, out=.006, rim=None)
    c.bumper("BumpF", True, .20, .325, .040, "Body", .5); c.bumper("BumpR", False, .26, .44, .045, "Dark", .5)
    c.face("BumpF_Mouth", 0, .55, .225, .290, "Dark", .044, n=3); c.face("BumpF_Amber", .62, .74, .235, .285, "Amber", .040, n=1)
    c.plate(True, .385, .008); c.plate(False, .500, .004)
    c.face("TailBand", 0, .80, .560, .715, "Dark", .004, False, n=4)
    c.round("TailIn", .475, .638, .062, "Taillight", .006, False, None); c.round("Tail", .650, .638, .062, "Taillight", .006, False, None)
    for i in range(4):  # engine cover
        z = 1.44 + i * .115
        c.on_top("Louver_%d" % i, 0, z, .92, .065, .016, "Dark", .005)
    zi = c.zr - c.arch - .17
    both(lambda n, s: box("Intake_" + n, (s * (c.side_x(zi, .62) + .002), .62, zi), (.03, .15, .20), "Dark", .008))
    both(lambda n, s: box("IntakeLip_" + n, (s * (c.side_x(zi, .62) + .014), .62, zi + .11), (.05, .19, .05), "Body", .012, 0, s * 20))
    c.strip_side("Stripe", -.76, .48, .400, .430, "Accent", .008)
    c.lip(1.99, .74, .050, "Body", -20, .14)
    c.pipes([-.36, -.27, .27, .36], .034, .30)


def meteora_hf(c):
    c.common(skirt="Body", handles=False)
    c.lid("Hood", .42, -1.66, -1.02, x1=.52)
    for i in range(3):
        c.on_top("HoodTop_Rib%d" % i, .22, -1.36 + .07 * i, .22, .035, .006, mirror=True)
    c.face("Grille", 0, .46, .365, .425, "Dark", .004, n=3)
    c.face("HeadBed", .44, .70, .455, .535, "Dark", .003, n=3); c.face("Head", .455, .685, .465, .525, "Headlight", .008, n=3)
    c.bumper("BumpF", True, .22, .345, .030, "Body", .5); c.bumper("BumpR", False, .28, .40, .030, "Dark", .5)
    c.face("BumpF_Mouth", 0, .40, .245, .310, "Dark", .034, n=3); c.face("Amber", .60, .70, .385, .425, "Amber", .006, n=1)
    c.plate(True, .385, .012); c.plate(False, .480, .004)
    c.round("TailIn", .46, .640, .065, "Taillight", .006, False); c.round("Tail", .635, .640, .065, "Taillight", .006, False)
    c.face("TailBand", 0, .36, .580, .700, "Dark", .004, False, n=2)
    for i in range(6):  # slats over the engine
        c.on_top("Louver_%d" % i, 0, 1.02 + i * .105, .80 - i * .012, .060, .018, "Dark", .005)
    zi = c.zr - c.arch - .15
    both(lambda n, s: box("Intake_" + n, (s * (c.side_x(zi, .64) + .002), .64, zi), (.03, .13, .17), "Dark", .008))
    c.strip_side("Stripe", -.64, .52, .400, .430, "Accent", .008)
    box("RoofTop_Edge", (0, c.cab[4] - .010, c.cab[2] + .05), (.96, .030, .11), "Body", .010, -10)
    c.on_top("Wing_Lip", 0, 1.77, 1.36, .17, .050, "Body", .016)
    c.pipes([-.22, -.14, .14, .22], .030)


def bavaro_m(c):
    c.common(skirt="Body")
    c.lid("Hood", .66, -2.00, -.86, x1=.70)
    c.lid("Boot", .66, 1.44, 2.06, x1=.64)
    c.face("Grille", .16, .76, .600, .735, "Dark", .004, n=3); c.face("GrilleMid", 0, .145, .590, .745, "Steel", .010, n=1); c.face("GrilleHole", .018, .128, .605, .730, "Dark", .016, n=1)
    c.round("HeadIn", .410, .668, .058, rim="Steel", out=.010); c.round("HeadOut", .605, .668, .062, rim="Steel", out=.010)
    c.bumper("BumpF", True, .22, .535, .055, "Body"); c.bumper("BumpR", False, .26, .535, .055, "Body")
    c.face("BumpF_Mouth", 0, .46, .270, .380, "Dark", .060, n=3); c.face("BumpF_Amber", .56, .72, .440, .490, "Amber", .058, n=1)
    c.face("BumpF_Trim", 0, .50, .505, .530, "Dark", .059, n=3)
    c.plate(True, .450, .060); c.plate(False, .655, .012)
    c.face("TailBand", 0, .33, .590, .745, "Body", .006, False, n=2); c.face("Tail", .34, .76, .600, .745, "Taillight", .008, False, n=3); c.face("TailAmber", .60, .76, .700, .745, "Amber", .014, False, n=1)
    c.strip_side("Stripe", -.78, .74, .500, .525, "Accent", .008); c.strip_side("Mould", -.78, .74, .430, .470, "Dark", .008)
    y = c.t(2.0)
    box("Wing_Top", (0, y + .105, 2.02), (1.34, .026, .20), "Body", .010, -6)
    both(lambda n, s: box("Wing_End_" + n, (s * .655, y + .055, 2.00), (.030, .10, .18), "Body", .008))
    c.pipes([-.50, -.42], .030)


def hayate_evo(c):
    c.common(skirt="Body")
    c.lid("Hood", .68, -2.00, -.92, x1=.74)
    c.on_top("HoodTop_Vent", -.05, -1.36, .44, .22, .008)
    for i in range(3):
        c.on_top("HoodTop_Rib%d" % i, -.05, -1.43 + .065 * i, .42, .020, .020, "Body", .003)
    c.on_top("HoodTop_Duct", .47, -1.30, .15, .22, .030, "Body", .012); c.on_top("HoodTop_DuctIn", .47, -1.415, .12, .015, .022, "Dark", .003, lift=.006)
    c.lid("Boot", .68, 1.48, 2.03, x1=.66)
    c.face("Grille", 0, .32, .575, .655, "Dark", .004, n=2)
    c.face("Head", .34, .765, .555, .672, "Headlight", .006, n=4, slant=.022); c.face("HeadEye", .44, .56, .580, .655, "Dark", .010, n=1, slant=.005); c.face("Amber", .775, .825, .590, .680, "Amber", .006, n=1)
    c.bumper("BumpF", True, .20, .515, .060, "Body", .5); c.bumper("BumpR", False, .24, .54, .050, "Body", .5)
    c.face("BumpF_Mouth", 0, .50, .250, .435, "Dark", .064, n=3); c.face("BumpF_Mesh", 0, .44, .275, .345, "Steel", .067, n=3); c.round("BumpF_Fog", .665, .345, .072, "Headlight", .052)
    c.plate(True, .480, .062); c.plate(False, .650, .004)
    c.face("Tail", .42, .800, .615, .765, "Taillight", .008, False, n=3); c.face("TailAmber", .42, .56, .615, .655, "Amber", .014, False, n=1)
    c.strip_side("Stripe", -.80, .76, .480, .510, "Accent", .008)
    y = c.t(1.96)
    box("Wing_Top", (0, y + .200, 1.97), (1.46, .030, .20), "Body", .010, -8)
    both(lambda n, s: box("Wing_Leg_" + n, (s * .700, y + .095, 1.96), (.035, .21, .19), "Body", .010, -8)); box("Wing_Mid", (0, y + .095, 1.97), (.05, .19, .12), "Body", .010, -8)
    c.pipes([.50], .055)


def zuffen_rs(c):
    c.common(skirt="Body")
    c.lid("Hood", .44, -1.88, -.88, x1=.58)
    c.on_top("HoodTop_Slit", 0, -.93, .46, .035, .008)
    c.lid("Boot", .52, 1.72, 2.02, x1=.44, round_=.03)
    for i in range(4):
        c.on_top("Louver_%d" % i, 0, 1.765 + i * .05, .60, .022, .016, "Dark", .003)
    c.round("Head", .610, .600, .088, rim="Body", out=.006)
    c.bumper("BumpF", True, .24, .500, .045, "Body", .5); c.bumper("BumpR", False, .27, .50, .045, "Body", .5)
    c.face("BumpF_Mouth", 0, .48, .285, .365, "Dark", .050, n=3); c.face("BumpF_Amber", .54, .70, .420, .470, "Amber", .048, n=2)
    c.face("BumpF_Trim", 0, .50, .485, .505, "Dark", .050, n=3)
    c.plate(True, .430, .050); c.plate(False, .415, .050)
    c.face("Tail", 0, .735, .520, .610, "Taillight", .008, False, n=5); c.face("TailAmber", .56, .735, .520, .610, "Amber", .014, False, n=1)
    c.strip_side("Stripe", -.60, .66, .360, .395, "Accent", .008)
    z = 1.97; y = c.t(z)
    box("Wing_Duck", (0, y + .075, z), (1.16, .045, .30), "Body", .014, -16); box("Wing_Edge", (0, y + .120, z + .150), (1.17, .022, .05), "Dark", .006, -16)
    both(lambda n, s: box("Wing_Side_" + n, (s * .555, y + .030, z - .02), (.05, .12, .24), "Body", .012, -12))
    c.pipes([.50], .050)


def firth_rs2(c):
    c.common(skirt="Body")
    c.lid("Hood", .48, -1.78, -1.20, x1=.58)
    c.on_top("HoodTop_Vent", .22, -1.40, .28, .17, .008, mirror=True)
    for i in range(3):
        c.on_top("HoodTop_Rib%d" % i, .22, -1.45 + .05 * i, .28, .016, .018, "Body", .003, mirror=True)
    c.face("HeadBed", .36, .760, .480, .610, "Dark", .003, n=3); c.face("Head", .375, .610, .492, .598, "Headlight", .009, n=3); c.face("Amber", .625, .745, .492, .598, "Amber", .009, n=2)
    c.face("Grille", 0, .34, .500, .560, "Dark", .004, n=2)
    c.bumper("BumpF", True, .21, .440, .040, "Body", .5); c.bumper("BumpR", False, .26, .47, .040, "Body", .5)
    c.face("BumpF_Mouth", 0, .42, .245, .345, "Dark", .044, n=3); c.round("BumpF_Fog", .545, .310, .062, "Headlight", .036)
    c.plate(True, .400, .042); c.plate(False, .560, .004)
    c.face("TailIn", .40, .56, .570, .710, "Taillight", .008, False, n=1); c.face("Tail", .575, .760, .570, .710, "Taillight", .008, False, n=2); c.face("TailAmber", .575, .760, .670, .710, "Amber", .014, False, n=2)
    top, rr, wt = c.cab[4], c.cab[2], c.cab[6]
    box("RoofTop_Scoop", (0, top + .045, rr - .18), (.62, .11, .42), "Body", .030, 2); box("RoofTop_Mouth", (0, top + .050, rr - .392), (.50, .060, .02), "Dark", .004)
    for i in range(3):
        c.on_top("Louver_%d" % i, 0, 1.40 + i * .11, .84, .060, .016, "Dark", .005)
    zi = c.zr - c.arch - .16
    both(lambda n, s: box("Intake_" + n, (s * (c.side_x(zi, .66) + .002), .66, zi), (.03, .16, .18), "Dark", .008)); both(lambda n, s: box("IntakeLip_" + n, (s * (c.side_x(zi, .66) + .014), .66, zi + .10), (.05, .20, .05), "Body", .012, 0, s * 20))
    c.strip_side("Stripe", -.78, .50, .400, .430, "Accent", .008)
    c.on_top("Wing_Lip", 0, 1.90, 1.26, .17, .055, "Body", .016)
    c.pipes([-.34, .34], .046)


def pixie_13(c):
    c.common(skirt="Steel")
    c.lid("Hood", .50, -1.47, -.82, x1=.56)
    c.face("Grille", 0, .36, .535, .690, "Dark", .004, n=3)
    for y in (.565, .600, .635, .668):
        c.face("GrilleBar%d" % (y * 1000), 0, .35, y - .005, y + .005, "Steel", .010, n=2)
    c.face("GrilleTop", 0, .37, .692, .710, "Steel", .012, n=3); c.face("GrilleLow", 0, .35, .515, .533, "Steel", .012, n=3)
    c.round("Head", .505, .640, .092, rim="Steel", out=.012); c.round("Amber", .515, .490, .034, "Amber", .010, rim="Steel")
    c.bumper("BumpF", True, .345, .420, .045, "Steel", .22); c.bumper("BumpR", False, .345, .420, .045, "Steel", .22)
    c.plate(True, .382, .046); c.plate(False, .600, .004)
    c.face("Tail", .530, .635, .520, .660, "Taillight", .008, False, n=1); c.face("TailAmber", .530, .635, .660, .715, "Amber", .008, False, n=1)
    c.face("HatchGap", 0, .470, .490, .498, "Dark", .003, False, n=3)
    c.strip_side("Stripe", -.66, .66, .430, .455, "Accent", .008)
    c.pipes([-.05, .05], .026)


def falke_gt(c):
    c.common(mirrors="Dark", skirt="Dark")
    c.lid("Hood", .66, -1.85, -.90, x1=.71)
    c.face("Grille", 0, .735, .575, .735, "Dark", .004, n=4)
    c.face("GrilleFrameTop", 0, .735, .735, .748, "Taillight", .010, n=4); c.face("GrilleFrameLow", 0, .735, .562, .575, "Taillight", .010, n=4)  # the red line of the sporty one
    for y in (.615, .655, .695):
        c.face("GrilleBar%d" % (y * 1000), 0, .30, y - .004, y + .004, "Steel", .009, n=2)
    c.round("HeadIn", .385, .655, .056, rim="Steel", out=.010); c.round("HeadOut", .595, .655, .080, rim="Steel", out=.010)
    c.bumper("BumpF", True, .27, .530, .055, "Dark"); c.bumper("BumpR", False, .29, .530, .055, "Dark")
    c.face("BumpF_Line", 0, .62, .478, .490, "Taillight", .060, n=4); c.face("BumpR_Line", 0, .62, .478, .490, "Taillight", .060, False, n=4)
    c.face("BumpF_Amber", .52, .66, .405, .450, "Amber", .060, n=1); c.face("BumpF_Mouth", 0, .44, .300, .375, "Steel", .057, n=3)
    c.plate(True, .435, .060); c.plate(False, .640, .004)
    c.face("Tail", .46, .745, .565, .735, "Taillight", .008, False, n=3); c.face("TailAmber", .60, .745, .675, .735, "Amber", .014, False, n=1)
    c.strip_side("Stripe", -.80, .76, .505, .525, "Accent", .008); c.strip_side("Mould", -.80, .76, .430, .490, "Dark", .010)
    top, rr, wt = c.cab[4], c.cab[2], c.cab[6]
    box("Wing_Roof", (0, top - .030, rr + .050), (wt * 1.72, .024, .13), "Dark", .008, 12)
    c.pipes([-.46, -.38], .028)


def lyonne(c):
    c.common(skirt="Body")
    c.lid("Hood", .50, -1.74, -1.02, x1=.68)
    c.on_top("HoodTop_Vent", .24, -1.28, .22, .13, .006, mirror=True)
    c.face("Head", .375, .720, .545, .655, "Headlight", .006, n=4, slant=.045); c.face("HeadEye", .47, .57, .580, .650, "Steel", .011, n=1, slant=.010); c.face("Amber", .665, .735, .605, .700, "Amber", .012, n=1)
    c.face("Badge", 0, .045, .565, .640, "Steel", .008, n=1)
    c.bumper("BumpF", True, .21, .515, .045, "Body", .5); c.bumper("BumpR", False, .25, .530, .045, "Body", .5)
    c.face("BumpF_Mouth", 0, .50, .285, .420, "Dark", .050, n=4); c.face("BumpF_Bar", 0, .48, .345, .357, "Steel", .056, n=4); c.round("BumpF_Fog", .630, .340, .058, "Headlight", .040)
    c.plate(True, .462, .048); c.plate(False, .430, .048)
    c.face("Tail", .530, .760, .600, .800, "Taillight", .008, False, n=2, slant=.012); c.face("TailAmber", .530, .760, .600, .645, "Amber", .014, False, n=2, slant=.012)
    c.strip_side("Stripe", -.78, .74, .455, .485, "Accent", .008)
    top, rr, wt = c.cab[4], c.cab[2], c.cab[6]
    box("Wing_Roof", (0, top - .012, rr + .075), (wt * 1.76, .028, .21), "Body", .010, 5)
    c.pipes([.44], .046)


def torino_37(c):
    c.common(skirt="Body")
    c.lid("Hood", .46, -1.72, -1.04, x1=.58)
    c.on_top("HoodTop_Vent", 0, -1.40, .60, .16, .006)
    for i in range(3):
        c.on_top("HoodTop_Rib%d" % i, 0, -1.445 + .05 * i, .58, .016, .016, "Body", .003)
    c.face("Grille", 0, .115, .390, .520, "Dark", .006, n=1); c.face("GrilleFrame", .100, .118, .390, .525, "Steel", .012, n=1); c.face("GrilleTop", 0, .118, .518, .530, "Steel", .012, n=1)
    c.face("HeadBed", .135, .700, .405, .525, "Dark", .003, n=4)
    c.round("HeadIn", .430, .466, .050, out=.006, rim=None); c.round("Head", .585, .466, .056, out=.006, rim=None)
    c.bumper("BumpF", True, .20, .350, .040, "Body", .5); c.bumper("BumpR", False, .25, .430, .040, "Dark", .5)
    c.face("BumpF_Mouth", 0, .50, .230, .305, "Dark", .044, n=3); c.face("BumpF_Amber", .58, .70, .255, .300, "Amber", .040, n=1)
    c.plate(True, .345, .046); c.plate(False, .500, .004)
    c.face("TailBand", 0, .79, .560, .700, "Dark", .004, False, n=4)
    c.round("TailIn", .480, .630, .058, "Taillight", .006, False, None); c.round("Tail", .640, .630, .058, "Taillight", .006, False, None)
    top, rf, rr = c.cab[4], c.cab[1], c.cab[2]
    both(lambda n, s: box("RoofTop_Dome_" + n, (s * .25, top + .006, (rf + rr) / 2), (.38, .035, rr - rf - .12), "Body", .016))  # two domes for the helmets
    for i in range(5):  # engine cover
        c.on_top("Louver_%d" % i, 0, 1.12 + i * .12, .86, .070, .016, "Dark", .005)
    zi = c.zr - c.arch - .16
    both(lambda n, s: box("Intake_" + n, (s * (c.side_x(zi, .64) + .002), .64, zi), (.03, .17, .17), "Dark", .008)); both(lambda n, s: box("IntakeLip_" + n, (s * (c.side_x(zi, .64) + .014), .64, zi + .10), (.05, .21, .05), "Body", .012, 0, s * 20))
    c.strip_side("Stripe", -.70, .50, .390, .425, "Accent", .008)
    c.lip(1.89, .72, .050, "Body", -20, .15)
    c.pipes([-.12, .12], .044)


def lyonne_t(c):
    c.common(mirrors="Dark", skirt="Dark")
    c.lid("Hood", .60, -1.76, -.98, x1=.70)
    c.on_top("HoodTop_Vent", 0, -1.44, .78, .17, .006)
    for i in range(3):
        c.on_top("HoodTop_Rib%d" % i, 0, -1.49 + .05 * i, .76, .016, .016, "Body", .003)
    c.face("Grille", 0, .385, .560, .690, "Dark", .004, n=3)
    for y in (.590, .625, .660):
        c.face("GrilleBar%d" % (y * 1000), 0, .38, y - .008, y + .008, "Body", .012, n=3)
    c.face("HeadBed", .395, .745, .555, .700, "Dark", .003, n=3); c.face("Head", .405, .640, .567, .688, "Headlight", .010, n=2); c.face("Amber", .650, .738, .567, .688, "Amber", .010, n=1)
    c.bumper("BumpF", True, .22, .505, .055, "Body"); c.bumper("BumpR", False, .27, .505, .055, "Body")
    c.face("BumpF_Trim", 0, .66, .440, .485, "Dark", .059, n=4); c.face("BumpR_Trim", 0, .66, .440, .485, "Dark", .059, False, n=4)
    c.face("BumpF_Mouth", 0, .40, .265, .365, "Dark", .060, n=3); c.round("BumpF_Fog", .570, .320, .060, "Headlight", .050)
    c.plate(True, .405, .060); c.plate(False, .620, .004)
    c.face("TailBand", .31, .44, .560, .735, "Dark", .004, False, n=1); c.face("Tail", .45, .770, .560, .735, "Taillight", .008, False, n=3); c.face("TailAmber", .45, .770, .690, .735, "Amber", .014, False, n=2)
    zi = c.zr - c.arch - .13
    both(lambda n, s: box("Intake_" + n, (s * (c.side_x(zi, .70) + .002), .70, zi), (.03, .15, .20), "Dark", .008)); both(lambda n, s: box("IntakeLip_" + n, (s * (c.side_x(zi, .70) + .014), .70, zi + .11), (.05, .19, .05), "Body", .012, 0, s * 20))
    c.strip_side("Stripe", -.76, .46, .500, .530, "Accent", .008)
    top, rr, wt = c.cab[4], c.cab[2], c.cab[6]
    box("Wing_Roof", (0, top - .022, rr + .060), (wt * 1.76, .028, .17), "Dark", .010, 8)
    c.pipes([.34, .44], .034)


def wheel():
    """alloy wheel with flat spokes, looks the same from both sides"""
    r, w = TYRE_R, TYRE_W
    prof = [(.262, -w * .86), (.300, -w), (.345, -w * .93), (r, -w * .70), (r, w * .70), (.345, w * .93), (.300, w), (.262, w * .86)]
    bm = bmesh.new(); n = 30
    rows = [[(x, math.cos(math.tau * i / n) * q, math.sin(math.tau * i / n) * q) for q, x in prof] for i in range(n + 1)]
    grid(bm, rows, closed=True); finish("Tire", bm, ["Tire"], 40)
    bm = bmesh.new()
    prof = [(.262, -w * .86), (.236, -w * .82), (.226, -w * .45), (.226, w * .45), (.236, w * .82), (.262, w * .86)]
    rows = [[(x, math.cos(math.tau * i / n) * q, math.sin(math.tau * i / n) * q) for q, x in prof] for i in range(n + 1)]
    grid(bm, rows); finish("Rim_Dish", bm, ["Accent"], 40)
    tube("Rim_Back", (0, 0, 0), .228, w * .7, "Dark", 24, None, "x")
    for i in range(7):
        a = math.tau * i / 7; ca, sa = math.cos(a), math.sin(a); rows = []
        for q, h, x in ((.045, .040, w * .66), (.15, .026, w * .74), (.240, .034, w * .78)):
            rows.append([(k * x, ca * q - sa * t * h, sa * q + ca * t * h) for k, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        solid("Spoke%d" % i, rows, "Accent")
    tube("Hub", (0, 0, 0), .062, w * 1.50, "Accent", 14, None, "x"); tube("HubCap", (0, 0, 0), .032, w * 1.60, "Dark", 10, None, "x")


def dims(c):
    cowl, rf, rr, rb, top, wb, wt = c.cab
    h0 = c.__dict__.get("hood", (c.nose + .18, cowl - .14)); z = c.top[-2][0]
    r = lambda v: round(v, 3)
    return dict(hw=r(c.hw), nose=r(c.nose), tail=r(c.tail), bump=r(-c.nose + .05), bumpr=r(c.tail + .05), bw=r(c.w(c.nose + .1)), hood=[r(h0[0]), r(c.t(h0[0]) + .02), r(h0[1]), r(c.t(h0[1]) + .02)],
        roof=[r(rf), r(rr), r(top), r(wt)], deck=[r(c.t(z) + .02), r(z), r(c.w(z) - .10)], arch=[c.zf, c.zr], wheel=[r(c.wx), c.ws], lamp=c.lamp, back=c.back, hatch=c.__dict__.get("hatch", False), pipes=c.pipe, boot=[r(rb + .10), r(c.tail - .06)] if c.__dict__.get("lid_rear", True) else [], doors=[c.doors[0], c.doors[-1]])


EXTRA = {  # lamp, back: where the lights glow at night [x, y]; pipe: ends of the exhaust
    "firth_mk2": dict(lamp=[.565, .622], back=[.58, .62], pipe=[[-.46, .235]]),
    "valenza_hf": dict(lamp=[.55, .64], back=[.62, .65], pipe=[[.42, .235], [.50, .235]], hatch=True, lid_rear=False),
    "sapporo_b22": dict(lamp=[.55, .60], back=[.62, .66], pipe=[[.47, .235]]),
    "alpen_4s": dict(lamp=[.60, .64], back=[.62, .65], pipe=[[-.44, .235], [.44, .235]]),
    "monza_b4": dict(lid_rear=False, lamp=[.64, .47], back=[.56, .64], pipe=[[-.31, .30], [.31, .30]]),
    "meteora_hf": dict(lid_rear=False, lamp=[.57, .495], back=[.55, .64], pipe=[[-.18, .235], [.18, .235]]),
    "bavaro_m": dict(lamp=[.52, .668], back=[.55, .67], pipe=[[-.50, .235], [-.42, .235]]),
    "hayate_evo": dict(lamp=[.56, .62], back=[.60, .69], pipe=[[.50, .235]]),
    "zuffen_rs": dict(lid_rear=False, lamp=[.61, .60], back=[.50, .565], pipe=[[.50, .235]]),
    "firth_rs2": dict(lid_rear=False, lamp=[.50, .545], back=[.58, .64], pipe=[[-.34, .235], [.34, .235]]),
    "pixie_13": dict(lid_rear=False, lamp=[.505, .64], back=[.58, .59], pipe=[[-.05, .235], [.05, .235]], hatch=True),
    "falke_gt": dict(lid_rear=False, lamp=[.50, .655], back=[.60, .65], pipe=[[-.46, .235], [-.38, .235]], hatch=True),
    "lyonne": dict(lid_rear=False, lamp=[.55, .62], back=[.64, .70], pipe=[[.44, .235]], hatch=True),
    "torino_37": dict(lid_rear=False, lamp=[.51, .466], back=[.56, .63], pipe=[[-.12, .235], [.12, .235]]),
    "lyonne_t": dict(lid_rear=False, lamp=[.52, .628], back=[.61, .65], pipe=[[.34, .235], [.44, .235]], hatch=True),
}


def save(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath="assets/models/car_%s.glb" % name, export_format="GLB", export_yup=True, export_apply=True, export_texcoords=False, export_cameras=False, export_lights=False, export_animations=False)
    print("CAR", name, "verts", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"))


def gd(v):
    if isinstance(v, dict): return "{ " + ", ".join('"%s": %s' % (k, gd(x)) for k, x in v.items()) + " }"
    if isinstance(v, (list, tuple)): return "[" + ", ".join(gd(x) for x in v) + "]"
    return ("true" if v else "false") if isinstance(v, bool) else repr(v)


def main():
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    measures = {}
    for name, c in CARS.items():
        car = Car({**c, **EXTRA[name]}); measures[name] = dims(car)
        if only and name not in only: continue
        reset(); globals()[name](car); car.spare_parts(); save(name)
    if not only or "wheel" in only:
        reset(); wheel(); save("wheel")
    with open("scripts/car_dims.gd", "w", encoding="utf8", newline="\n") as f:
        f.write('''class_name CarDims
extends RefCounted

## Measures of the car models in metres, written by tools/make_cars.py: do not edit.
## hw: half width of the body, nose/tail: its ends, bump/bumpr: front of the front bumper, back of the rear one, bw: their half width,
## hood: [z, y, z, y], roof: [z front, z rear, y, half width], deck: [y, z end, half width], arch: wheel centres, wheel: [x, scale],
## lamp/back: lights [x, y], hatch: spoilers sit on the roof, pipes: ends of the exhaust [x, y], boot: [z, z] of the lid, doors: first and last gap
const ALL := {
''')
        for k, v in measures.items():
            f.write('\t"%s": %s,\n' % (k, gd(v)))
        f.write("}\n")


main()
