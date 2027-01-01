"""Rebuilds the bodies of the cars in assets/models: hull with real wheel arches, fenders, pillars, door gaps.
All other parts stay as they are in the GLB, and so do the names (scripts/car_parts.gd needs them).
Usage from the project folder: blender --background --factory-startup --python tools/rework_cars.py -- <folder with the original GLBs>
The originals are the files of git commit 1d437a1. Coordinates below are those of the game: x right, y up, z back.
"""
import bpy, math, sys
from mathutils import Vector, Matrix

SRC = sys.argv[sys.argv.index("--") + 1]
TYRE_R, TYRE_W, GAP = 0.36, 0.16, 0.045
# hw: half width, prof: [z, height of the hull] from the nose to the tail, wheels: [z front, z rear, x, scale], sq: 2 round fenders .. 5 boxy
# doors: z of the gaps, pillars: z share of the middle pillars, fat: width of the rear pillar
CARS = {
    "escort": dict(p="E_", hw=.78, low=.29, prof=[(-1.87, .74), (-1.80, .83), (1.80, .83), (1.87, .74)], wheels=(-1.18, 1.16, .80, .94), sq=2.0, doors=(-.52, .50), pillars=(.50,), fat=.13, lip=.085),
    "delta_hf": dict(p="D_", hw=.88, low=.28, prof=[(-1.86, .75), (-1.79, .84), (1.80, .84), (1.86, .76)], wheels=(-1.14, 1.08, .88, .98), sq=3.0, doors=(-.52, .18, .62), pillars=(.38, .72), fat=.17, lip=.085),
    "impreza": dict(p="I_", hw=.91, low=.29, prof=[(-2.02, .72), (-1.94, .83), (1.95, .83), (2.02, .75)], wheels=(-1.22, 1.20, .90, 1.0), sq=2.3, doors=(-.52, .22, .72), pillars=(.46, .82), fat=.12, lip=.075),
    "quattro": dict(p="Q_", hw=.96, low=.28, prof=[(-1.87, .75), (-1.79, .84), (1.80, .84), (1.87, .76)], wheels=(-1.00, 1.00, .96, 1.02), sq=4.5, doors=(-.46, .48), pillars=(.52,), fat=.16, lip=.075),
    "body": dict(p="", hw=.88, low=.28, prof=[(-1.89, .50), (-1.80, .54), (-1.50, .65), (-.80, .74), (-.60, .76), (-.40, .77), (1.60, .77), (1.78, .69), (1.87, .64)], wheels=(-1.15, 1.10, .96, 1.0), sq=2.4, doors=(-.50, .40), pillars=(.44,), fat=.10, lip=.07),
}


def B(v): return Vector((v[0], -v[2], v[1]))  # game -> Blender
def G(v): return Vector((v[0], v[2], -v[1]))


def mat(name):
    for m in bpy.data.materials:
        if name in m.name:
            return m
    raise KeyError(name)


def obj(name, verts, faces, mats, idx=None, bevel=0.0):
    me = bpy.data.meshes.new(name)
    me.from_pydata([B(v) for v in verts], [], faces)
    for m in mats:
        me.materials.append(mat(m))
    if idx:
        for p, i in zip(me.polygons, idx):
            p.material_index = i
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.selected_objects:
        x.select_set(False)
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    if bevel:
        add_bevel(o, bevel)
    return o


def apply(o, mod):
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)


def add_bevel(o, w):
    m = o.modifiers.new("b", "BEVEL"); m.width = w; m.segments = 1; m.limit_method = "ANGLE"; m.angle_limit = math.radians(35)
    apply(o, m)


