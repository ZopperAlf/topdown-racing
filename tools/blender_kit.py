"""Small building blocks for the vehicles made in Blender, see make_scooter.py and make_desert.py.
Coordinates are those of the game: x right, y up, z back.
"""
import bpy, math
from mathutils import Matrix, Vector

MATS = {}  # name: (colour, metallic, roughness); Body, Accent and Taillight are tinted by the game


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
    if bevel:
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


def prism(name, side, hw, mat, hw_top=None, bevel=.03, x=0):
    """Outline seen from the side [(z, y), ...], as wide as 2 * hw at the bottom and 2 * hw_top at the top."""
    lo, hi = min(p[1] for p in side), max(p[1] for p in side)
    wide = lambda y: hw + ((hw_top if hw_top is not None else hw) - hw) * (y - lo) / (hi - lo)
    n = len(side)
    verts = [B((x + s * wide(y), y, z)) for s in (-1, 1) for z, y in side]
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    done(name, mat, False)
    if bevel:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments = bevel, 2
        bpy.ops.object.modifier_apply(modifier="b")
    return o


def ring(name, c, r, thick, mat, axis="x"):
    rot = {"x": (0, math.pi / 2, 0), "y": (0, 0, 0), "z": (math.pi / 2, 0, 0)}[axis]
    bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=8, major_radius=r, minor_radius=thick, location=B(c), rotation=rot)
    return done(name, mat, True)
