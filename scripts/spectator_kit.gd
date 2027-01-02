class_name SpectatorKit
extends RefCounted

## Low-poly spectators in the clothes of their country. Vertex color = own color, UV.x = share of the color of the
## clothes (different for everyone), UV.y = movement, see the shader in Crowd. They look towards +Z.

const SKIN := { "sonnenwald": "#EDBE9A", "regenwald": "#E8B793", "wueste": "#B98057", "schneenacht": "#EFC2A4", "lissabon": "#D9A27C" }
const DARK := Color("#2B2F38")

static var _cache: Dictionary = {}

static func mesh(biome: String, kind: String, body: Material, flash: Material) -> ArrayMesh:
	var key := biome + kind
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_person(st, biome, kind)
	var out: ArrayMesh = st.commit()
	out.surface_set_material(0, body)
	if kind == "photo":
		var fl := SurfaceTool.new()
		fl.begin(Mesh.PRIMITIVE_TRIANGLES)
		for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			fl.set_uv(uv)
			fl.add_vertex(Vector3(uv.x - 0.5, 1.0 + uv.y, 0.5))
		fl.commit(out)
		out.surface_set_material(1, flash)
	_cache[key] = out
	return out

static func _box(st: SurfaceTool, pos: Vector3, size: Vector3, col: Color, tint: float = 0.0, rot := Vector3.ZERO) -> void:
	st.set_uv(Vector2(tint, 0.0))
	SceneryKit._box(st, Transform3D(Basis.from_euler(rot), pos), size, col)

static func _person(st: SurfaceTool, biome: String, kind: String) -> void:
	var skin := Color(str(SKIN[biome]))
	var sleeve := 0.0 if biome == "sonnenwald" or biome == "lissabon" else 1.0
	# legs and body
	if biome == "wueste": # long robe
		st.set_uv(Vector2(1, 0))
		SceneryKit._cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0)), 0.34, 0.21, 1.4, 7, Color.WHITE, Color.WHITE)
		_box(st, Vector3(0, 0.95, 0.0), Vector3(0.52, 0.1, 0.5), Color("#7A4A2A"))
	else:
		var boots: bool = sleeve > 0.0
		for side: float in [-1.0, 1.0]:
			_box(st, Vector3(side * 0.13, 0.38, 0), Vector3(0.19, 0.76, 0.22), DARK if biome != "sonnenwald" else Color("#4A5C7C"))
			_box(st, Vector3(side * 0.13, 0.14, 0.04), Vector3(0.22, 0.28 if boots else 0.12, 0.33), Color("#2F6B3E") if biome == "regenwald" else Color("#3A2E28"))
		var thick: float = 0.60 if biome == "schneenacht" else 0.50
		_box(st, Vector3(0, 1.07, 0), Vector3(thick, 0.66 if biome != "regenwald" else 0.84, 0.34), Color.WHITE, 1.0)
	# head
	_box(st, Vector3(0, 1.58, 0), Vector3(0.27, 0.30, 0.27), skin)
	match biome:
		"sonnenwald":
			_box(st, Vector3(0, 1.75, -0.01), Vector3(0.31, 0.11, 0.31), Color("#F2C230"))
			_box(st, Vector3(0, 1.71, 0.22), Vector3(0.28, 0.04, 0.2), Color("#2F6FB5"))
		"lissabon": # football scarf and dark hair
			_box(st, Vector3(0, 1.72, -0.03), Vector3(0.31, 0.16, 0.33), Color("#2E241E"))
			_box(st, Vector3(0, 1.42, 0.02), Vector3(0.38, 0.10, 0.38), Color("#1F7A4D"))
			_box(st, Vector3(0.12, 1.22, 0.19), Vector3(0.12, 0.40, 0.06), Color("#C8313A"))
		"regenwald": # hood
			_box(st, Vector3(0, 1.63, -0.07), Vector3(0.37, 0.40, 0.28), Color.WHITE, 0.9)
		"wueste":
			_box(st, Vector3(0, 1.75, 0), Vector3(0.38, 0.17, 0.38), Color("#F7F1E3"))
			_box(st, Vector3(0, 1.85, 0), Vector3(0.27, 0.10, 0.27), Color("#E6D8B8"))
			_box(st, Vector3(0, 1.45, -0.14), Vector3(0.30, 0.34, 0.08), Color("#F7F1E3"))
		"schneenacht":
			_box(st, Vector3(0, 1.75, 0), Vector3(0.33, 0.17, 0.33), Color("#F4F1EA"))
			_box(st, Vector3(0, 1.69, 0), Vector3(0.35, 0.06, 0.35), Color("#C8322C"))
			_box(st, Vector3(0, 1.90, 0), Vector3(0.13, 0.13, 0.13), Color("#C8322C"))
			_box(st, Vector3(0, 1.42, 0.02), Vector3(0.36, 0.11, 0.38), Color("#C8322C"))
	# arms
	match kind:
		"photo":
			for side: float in [-1.0, 1.0]:
				_box(st, Vector3(side * 0.25, 1.33, 0.20), Vector3(0.13, 0.13, 0.48), skin if sleeve == 0.0 else Color.WHITE, sleeve, Vector3(-0.35, -side * 0.35, 0))
			_box(st, Vector3(0, 1.55, 0.36), Vector3(0.30, 0.20, 0.14), DARK)
			_box(st, Vector3(0, 1.55, 0.50), Vector3(0.14, 0.14, 0.18), Color("#15171C"))
			_box(st, Vector3(0, 1.69, 0.36), Vector3(0.13, 0.09, 0.10), Color("#D8DCE2"))
		"cheer":
			for side: float in [-1.0, 1.0]:
				_arm_up(st, side, skin, sleeve)
		"flag":
			_arm_up(st, -1.0, skin, sleeve)
			_box(st, Vector3(0.34, 1.32, 0.16), Vector3(0.13, 0.13, 0.42), skin if sleeve == 0.0 else Color.WHITE, sleeve)
			_box(st, Vector3(0.36, 2.0, 0.34), Vector3(0.05, 2.5, 0.05), Color("#C9B48C"))
			_flag(st, biome, Vector3(0.39, 2.30, 0.34))
		"brolly":
			_arm_up(st, -1.0, skin, sleeve)
			_box(st, Vector3(0.26, 1.34, 0.14), Vector3(0.13, 0.13, 0.36), Color.WHITE, 1.0)
			_box(st, Vector3(0.26, 1.72, 0.26), Vector3(0.04, 0.9, 0.04), DARK)
			var mid := Vector3(0.20, 2.28, 0.10)
			for i in range(8):
				var a := Vector3(cos(TAU * i / 8.0), -0.30, sin(TAU * i / 8.0)) * 0.82
				var b := Vector3(cos(TAU * (i + 1) / 8.0), -0.30, sin(TAU * (i + 1) / 8.0)) * 0.82
				st.set_uv(Vector2(1.0 if i % 2 == 0 else 0.0, 0.0))
				SceneryKit._tri(st, mid, mid + a, mid + b, Color("#F4F1EA"), Vector3.UP + a + b)

