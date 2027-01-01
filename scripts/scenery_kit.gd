class_name SceneryKit
extends RefCounted

## Small low-poly models for biome scenery and track furniture, built in code once and then shared.
## parts() has the format of TrackBuilder._add_multimesh_batch(): [{ mesh, mat, xf }].

const WOOD := Color("#7A5232")
const WOOD_DARK := Color("#4E3422")
const SNOW := Color("#EDF4FC")

static var _cache: Dictionary = {}
static var _paint: StandardMaterial3D
static var _snow_shader: Shader

static func paint_material() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.9
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _paint

static func mesh(kind: String) -> Mesh:
	return parts(kind)[0]["mesh"] as Mesh

static func parts(kind: String) -> Array[Dictionary]:
	if _cache.has(kind):
		return _cache[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_col := Color.BLACK
	match kind:
		"hay": # round bale lying on its side
			_cyl(st, _at(0, 0.78, 0, Vector3(0, 0, PI * 0.5)), 0.78, 0.78, 1.3, 12, Color("#D9AE4C"), Color("#F0CF74"))
		"fence":
			for x: float in [-1.5, 0.0]:
				_box(st, _at(x, 0.55, 0), Vector3(0.16, 1.3, 0.16), Color("#B9A58A"))
			for y: float in [0.5, 0.95]:
				_box(st, _at(0, y, 0), Vector3(3.05, 0.13, 0.08), Color("#D9CBB2"))
		"farm":
			_house(st, Vector3(8.5, 3.6, 6.0), 2.9, Color("#9E3B2C"), Color("#F1E8D6"), Color("#4A4642"))
			_box(st, _at(6.4, 1.5, 1.2), Vector3(4.4, 3.0, 3.6), Color("#B5523C"))
			_box(st, _at(6.4, 3.1, 1.2, Vector3(0, 0, 0.06)), Vector3(4.9, 0.22, 4.1), Color("#3E3B38"))
		"hut":
			_house(st, Vector3(6.4, 2.9, 5.2), 2.6, WOOD, Color("#F4C66A"), SNOW)
			_box(st, _at(1.9, 4.9, -0.9), Vector3(0.7, 2.0, 0.7), Color("#6B6762"))
			_box(st, _at(1.9, 6.0, -0.9), Vector3(0.95, 0.25, 0.95), SNOW)
		"jungle": # tall trunk with layered flat crowns
			_cyl(st, _at(0, 4.2, 0), 0.55, 0.26, 8.8, 6, Color("#5A4A36"), Color("#5A4A36"))
			_cyl(st, _at(0, 8.6, 0), 3.5, 2.0, 1.5, 8, Color("#1F5A2C"), Color("#2F7A38"))
			_cyl(st, _at(1.4, 6.6, 0.6), 2.1, 1.1, 1.0, 7, Color("#1A4E28"), Color("#2A6E34"))
			_cyl(st, _at(-1.3, 7.3, -0.9), 2.3, 1.2, 1.1, 7, Color("#236232"), Color("#358540"))
			_cyl(st, _at(0.2, 9.9, 0.1), 2.3, 0.7, 1.3, 7, Color("#2C7436"), Color("#449A4A"))
		"fern":
			for i in range(7):
				var a: float = TAU * float(i) / 7.0
				_leaf(st, a, 1.5 + 0.3 * float(i % 2), 0.9, Color("#2F7D36") if i % 2 == 0 else Color("#3F9A44"))
		"cactus":
			var green := Color("#4E7D43")
			_cyl(st, _at(0, 1.9, 0), 0.42, 0.36, 3.8, 8, green, green.lightened(0.15))
			_cyl(st, _at(0.75, 1.7, 0, Vector3(0, 0, PI * 0.5)), 0.24, 0.24, 1.1, 6, green, green)
			_cyl(st, _at(1.25, 2.4, 0), 0.25, 0.20, 1.6, 6, green, green.lightened(0.15))
			_cyl(st, _at(-0.65, 2.3, 0, Vector3(0, 0, PI * 0.5)), 0.22, 0.22, 0.9, 6, green, green)
			_cyl(st, _at(-1.05, 2.9, 0), 0.22, 0.18, 1.4, 6, green, green.lightened(0.15))
		"mesa": # layered sandstone tower
			var reds: Array[Color] = [Color("#A8552F"), Color("#C4713C"), Color("#9A4A2B"), Color("#D08A4E"), Color("#B8623A")]
			var r := 5.2
			var y := 0.0
			for i in range(5):
				var h: float = 2.2 + 0.7 * float((i * 3) % 4)
				_cyl(st, _at(0.25 * float(i % 2), y + h * 0.5, 0.2 * float(i % 3)), r, r * 0.93, h, 9, reds[i], reds[i].lightened(0.1))
				y += h
				r *= 0.86 if i % 2 == 0 else 0.97
		"arch":
			var n := 9
			for i in range(n):
				var a: float = PI * (float(i) + 0.5) / float(n)
				var c := Color("#B8623A") if i % 2 == 0 else Color("#A3502E")
				_box(st, _at(-cos(a) * 6.2, sin(a) * 7.4 - 0.4, 0, Vector3(0, 0, PI * 0.5 - a)), Vector3(3.3 if i % 3 else 3.9, 2.9, 3.4), c)
			for side: float in [-1.0, 1.0]:
				_box(st, _at(side * 6.5, 0.2, 0), Vector3(4.4, 4.0, 4.4), Color("#964627"))
		"lantern":
			_cyl(st, _at(0, 1.7, 0), 0.11, 0.08, 3.4, 6, Color("#2B2B30"), Color("#2B2B30"))
			_box(st, _at(0, 3.95, 0), Vector3(0.75, 0.14, 0.75), Color("#2B2B30"))
			glow_col = Color("#FFC36B")
			_box(glow, _at(0, 3.62, 0), Vector3(0.5, 0.52, 0.5), glow_col)
		"floodlight":
			_cyl(st, _at(0, 6.5, 0), 0.28, 0.18, 13.0, 7, Color("#8D949C"), Color("#8D949C"))
			_box(st, _at(0, 13.2, 0.1, Vector3(0.5, 0, 0)), Vector3(4.2, 2.2, 0.35), Color("#3A3F46"))
			glow_col = Color("#EAF4FF")
			for x: float in [-1.35, 0.0, 1.35]:
				for y: float in [-0.5, 0.5]:
					_box(glow, _at(0, 13.2, 0.1, Vector3(0.5, 0, 0)) * _at(x, y, 0.24), Vector3(0.95, 0.72, 0.1), glow_col)
		"bridge": # wooden footbridge along Z
			_box(st, _at(0, 1.25, 0), Vector3(2.6, 0.22, 16.0), WOOD)
			for side: float in [-1.0, 1.0]:
				_box(st, _at(side * 1.25, 2.25, 0), Vector3(0.14, 0.14, 16.0), WOOD_DARK)
				for i in range(6):
					_box(st, _at(side * 1.25, 1.2, -7.4 + float(i) * 2.96), Vector3(0.2, 2.3, 0.2), WOOD_DARK)
			for i in range(12):
				_box(st, _at(0, 1.38, -7.3 + float(i) * 1.33), Vector3(2.5, 0.05, 1.05), WOOD.lightened(0.12))
		"ice":
			_cyl(st, _at(0, 0.0, 0), 1.0, 0.72, 1.5, 7, Color.WHITE, Color.WHITE)
		"log":
			_cyl(st, Transform3D.IDENTITY, 0.45, 0.40, 3.4, 10, Color.WHITE, Color.WHITE)
			for i in range(3):
				_cyl(st, _at(0.45, -0.9 + float(i) * 0.95, 0.1 * float(i % 2), Vector3(0, float(i) * 1.7, -1.05)), 0.10, 0.05, 0.9, 5, Color.WHITE, Color.WHITE)
		"crate":
			_box(st, Transform3D.IDENTITY, Vector3(1.05, 1.05, 1.05), Color.WHITE)
		"cone":
			_box(st, _at(0, -0.44, 0), Vector3(0.78, 0.08, 0.78), Color.WHITE)
			_cyl(st, Transform3D.IDENTITY, 0.32, 0.06, 0.92, 9, Color.WHITE, Color.WHITE)
		"block": # concrete barrier
			_box(st, _at(0, 0.5, 0), Vector3(2.3, 1.0, 0.95), Color.WHITE)
			_box(st, _at(0, 1.06, 0), Vector3(2.3, 0.14, 0.6), Color.WHITE)
		_:
			push_error("unknown scenery: " + kind)
	var out: Array[Dictionary] = [{ "mesh": st.commit(), "mat": paint_material(), "xf": Transform3D.IDENTITY }]
	if glow_col != Color.BLACK:
		out.append({ "mesh": glow.commit(), "mat": BauhausPalette.make_emissive(glow_col, 2.4, 0.3), "xf": Transform3D.IDENTITY })
	_cache[kind] = out
	return out

## Same model with snow lying on everything that faces up.
static func snowy(src: Array[Dictionary], key: String) -> Array[Dictionary]:
	if _cache.has(key):
		return _cache[key]
	if _snow_shader == null:
		_snow_shader = Shader.new()
		_snow_shader.code = """shader_type spatial;
uniform vec3 base_col : source_color = vec3(0.2, 0.3, 0.2);
varying float up;
void vertex() { up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y; }
void fragment() {
	float s = smoothstep(0.05, 0.42, up);
	ALBEDO = mix(base_col * 0.85, vec3(0.86, 0.91, 0.98), s);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
"""
	var out: Array[Dictionary] = []
	for p: Dictionary in src:
		var m: Mesh = (p["mesh"] as Mesh).duplicate() as Mesh
		for i in range(m.get_surface_count()):
			var col := Color(0.16, 0.26, 0.18)
			var old := (p["mat"] if p["mat"] != null else m.surface_get_material(i)) as BaseMaterial3D
			if old != null:
				col = old.albedo_color
			var sm := ShaderMaterial.new()
			sm.shader = _snow_shader
			sm.set_shader_parameter("base_col", col)
			m.surface_set_material(i, sm)
		out.append({ "mesh": m, "mat": null, "xf": p["xf"] })
	_cache[key] = out
	return out

static func _at(x: float, y: float, z: float, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), Vector3(x, y, z))

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, out_dir: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.dot(out_dir) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out_dir: Vector3) -> void:
	_tri(st, a, b, c, col, out_dir)
	_tri(st, a, c, d, col, out_dir)

