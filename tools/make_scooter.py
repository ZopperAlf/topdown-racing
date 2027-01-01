"""Builds the hidden e-scooter with its rider: assets/models/car_scooter.glb and scooter_wheel.glb.
Usage from the project folder: blender --background --factory-startup --python tools/make_scooter.py
Coordinates are those of the game: x right, y up, z back. Larger than life (SIZE), so it can be seen from the camera of the race.
"""
import bpy, math
from mathutils import Matrix, Vector

MATS = {  # colour, metallic, roughness; Body, Accent and Taillight are tinted by the game
    "Body": ("2FBF71", .1, .4), "Accent": ("F4F1E8", 0, .4), "Dark": ("16181C", .1, .7), "Metal": ("9AA3AD", .7, .35),
    "Jeans": ("2E4A78", 0, .9), "Skin": ("D9A07A", 0, .8), "Visor": ("10202C", .5, .12), "Shoe": ("E8E4DA", 0, .8),
    "Lamp": ("FFF4D4", 0, .2), "Taillight": ("C0261A", 0, .4),
}

SIZE = 1.35


def B(v): return Vector((v[0], -v[2], v[1]))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n, (c, met, rough) in MATS.items():
        m = bpy.data.materials.new("Mat_" + n)
        m.use_nodes = True
        p = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
        p.inputs["Base Color"].default_value = [pow(int(c[i:i + 2], 16) / 255, 2.2) for i in (0, 2, 4)] + [1]
        p.inputs["Metallic"].default_value = met
        p.inputs["Roughness"].default_value = rough


def done(name, mat, smooth):
    o = bpy.context.object
    o.name = name
    o.data.materials.append(bpy.data.materials["Mat_" + mat])
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if smooth:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(40))
    return o


def tube(name, a, b, r, mat, r2=None, n=12):
    a, b = B(a), B(b)
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r2 or r, depth=(b - a).length, location=(a + b) / 2)
    bpy.context.object.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return done(name, mat, True)


def ball(name, c, s, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1, location=B(c))
    bpy.context.object.scale = (s[0], s[2], s[1])
    return done(name, mat, True)


def box(name, c, s, mat, tilt=0, bevel=.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=B(c))
    o = bpy.context.object
    o.scale = (s[0], s[2], s[1])
    o.rotation_euler.x = math.radians(tilt)
    done(name, mat, False)
    m = o.modifiers.new("b", "BEVEL")
    m.width, m.segments = bevel, 2
    bpy.ops.object.modifier_apply(modifier="b")
    return o


def limb(name, pts, r, mat):
    for i in range(len(pts) - 1):
        tube("%s%d" % (name, i), pts[i], pts[i + 1], r[i], mat, r[i + 1])
        ball("%sJ%d" % (name, i), pts[i + 1], [r[i + 1]] * 3, mat)


def export(path, size=1.0):
    for o in bpy.data.objects:
        o.data.transform(Matrix.Scale(size, 4) @ o.matrix_world)
        o.matrix_world = Matrix()
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
    print("WROTE", path, sum(len(o.data.polygons) for o in bpy.data.objects))


reset()
# scooter
box("Deck", (0, .25, 0), (.30, .09, 1.00), "Body", bevel=.035)
box("Deck_Grip", (0, .299, .02), (.23, .012, .84), "Dark", bevel=.004)
box("Neck", (0, .30, -.57), (.10, .10, .26), "Body", -28)
tube("Stem", (0, .32, -.66), (0, 1.36, -.50), .042, "Body")
tube("Collar", (0, .40, -.648), (0, .50, -.632), .058, "Metal")
tube("Bar", (-.38, 1.37, -.49), (.38, 1.37, -.49), .024, "Dark")
for s in (-1, 1):
    tube("Grip", (s * .25, 1.37, -.49), (s * .40, 1.37, -.49), .034, "Dark")
    tube("Fork", (s * .065, .17, -.80), (s * .065, .38, -.66), .020, "Metal")
    tube("Stay", (s * .065, .17, .72), (s * .065, .26, .46), .022, "Metal")