static func _arm_up(st: SurfaceTool, side: float, skin: Color, sleeve: float) -> void:
	var col := skin if sleeve == 0.0 else Color.WHITE
	# Only the upper end waves, so the arm keeps hanging on the shoulder
	var foot := Vector3(side * 0.30, 1.30, 0.0)
	var hand := Vector3(side * 0.42, 2.02, 0.10)
	for face: Array in [[Vector3(0.07, 0, 0), Vector3(0, 0, 0.07)], [Vector3(0, 0, 0.07), Vector3(-0.07, 0, 0)], [Vector3(-0.07, 0, 0), Vector3(0, 0, -0.07)], [Vector3(0, 0, -0.07), Vector3(0.07, 0, 0)]]:
		var n: Vector3 = ((face[0] as Vector3) + (face[1] as Vector3)).normalized()
		for v: Array in [[foot + face[0], 0.0], [hand + face[1], 1.0], [hand + face[0], 1.0], [foot + face[0], 0.0], [foot + face[1], 0.0], [hand + face[1], 1.0]]:
			st.set_color(col)
			st.set_normal(n)
			st.set_uv(Vector2(sleeve, v[1]))
			st.add_vertex(v[0])
	st.set_uv(Vector2(0, 1))
	SceneryKit._box(st, Transform3D(Basis.IDENTITY, hand + Vector3(0, 0.05, 0)), Vector3(0.15, 0.16, 0.13), skin)

const FLAG_W := 1.5
const FLAG_H := 0.95

