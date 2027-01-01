"""Builds the two hidden Shetland ponies: assets/models/pony_mucki.glb and pony_macki.glb.
Usage from the project folder: blender --background --factory-startup --python tools/make_pony.py [-- preview.png]
Coordinates are those of the game: x right, y up, z back. Simple shapes are melted into round parts, the coat is vertex colour.
Every part has its origin at its joint (JOINTS), scripts/pony_rig.gd moves them.
"""
import bpy, math, sys
from mathutils import Matrix, Vector, noise

SIZE = 1.22
LOW = .10  # how far the trunk sits down between the legs
JOINTS = {"Body": (0, 0, 0), "Head": (0, 1.02, -.62), "Tail": (0, 1.14, .88), "LegF": (0, .62, 0), "LegH": (0, .66, 0), "ShinF": (0, .34, 0), "ShinH": (0, .36, 0)}
LOOKS = {
    "mucki": {"white": "F3EEE2", "patch": "A26A3E", "mane": "F1E4C6", "mane2": "A87A50", "hoof": "4A3B30", "seed": 3.0},
    "macki": {"white": "E4DCD0", "patch": "7A4A2E", "mane": "1C1414", "mane2": "7A1408", "hoof": "141214", "seed": 11.0},
}


def B(v): return Vector((v[0], -v[2], v[1]))


def rgb(h): return Vector([pow(int(h[i:i + 2], 16) / 255, 2.2) for i in (0, 2, 4)])


def ball(c, s, tilt=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=1, location=B(c))
    o = bpy.context.object
    o.scale = (s[0], s[2], s[1])
    o.rotation_euler.x = math.radians(tilt)
    return o


def tube(a, b, r, r2):
    a, b = B(a), B(b)
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=r, radius2=r2, depth=(b - a).length, location=(a + b) / 2)
    bpy.context.object.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return bpy.context.object


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name = name
    return o


def melt(objs, voxel=.03, smooth=8, keep=.35):
    o = join(objs, "x")
    for kind, vals in (("REMESH", {"mode": "VOXEL", "voxel_size": voxel}), ("SMOOTH", {"factor": .5, "iterations": smooth}), ("DECIMATE", {"ratio": keep})):
        m = o.modifiers.new("m", kind)
        for k, v in vals.items():
            setattr(m, k, v)
        bpy.ops.object.modifier_apply(modifier="m")
    return o


def paint(o, fn):
    """fn: game coordinates -> linear colour"""
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth()
    for a in list(o.data.color_attributes):
        o.data.color_attributes.remove(a)
    at = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        c = fn(Vector((v.co.x, v.co.z, -v.co.y)))
        at.data[v.index].color = (c[0], c[1], c[2], 1)
    return o


def step(a, b, x):
    t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)


def part(objs, name):
    o = join(objs, name)
    j = B(JOINTS[name.split("_")[0]])
    o.data.transform(Matrix.Translation(-j))
    o.data.transform(Matrix.Scale(SIZE, 4))
    o.location = j * SIZE - Vector((0, 0, 0 if name[0:4] in ("LegF", "LegH", "Shin") else LOW * SIZE))
    return o