box("Display", (0, 1.41, -.48), (.11, .03, .09), "Dark", 20, .01)
box("Lamp_F", (0, 1.24, -.565), (.10, .08, .06), "Lamp", bevel=.015)
for z, angles in ((-.80, (-30, 0, 30)), (.72, (-10, 20, 50))):  # mudguards follow the wheel
    for a in angles:
        t = math.radians(a)
        box("Mud", (0, .17 + math.cos(t) * .205, z + math.sin(t) * .205), (.10, .018, .125), "Dark", a, .006)
box("Lamp_R", (0, .30, .915), (.09, .06, .03), "Taillight", bevel=.008)
# rider, one foot ahead, knees bent
limb("LegL", [(-.10, 1.05, .12), (-.14, .72, -.16), (-.07, .40, -.14)], [.105, .082, .062], "Jeans")
limb("LegR", [(.10, 1.05, .12), (.17, .72, .10), (.07, .40, .30)], [.105, .082, .062], "Jeans")
box("ShoeL", (-.065, .35, -.19), (.11, .09, .29), "Shoe", bevel=.03)
box("ShoeR", (.065, .35, .25), (.11, .09, .29), "Shoe", bevel=.03)
ball("Hip", (0, 1.07, .12), (.19, .15, .15), "Jeans")
tube("Torso", (0, 1.06, .12), (0, 1.55, -.02), .18, "Body", .215, 16)
ball("Shoulders", (0, 1.56, -.02), (.27, .12, .15), "Body")
for s in (-1, 1):
    limb("Arm", [(s * .25, 1.56, -.02), (s * .36, 1.36, -.20), (s * .33, 1.39, -.46)], [.082, .066, .050], "Body")
    ball("Hand", (s * .32, 1.39, -.49), (.055, .05, .055), "Skin")
tube("Throat", (0, 1.60, -.03), (0, 1.74, -.06), .065, "Skin")
ball("Head", (0, 1.83, -.08), (.125, .15, .135), "Skin")
ball("Helmet", (0, 1.90, -.07), (.175, .155, .20), "Accent")
box("Helmet_Stripe", (0, 2.045, -.06), (.06, .03, .24), "Body", bevel=.01)
ball("Visor", (0, 1.84, -.16), (.128, .055, .105), "Visor")
# courier bag: what one sees most from the camera behind
box("Bag", (0, 1.42, .36), (.50, .54, .38), "Accent", -8, .035)
box("Bag_Lid", (0, 1.685, .322), (.515, .05, .395), "Body", -8, .018)
box("Bag_Bolt1", (.045, 1.50, .545), (.07, .20, .02), "Body", -8, .004)
box("Bag_Bolt2", (-.045, 1.32, .570), (.07, .20, .02), "Body", -8, .004)
box("Bag_Bar", (0, 1.41, .558), (.16, .06, .02), "Body", -8, .004)
for s in (-1, 1):
    box("Bag_Side", (s * .2535, 1.42, .36), (.012, .10, .30), "Body", -8, .003)
export("assets/models/car_scooter.glb", SIZE)

reset()
bpy.ops.mesh.primitive_torus_add(major_segments=28, minor_segments=10, major_radius=.27, minor_radius=.08, rotation=(0, math.pi / 2, 0))
done("Tyre", "Dark", True)
tube("Rim", (-.055, 0, 0), (.055, 0, 0), .21, "Metal", n=20)
tube("Hub", (-.085, 0, 0), (.085, 0, 0), .09, "Dark", n=14)
for i in range(5):
    a = math.tau * i / 5
    box("Spoke", (0, math.cos(a) * .15, math.sin(a) * .15), (.13, .05, .05), "Body", bevel=.008)
export("assets/models/scooter_wheel.glb")