def loft(name, sections, mats, bevel=0.0):
    n = len(sections[0]); verts = [v for s in sections for v in s]; faces = []
    for a in range(len(sections) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append((a * n + i, a * n + j, (a + 1) * n + j, (a + 1) * n + i))
    faces += [tuple(range(n)), tuple(range((len(sections) - 1) * n, len(sections) * n))]
    return obj(name, verts, faces, mats, bevel=bevel)


def box(name, c, s, m, bevel=0.0, turn=0.0):
    v = [(x * s[0] / 2, y * s[1] / 2, z * s[2] / 2) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    r = Matrix.Rotation(turn, 3, "X")
    v = [tuple(r @ Vector(q) + Vector(c)) for q in v]
    return obj(name, v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], [m], bevel=bevel)


def hull(c):
    hw, low = c["hw"], c["low"]
    sections = []
    for z, top in c["prof"]:
        w = hw - (.045 if z in (c["prof"][0][0], c["prof"][-1][0]) else 0.0)
        half = [(w - .05, low), (w, low + .09), (w, top - .085), (w - .05, top)]
        sections.append([(x, y, z) for x, y in half] + [(-x, y, z) for x, y in reversed(half)])
    o = loft("Body_Hull" if not c["p"] else c["p"] + "Hull", sections, ["Mat_Body", "Mat_Dark"], .012)
    zf, zr, wx, sc = c["wheels"]
    for z in (zf, zr):
        for s in (-1, 1):
            r = arch_r(sc); n = 28
            ring = [(y, x) for y, x in ((math.cos(math.tau * i / n) * r + .35 * sc, math.sin(math.tau * i / n) * r + z) for i in range(n))]
            cut = loft("cut", [[(s * (hw - .36), y, q) for y, q in ring], [(s * (hw + .3), y, q) for y, q in ring]], ["Mat_Dark"])
            m = o.modifiers.new("cut", "BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"; m.solver = "EXACT"
            m.material_mode = "TRANSFER"
            apply(o, m); bpy.data.objects.remove(cut)
    return o


def arch_r(sc): return TYRE_R * sc + GAP


def fender(c, z, front, s):
    zf, zr, wx, sc = c["wheels"]
    ri, cy = arch_r(sc), .35 * sc
    x0, x1, x2 = c["hw"] - .35, c["hw"] - .005, wx + TYRE_W * sc + .012
    lip, n, sq = c["lip"], 26, c["sq"]
    a0, a1 = math.radians(-16), math.radians(196)
    verts, faces, idx = [], [], []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        ca, sa = math.cos(a), math.sin(a)
        k = (abs(ca) ** sq + abs(sa) ** sq) ** (-1.0 / sq) if sa > 0 else 1.0 / max(abs(ca), .9) if sq > 3 else 1.0
        up = min(1.0, 1.0)
        ro = ri + lip
        outer = ri + (ro * (1.0 + (k - 1.0) * .62) - ri)
        top = ri + (outer - ri) * .55
        pts = [(x0, ri), (x2 - .012, ri), (x2, ri + .012), (x2, top), (x2 - .05, outer), (x1, outer + .035 * up), (x0, outer)]
        verts += [(s * x, cy + sa * r, z + ca * r) for x, r in pts]
    m = len(pts)
    for i in range(n):
        for j in range(m):
            k = (j + 1) % m
            faces.append((i * m + j, i * m + k, (i + 1) * m + k, (i + 1) * m + j)); idx.append(1 if j == 0 else 0)
    faces += [tuple(range(m)), tuple(range(n * m, (n + 1) * m))]; idx += [0, 0]
    name = {"E_": "FlareX_%d", "D_": "FlareX_%d", "I_": "FlareX_%d", "Q_": "BoxX_%d", "": "Fender_X_%d"}[c["p"]]
    obj(c["p"] + name.replace("X", "F" if front else "R") % s, verts, faces, ["Mat_Body", "Mat_Dark"], idx)


def bar(name, a, b, wide, out, m, side):
    """Flat strip from a to b lying on the glass; side: direction that `wide` runs in, out: direction away from the glass"""
    a, b, out, side = Vector(a), Vector(b), Vector(out).normalized(), Vector(side).normalized()
    v = []
    for p in (a, b):
        for sx, so in ((-.5, -.012), (.5, -.012), (.5, .014), (-.5, .014)):
            v.append(tuple(p + side * wide * sx + out * so))
    return obj(name, v, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], [m])


def cabin(c):
    glass = next(o for o in bpy.data.objects if o.name.endswith("Glass"))
    V = [G(glass.matrix_world @ v.co) for v in glass.data.vertices]
    lo, hi = min(v.y for v in V), max(v.y for v in V)
    def ring(y):
        r = [v for v in V if abs(v.y - y) < .03]
        return max(v.x for v in r), min(v.z for v in r), max(v.z for v in r)
    (xb, fb, rb), (xt, ft, rt) = ring(lo), ring(hi)
    P = c["p"]
    for s in (-1, 1):
        n_side = Vector((s * (hi - lo), xb - xt, 0))
        for nm, zb, zt, w in [("PillarA", fb, ft, .075), ("PillarC", rb, rt, c["fat"])] + [("PillarB%d" % i, fb + (rb - fb) * t, ft + (rt - ft) * t, .06) for i, t in enumerate(c["pillars"])]:
            shift = (w / 2 - .004) * (1 if nm == "PillarA" else -1 if nm == "PillarC" else 0)
            run = Vector((0, 0, 1))
            bar(f"{P}{nm}_{s}", (s * xb, lo, zb + shift), (s * xt, hi, zt + shift), w, n_side, "Mat_Body", run)
        for nm, zb, zt, w, d in [("PillarAF", fb, ft, .06, -1), ("PillarCR", rb, rt, .07, 1)]:
            n = Vector((0, abs(zt - zb), d * (hi - lo)))
            bar(f"{P}{nm}_{s}", (s * (xb - w / 2), lo, zb), (s * (xt - w / 2), hi, zt), w, n, "Mat_Body", (1, 0, 0))
        # wiper
    n = Vector((0, abs(ft - fb), -(hi - lo)))
    for x in (-.30, .12):
        t0, t1 = .30, .42
        bar(f"{P}Wiper_{x}", (x * xb / .7, lo + (hi - lo) * t0, fb + (ft - fb) * t0), ((x + .34) * xb / .7, lo + (hi - lo) * t1, fb + (ft - fb) * t1), .022, n, "Mat_Dark", (0, 1, .5))


def doors(c):
    P, hw = c["p"], c["hw"]
    top = .775 if P else .70
    for s in (-1, 1):
        for i, z in enumerate(c["doors"]):
            box(f"{P}DoorGap{i}_{s}", (s * (hw - .002), (top + .36) / 2, z), (.010, top - .36, .014), "Mat_Dark")
        for i in range(len(c["doors"]) - 1):
            a, b = c["doors"][i], c["doors"][i + 1]
            box(f"{P}DoorSill{i}_{s}", (s * (hw - .002), .385, (a + b) / 2), (.010, .012, b - a), "Mat_Dark")
            box(f"{P}Handle{i}_{s}", (s * (hw + .008), top - .055, b - .10), (.030, .026, .12), "Mat_Dark", .006)


def surface(c, z):
    P = c["prof"]
    for (a, ya), (b, yb) in zip(P, P[1:]):
        if a <= z <= b:
            t = (z - a) / (b - a)
            return ya + (yb - ya) * t, math.atan2(yb - ya, b - a)
    return P[0][1], 0.0


def monza(c):
    # its own bonnet, and everything that floated now lies on the metal
    a, b, w = -1.66, -.80, .53
    sec = []
    for z in (a, -1.50, b):
        y = surface(c, z)[0]
        sec.append([(-w, y - .02, z), (-w, y + .010, z), (w, y + .010, z), (w, y - .02, z)])
    loft("Hood", sec, ["Mat_Body"], .006)
    glass = next(o for o in bpy.data.objects if o.name.endswith("Glass"))
    V = [G(glass.matrix_world @ v.co) for v in glass.data.vertices]
    y1, y0 = max(v.y for v in V), min(v.y for v in V)
    zt, zb = max(v.z for v in V if v.y > y1 - .05), max(v.z for v in V if v.y < y0 + .05)
    for o in list(bpy.data.objects):
        pos = G(o.matrix_world.translation)
        if o.name.startswith(("S4_HoodScoop", "S4_HoodVent")):
            pts = [G(o.matrix_world @ v.co) for v in o.data.vertices]
            z = (min(p.z for p in pts) + max(p.z for p in pts)) / 2
            y = (min(p.y for p in pts) + max(p.y for p in pts)) / 2
            sy, ang = surface(c, z)
            o.matrix_world = Matrix.Translation(B((0, sy + (.035 if "Scoop" in o.name else .010) - y, 0))) @ o.matrix_world
        elif o.name.startswith("S4_DeckSlit"):
            i = int(o.name[-1]); z = zt + (zb - zt) * (.28 + .24 * i); y = y1 + (y0 - y1) * (z - zt) / (zb - zt)
            pts = [G(o.matrix_world @ v.co) for v in o.data.vertices]
            m = Vector((0, sum(p.y for p in pts) / len(pts), sum(p.z for p in pts) / len(pts)))
            o.matrix_world = Matrix.Translation(B((0, y + .004 - m.y, z - m.z))) @ o.matrix_world


for car, c in CARS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{SRC}/car_{car}.glb")
    P = c["p"]
    for o in list(bpy.data.objects):
        n = o.name[len(P):]
        if n.startswith(("Well", "Flare", "Box", "Fender_")) or n in ("Hull", "Body_Hull"):
            bpy.data.objects.remove(o)
        elif n.startswith(("SideStripe", "Stripe", "SideLivery")):  # only between the wheels
            pts = [G(o.matrix_world @ v.co) for v in o.data.vertices]
            b0, b1 = c["wheels"][0] + .49, c["wheels"][1] - .49
            y = (min(p.y for p in pts) + max(p.y for p in pts)) / 2
            x = max(abs(p.x) for p in pts) * (1 if pts[0].x > 0 else -1)
            name, paint = o.name, o.data.materials[0].name
            bpy.data.objects.remove(o)
            box(name, (x * .99, y, (b0 + b1) / 2), (.03, .12, b1 - b0), paint, .005)
    hull(c); cabin(c); doors(c)
    for front, z in ((True, c["wheels"][0]), (False, c["wheels"][1])):
        for s in (-1, 1):
            fender(c, z, front, s)
    if car == "body":
        monza(c)
    bpy.ops.export_scene.gltf(filepath=f"assets/models/car_{car}.glb", export_format="GLB", export_apply=True, export_yup=True, export_texcoords=False, export_animations=False)
    print("CAR", car, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"))