static func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	for ax in range(3):
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = h[(ax + 2) % 3]
			var o := n * h[ax]
			_quad(st, xf * (o - u - v), xf * (o + u - v), xf * (o + u + v), xf * (o - u + v), col, xf.basis * n)

## r0 = bottom radius, r1 = top radius, centered on the origin of xf
static func _cyl(st: SurfaceTool, xf: Transform3D, r0: float, r1: float, h: float, sides: int, col: Color, top_col: Color) -> void:
	var lo := Vector3(0, -h * 0.5, 0)
	var hi := Vector3(0, h * 0.5, 0)
	for i in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		_quad(st, xf * (lo + d0 * r0), xf * (lo + d1 * r0), xf * (hi + d1 * r1), xf * (hi + d0 * r1), col, xf.basis * (d0 + d1))
		_tri(st, xf * hi, xf * (hi + d0 * r1), xf * (hi + d1 * r1), top_col, xf.basis * Vector3.UP)
		_tri(st, xf * lo, xf * (lo + d0 * r0), xf * (lo + d1 * r0), col, xf.basis * Vector3.DOWN)

static func _leaf(st: SurfaceTool, a: float, length: float, height: float, col: Color) -> void:
	var d := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-d.z, 0, d.x) * 0.24
	var mid := d * length * 0.5 + Vector3(0, height, 0)
	var tip := d * length + Vector3(0, height * 0.45, 0)
	_quad(st, Vector3.ZERO, mid - side, tip, mid + side, col, Vector3.UP)

static func _house(st: SurfaceTool, size: Vector3, roof_h: float, wall: Color, trim: Color, roof: Color) -> void:
	_box(st, _at(0, size.y * 0.5 - 0.6, 0), size + Vector3(0, 1.2, 0), wall)
	var x: float = size.x * 0.5
	var z: float = size.z * 0.5
	for s: float in [-1.0, 1.0]:
		_tri(st, Vector3(s * x, size.y, -z), Vector3(s * x, size.y, z), Vector3(s * x, size.y + roof_h, 0), wall, Vector3(s, 0, 0))
		var slope := atan2(roof_h, z)
		var run: float = sqrt(roof_h * roof_h + z * z) + 0.7
		_box(st, _at(0, size.y + roof_h * 0.5 - 0.05, s * z * 0.5, Vector3(s * slope, 0, 0)) * _at(0, 0.16, s * 0.25), Vector3(size.x + 1.1, 0.3, run), roof)
		for k: float in [-0.28, 0.28]:
			_box(st, _at(k * size.x, size.y * 0.52, s * (z + 0.04)), Vector3(1.1, 1.2, 0.1), trim)
	_box(st, _at(0, 1.05, z + 0.05), Vector3(1.15, 2.1, 0.12), trim.darkened(0.45))