static func _flag(st: SurfaceTool, biome: String, foot: Vector3) -> void:
	match biome:
		"sonnenwald":
			_cloth(st, foot, Rect2(0, 0, 1, 1), Color("#1F5FA8"), 0)
			_cloth(st, foot, Rect2(0.28, 0, 0.17, 1), Color("#FFCC1F"), 1)
			_cloth(st, foot, Rect2(0, 0.40, 1, 0.2), Color("#FFCC1F"), 1)
		"schneenacht":
			_cloth(st, foot, Rect2(0, 0, 1, 1), Color("#C4222F"), 0)
			_cloth(st, foot, Rect2(0.26, 0, 0.22, 1), Color.WHITE, 1)
			_cloth(st, foot, Rect2(0, 0.37, 1, 0.26), Color.WHITE, 1)
			_cloth(st, foot, Rect2(0.315, 0, 0.11, 1), Color("#1B2F66"), 2)
			_cloth(st, foot, Rect2(0, 0.435, 1, 0.13), Color("#1B2F66"), 2)
		"lissabon":
			_cloth(st, foot, Rect2(0, 0, 0.4, 1), Color("#1F7A4D"), 0)
			_cloth(st, foot, Rect2(0.4, 0, 0.6, 1), Color("#C8202B"), 0)
			_cloth(st, foot, Rect2(0.29, 0.33, 0.22, 0.34), Color("#F2C230"), 1)
		"wueste":
			_cloth(st, foot, Rect2(0, 0, 1, 1), Color("#C1272D"), 0)
			var star: PackedVector2Array = []
			for i in range(10):
				var a: float = PI * 0.5 + TAU * float(i) / 10.0
				star.append(Vector2(0.5 * FLAG_W, 0.5 * FLAG_H) + Vector2(cos(a), sin(a)) * (0.33 if i % 2 == 0 else 0.13))
			_shape(st, foot, star, Color("#0F6B3C"))
		"regenwald":
			_cloth(st, foot, Rect2(0, 0.5, 1, 0.5), Color("#F6F4EE"), 0)
			_cloth(st, foot, Rect2(0, 0, 1, 0.5), Color("#1F8A45"), 0)
			var dragon: PackedVector2Array = [] # walking to the left, wing and tail raised
			for p: Vector2 in [Vector2(0.10, 0.62), Vector2(0.20, 0.80), Vector2(0.30, 0.74), Vector2(0.34, 0.60), Vector2(0.44, 0.94), Vector2(0.50, 0.72), Vector2(0.60, 0.88), Vector2(0.62, 0.62), Vector2(0.74, 0.56), Vector2(0.84, 0.82), Vector2(0.94, 0.74), Vector2(0.84, 0.44), Vector2(0.78, 0.14), Vector2(0.66, 0.14), Vector2(0.64, 0.38), Vector2(0.46, 0.38), Vector2(0.42, 0.14), Vector2(0.30, 0.14), Vector2(0.30, 0.42), Vector2(0.14, 0.34), Vector2(0.10, 0.44), Vector2(0.24, 0.54)]:
				dragon.append(p * Vector2(FLAG_W, FLAG_H))
			_shape(st, foot, dragon, Color("#C8202B"))

## Part of the flag in shares of its size, cut into strips so that it can wave. layer: drawn over the others.
static func _cloth(st: SurfaceTool, foot: Vector3, part: Rect2, col: Color, layer: int) -> void:
	var n: int = ceili(part.size.x * 6.0)
	for i in range(n):
		var x0: float = (part.position.x + part.size.x * float(i) / n) * FLAG_W
		var x1: float = (part.position.x + part.size.x * float(i + 1) / n) * FLAG_W
		_shape(st, foot, [Vector2(x0, part.position.y * FLAG_H), Vector2(x1, part.position.y * FLAG_H), Vector2(x1, part.end.y * FLAG_H), Vector2(x0, part.end.y * FLAG_H)], col, layer)

static func _shape(st: SurfaceTool, foot: Vector3, poly: PackedVector2Array, col: Color, layer: int = 1) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	for front: float in ([-1.0, 1.0] if layer > 0 else [0.0]):
		for k: int in tris:
			var p: Vector2 = poly[k]
			st.set_color(col)
			st.set_normal(Vector3(0, 0.5, 0.85))
			st.set_uv(Vector2(0, 2.0 + p.x / FLAG_W * 1.6))
			st.add_vertex(foot + Vector3(p.x, p.y, front * 0.02 * layer))