def build(who):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    L = {k: rgb(v) if isinstance(v, str) else v for k, v in LOOKS[who].items()}
    evil = who == "macki"
    off = Vector((L["seed"], L["seed"] * 1.7, L["seed"] * .6))

    def coat(p):
        n = noise.noise(p * 1.75 + off) + .25 * noise.noise(p * 4.5 + off)
        c = L["white"].lerp(L["patch"], step(-.02, .05, n))
        return c * (.80 + .20 * step(.35, .9, p.y))  # a little shade under the belly

    def hair(p):
        n = noise.noise(Vector((p.x * 9, p.y * 2.5, p.z * 9)) + off)
        return L["mane"].lerp(L["mane2"], step(.05, .45, n)) * (.86 + .5 * max(n, 0))

    def solid(c): return lambda p: c

    # round barrel on short legs
    body = melt([ball((0, .92, .05), (.60, .49, .80)), ball((0, .79, .08), (.59, .43, .66)), ball((0, .96, -.52), (.42, .43, .42)),
                 ball((0, .99, .62), (.47, .44, .42)), ball((.17, 1.00, .66), (.27, .33, .32)), ball((-.17, 1.00, .66), (.27, .33, .32)),
                 tube((0, 1.0, -.55), (0, 1.24, -.84), .36, .27)], .04, 10, .30)
    part([paint(body, coat)], "Body")

    head = melt([tube((0, .96, -.55), (0, 1.42, -.98), .34, .22), ball((0, 1.44, -1.02), (.235, .235, .26)), ball((0, 1.31, -1.02), (.19, .20, .22)),
                 tube((0, 1.42, -1.08), (0, 1.22, -1.36), .20, .145), ball((0, 1.21, -1.38), (.165, .14, .13))], .03, 6, .34)
    muzzle = rgb("3A2622") if evil else rgb("C98F80")

    def face(p):
        c = coat(p)
        if not evil and abs(p.x) < .085 and p.z < -1.05 and p.y > 1.25:  # blaze
            c = L["white"]
        return c.lerp(muzzle, step(-1.36, -1.43, p.z))
    bits = [paint(head, face)]
    for s in (-1, 1):
        bits.append(paint(tube((s * .13, 1.60, -.96), (s * .19, 1.82, -.97), .085, .012), coat))
        bits.append(paint(ball((s * .055, 1.235, -1.497), (.022, .03, .018)), solid(rgb("201412"))))
        bits.append(paint(ball((s * .188, 1.46, -1.17), (.048, .070, .060)), solid(rgb("120C0A"))))
        if evil:
            brow = ball((s * .175, 1.545, -1.215), (.10, .024, .035))
            brow.rotation_euler.y = math.radians(s * -28)
            bits.append(paint(brow, solid(rgb("140D0D"))))
            bits.append(paint(tube((s * .085, 1.64, -1.10), (s * .13, 1.84, -1.17), .046, .004), solid(rgb("B3200F"))))
        else:
            bits.append(paint(ball((s * .216, 1.49, -1.20), (.012, .018, .016)), solid(rgb("FFFFFF"))))
    # thick mane falling to both sides, forelock over the forehead
    locks = [ball((0, 1.66, -.98), (.12, .11, .15)), ball((0, 1.60, -1.14), (.11, .13, .07), -20)]
    if not evil:
        locks += [ball((.06, 1.53, -1.22), (.06, .12, .045), -25), ball((-.05, 1.52, -1.22), (.06, .11, .045), -25)]
    for i in range(7):
        t = i / 6
        y, z = 1.60 - .46 * t, -.88 + .36 * t
        w = .17 + .13 * t
        locks.append(ball((0, y + .03, z + .03), (.10, .12, .11)))
        for s in (-1, 1):
            locks.append(ball((s * (w + .02), y - .12 - .05 * (i % 2), z), (.085, .24 + .04 * (i % 2), .085)))
    bits.append(paint(melt(locks, .028, 3, .40), hair))
    part(bits, "Head")
    if evil:
        part([paint(ball((s * .214, 1.455, -1.195), (.030, .032, .034)), solid(Vector((1, .10, .02)))) for s in (-1, 1)], "Head_Glow")

    tail = [ball((0, 1.14, .92), (.10, .10, .12))]
    for i in range(6):
        t = i / 5
        tail.append(ball((.035 * (-1) ** i, 1.06 - .76 * t, 1.00 + .13 * math.sin(t * 3.0)), (.12 + .06 * math.sin(t * 3.1), .17, .11 + .05 * math.sin(t * 3.1))))
    part([paint(melt(tail, .028, 3, .40), hair)], "Tail")

    def sock(p): return L["white"] if p.y < .40 else coat(p + Vector((.3, 0, .2)))
    for k, r, y in (("F", .165, .34), ("H", .20, .36)):
        part([paint(melt([ball((0, .68, 0), (r, .22, r * 1.15)), tube((0, .66, 0), (0, y, 0), r * .86, .115), ball((0, y, 0), (.115, .10, .115))], .028, 5, .32), sock)], "Leg" + k)
        low = melt([tube((0, y + .02, 0), (0, .12, 0), .105, .095), ball((0, .15, .02), (.145, .10, .15)), ball((0, y, 0), (.112, .09, .112))], .025, 3, .35)
        part([paint(low, solid(L["white"])), paint(tube((0, 0, -.012), (0, .115, 0), .135, .115), solid(L["hoof"]))], "Shin" + k)


def export(who):
    path = "assets/models/pony_%s.glb" % who
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_cameras=False, export_lights=False,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_texcoords=False, export_animations=False)
    print("WROTE", path, sum(len(o.data.polygons) for o in bpy.data.objects))


for who in LOOKS:
    build(who)
    export(who)
