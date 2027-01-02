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
		"fern":
			for i in range(7):
				var a: float = TAU * float(i) / 7.0
				_leaf(st, a, 1.5 + 0.3 * float(i % 2), 0.9, Color("#2F7D36") if i % 2 == 0 else Color("#3F9A44"))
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
		# --- Sweden
		"stuga": # small red cottage with white corners
			_house(st, Vector3(5.4, 2.7, 4.4), 2.2, Color("#A23A2A"), Color("#F4EDE0"), Color("#54504C"))
			for x: float in [-2.7, 2.7]:
				for z: float in [-2.2, 2.2]:
					_box(st, _at(x, 1.3, z), Vector3(0.26, 2.8, 0.26), Color("#F4EDE0"))
			_box(st, _at(0, 0.9, 2.9), Vector3(2.4, 0.16, 1.3), WOOD)
			_box(st, _at(1.3, 4.5, -0.6), Vector3(0.6, 1.5, 0.6), Color("#8E8880"))
		"elk":
			_beast(st, Color("#5B4030"), 1.45, 0.72, 2.1, 1.0)
			for side: float in [-1.0, 1.0]: # shovel antlers
				_box(st, _at(side * 0.55, 3.02, 1.52, Vector3(0.25, 0, side * 0.5)), Vector3(0.85, 0.10, 0.55), Color("#D9C7A0"))
				for k in range(3):
					_box(st, _at(side * (0.45 + 0.24 * float(k)), 3.28 + 0.10 * float(k), 1.62, Vector3(0, 0, -side * 0.15)), Vector3(0.09, 0.36, 0.09), Color("#D9C7A0"))
		"elk_sign": # warning sign: red triangle on yellow ground with the animal
			_box(st, _at(0, 1.1, 0), Vector3(0.14, 3.0, 0.14), Color("#8A8F96"))
			_tri(st, Vector3(-1.15, 2.0, 0.09), Vector3(1.15, 2.0, 0.09), Vector3(0, 4.0, 0.09), Color("#C8232C"), Vector3.BACK)
			_tri(st, Vector3(-0.78, 2.2, 0.12), Vector3(0.78, 2.2, 0.12), Vector3(0, 3.56, 0.12), Color("#F7C81E"), Vector3.BACK)
			_box(st, _at(0.02, 2.62, 0.13), Vector3(0.52, 0.24, 0.04), Color("#16181C"))
			_box(st, _at(-0.28, 2.84, 0.13), Vector3(0.20, 0.20, 0.04), Color("#16181C"))
			for x: float in [-0.18, 0.22]:
				_box(st, _at(x, 2.39, 0.13), Vector3(0.08, 0.30, 0.04), Color("#16181C"))
		"maypole": # midsummer pole with leaves and two wreaths
			_cyl(st, _at(0, 4.0, 0), 0.13, 0.10, 8.4, 6, Color("#4C8A3C"), Color("#4C8A3C"))
			_box(st, _at(0, 6.3, 0), Vector3(4.2, 0.20, 0.20), Color("#4C8A3C"))
			for side: float in [-1.0, 1.0]:
				_ring(st, _at(side * 1.75, 5.35, 0), 0.72, 0.13, Color("#5FA046"), Color("#F2D048"))
			_box(st, _at(0.5, 8.0, 0), Vector3(1.0, 0.62, 0.04), Color("#1F5FA8"))
			_box(st, _at(0.5, 8.0, 0), Vector3(1.0, 0.15, 0.06), Color("#FFCC1F"))
		"logs": # timber at the roadside
			for row in range(3):
				for k in range(4 - row):
					_cyl(st, _at((float(k) - 1.5 + float(row) * 0.5) * 0.78, 0.38 + float(row) * 0.66, 0, Vector3(PI * 0.5, 0, 0)), 0.38, 0.38, 4.4, 8, Color("#6B4A30"), Color("#E2BE8C"))
		# --- Wales
		"stonewall": # dry stone wall, 3 m long like a piece of fence
			_box(st, _at(0, 0.25, 0), Vector3(3.1, 1.5, 0.62), Color("#7C7F80"))
			for k in range(9):
				_box(st, _at(-1.36 + 0.34 * float(k), 1.08, 0, Vector3(0, 0, 0.12 * float(k % 3 - 1))), Vector3(0.28, 0.34, 0.60), Color("#9A9C98") if k % 2 == 0 else Color("#686C70"))
			for k in range(6):
				_box(st, _at(-1.2 + 0.48 * float(k), 0.45 + 0.3 * float(k % 2), 0), Vector3(0.42, 0.24, 0.68), Color("#8E918F") if k % 3 else Color("#6F7377"))
		"sheep":
			_box(st, _at(0, 0.72, 0), Vector3(0.72, 0.62, 1.12), Color("#EFEBDF"))
			_box(st, _at(0, 0.98, -0.05), Vector3(0.54, 0.24, 0.86), Color("#FAF7EE"))
			_box(st, _at(0, 0.92, 0.70), Vector3(0.28, 0.32, 0.36), Color("#26262A"))
			for x: float in [-0.22, 0.22]:
				_box(st, _at(x * 1.0, 1.02, 0.66), Vector3(0.22, 0.08, 0.10), Color("#26262A"))
				for z: float in [-0.36, 0.36]:
					_box(st, _at(x, 0.20, z), Vector3(0.12, 0.44, 0.12), Color("#26262A"))
		"cottage": # whitewashed, roof of slate
			_house(st, Vector3(7.0, 2.8, 4.8), 2.4, Color("#EFECE3"), Color("#3E5A4C"), Color("#4C5560"))
			for x: float in [-3.0, 3.0]:
				_box(st, _at(x, 5.0, 0), Vector3(0.9, 1.9, 0.8), Color("#8C8F8D"))
		"castle": # ruin: two towers and a broken wall
			for t: Array in [[-6.0, 9.5, 2.9], [6.5, 6.4, 2.7]]:
				_cyl(st, _at(t[0], t[1] * 0.5 - 0.8, 0), t[2] * 1.08, t[2], t[1] + 1.6, 10, Color("#85857C"), Color("#5D5F59"))
				for k in range(10):
					if k % 2 == 0 and not (t[0] > 0.0 and k > 4):
						var a: float = TAU * float(k) / 10.0
						_box(st, _at(t[0] + cos(a) * t[2] * 0.9, t[1] + 0.5, sin(a) * t[2] * 0.9, Vector3(0, -a, 0)), Vector3(0.7, 1.1, 1.2), Color("#93938A"))
				_box(st, _at(t[0], t[1] * 0.55, t[2] * 1.0), Vector3(0.5, 1.5, 0.35), Color("#23252A"))
			for k in range(5):
				_box(st, _at(-3.2 + 1.7 * float(k), 1.6 - 0.28 * float(k % 3), 0), Vector3(1.75, 5.0 - 0.9 * float(k % 3) - 0.25 * float(k), 1.5), Color("#7B7C74") if k % 2 else Color("#87877E"))
		"oak":
			_cyl(st, _at(0, 1.5, 0), 0.50, 0.30, 3.6, 6, Color("#5C4936"), Color("#5C4936"))
			for c: Array in [[0.0, 5.0, 0.0, 2.5], [1.5, 4.2, 0.6, 1.7], [-1.4, 4.3, -0.5, 1.8], [0.2, 4.0, -1.5, 1.5], [0.1, 6.3, 0.2, 1.6]]:
				_cyl(st, _at(c[0], c[1] - float(c[3]) * 0.28, c[2]), float(c[3]) * 0.72, c[3], float(c[3]) * 0.56, 8, Color("#2F5E33"), Color("#3B7340"))
				_cyl(st, _at(c[0], c[1] + float(c[3]) * 0.30, c[2]), c[3], float(c[3]) * 0.48, float(c[3]) * 0.6, 8, Color("#3B7340"), Color("#5A9650"))
		"gorse": # yellow flowering bush
			for c: Array in [[0.0, 0.45, 0.0, 0.85], [0.75, 0.35, 0.2, 0.6], [-0.6, 0.35, -0.3, 0.65]]:
				_cyl(st, _at(c[0], c[1], c[2]), c[3], float(c[3]) * 0.55, float(c[3]) * 1.1, 6, Color("#3F6B34"), Color("#E9C52E"))
		"phonebox":
			_box(st, _at(0, 1.25, 0), Vector3(1.05, 2.7, 1.05), Color("#C4202B"))
			_box(st, _at(0, 2.72, 0), Vector3(0.85, 0.22, 0.85), Color("#C4202B"))
			for r in range(4):
				_box(st, _at(0, 0.62 + 0.44 * float(r), 0), Vector3(0.72, 0.34, 1.09), Color("#BFD6DE"))
				_box(st, _at(0, 0.62 + 0.44 * float(r), 0), Vector3(1.09, 0.34, 0.72), Color("#BFD6DE"))
			_box(st, _at(0, 2.46, 0), Vector3(0.80, 0.18, 1.09), Color("#F4EFE2"))
		# --- Lisbon
		"casa_a":
			_casa(st, Vector3(7.4, 5.6, 7.0), Color("#F3E7CF"), Color("#3F6FA3"), 2)
		"casa_b":
			_casa(st, Vector3(6.2, 6.4, 7.0), Color("#D9AE5A"), Color("#F3ECDC"), 2)
		"casa_c": # covered with blue tiles
			_casa(st, Vector3(6.8, 5.2, 7.0), Color("#6F9FC4"), Color("#F7F3E8"), 2)
			for x in range(6):
				for y in range(4):
					if (x + y) % 2 == 0:
						_box(st, _at(-2.85 + 1.14 * float(x), 0.9 + 1.2 * float(y), 3.5), Vector3(0.55, 0.55, 0.05), Color("#DCEAF3"))
		"casa_d":
			_casa(st, Vector3(8.0, 4.6, 7.0), Color("#CF8E7E"), Color("#F1E8DA"), 2)
			_box(st, _at(0, 2.45, 4.0, Vector3(0.35, 0, 0)), Vector3(4.6, 0.1, 1.5), Color("#F4EFE2")) # awning of a café
			for x: float in [-1.5, 0.0, 1.5]:
				_box(st, _at(x, 2.47, 4.0, Vector3(0.35, 0, 0)), Vector3(0.7, 0.12, 1.52), Color("#C23B34"))
		"bloco_a":
			_bloco(st, Vector3(9.5, 7.0, 8.5), Color("#DDD3C0"))
		"bloco_b":
			_bloco(st, Vector3(9.0, 8.6, 9.0), Color("#D2B88A"))
		"bloco_c":
			_bloco(st, Vector3(9.8, 6.2, 8.0), Color("#C9A093"))
		"igreja": # white church with two towers and a dome
			_house_at(st, _at(0, -2.0, -1.5, Vector3(0, PI * 0.5, 0)), Vector3(11.0, 9.5, 7.4), 2.4, Color("#F6F1E4"), Color("#B9573A"))
			for s: float in [-1.0, 1.0]:
				_box(st, _at(s * 4.1, 4.6, 3.4), Vector3(2.7, 13.2, 2.7), Color("#F8F4EA"))
				_box(st, _at(s * 4.1, 9.0, 3.4), Vector3(1.0, 1.9, 2.8), Color("#3A3F48"))
				_cyl(st, _at(s * 4.1, 12.2, 3.4), 1.6, 0.1, 2.2, 8, Color("#DAD3C2"), Color("#DAD3C2"))
			_box(st, _at(0, 1.3, 4.1), Vector3(1.9, 3.4, 0.3), Color("#7A4A2E"))
			_cyl(st, _at(0, 10.6, -3.4), 2.9, 2.6, 2.4, 10, Color("#F8F4EA"), Color("#F8F4EA"))
			_cyl(st, _at(0, 12.9, -3.4), 2.7, 0.5, 2.4, 10, Color("#E4DDCB"), Color("#F8F4EA"))
		"laranja": # orange tree
			_cyl(st, _at(0, 0.9, 0), 0.20, 0.15, 2.0, 6, Color("#6E5236"), Color("#6E5236"))
			_cyl(st, _at(0, 2.25, 0), 1.0, 1.55, 1.0, 8, Color("#3E6E34"), Color("#3E6E34"))
			_cyl(st, _at(0, 3.35, 0), 1.55, 0.55, 1.3, 8, Color("#4C8440"), Color("#5A964B"))
			for i in range(9):
				var a: float = TAU * float(i) / 9.0
				_box(st, _at(cos(a) * 1.42, 2.5 + 0.55 * float(i % 3), sin(a) * 1.42), Vector3(0.26, 0.26, 0.26), Color("#F08A24"))
		"tram": # old yellow tram, seen from the side
			_box(st, _at(0, 1.35, 0), Vector3(7.2, 1.3, 2.3), Color("#F2B824"))
			_box(st, _at(0, 2.45, 0), Vector3(7.0, 0.95, 2.2), Color("#F8F2E2"))
			for x in range(6):
				_box(st, _at(-2.75 + 1.1 * float(x), 2.45, 0), Vector3(0.82, 0.72, 2.26), Color("#2B3A48"))
			_box(st, _at(0, 2.45, 0), Vector3(7.06, 0.72, 1.7), Color("#2B3A48"))
			_box(st, _at(0, 3.05, 0), Vector3(7.3, 0.26, 2.4), Color("#E9E2D0"))
			_box(st, _at(0, 3.30, 0), Vector3(3.6, 0.28, 1.2), Color("#CFC7B4"))
			_box(st, _at(0, 0.50, 0), Vector3(5.6, 0.5, 1.9), Color("#2B2F38"))
			_box(st, _at(0, 1.02, 0), Vector3(7.26, 0.16, 2.36), Color("#B5322B"))
			for s: float in [-1.0, 1.0]:
				_box(st, _at(s * 3.62, 1.45, 0), Vector3(0.1, 0.34, 0.34), Color("#FFF4D4"))
			_box(st, _at(0.6, 3.95, 0, Vector3(0, 0, 0.9)), Vector3(1.7, 0.07, 0.07), Color("#2B2F38"))
		"estatua": # monument in the middle of a square
			_cyl(st, _at(0, 0.45, 0), 2.45, 2.45, 0.9, 16, Color("#EDE6D6"), Color("#F6F1E4"))
			_cyl(st, _at(0, 1.05, 0), 1.75, 1.6, 0.5, 12, Color("#DDD4C0"), Color("#EDE6D6"))
			_box(st, _at(0, 2.5, 0), Vector3(1.5, 2.6, 1.5), Color("#F3ECDC"))
			_box(st, _at(0, 3.9, 0), Vector3(1.9, 0.25, 1.9), Color("#E2D9C6"))
			_cyl(st, _at(0, 4.75, 0), 0.42, 0.30, 1.5, 7, Color("#4F7F6C"), Color("#4F7F6C"))
			_box(st, _at(0, 5.72, 0), Vector3(0.36, 0.42, 0.36), Color("#5C8F7B"))
			_box(st, _at(0.45, 5.55, 0.1, Vector3(0, 0, -0.9)), Vector3(0.18, 0.95, 0.18), Color("#4F7F6C"))
		"barco": # sailing boat
			_box(st, _at(0, 0.35, 0), Vector3(1.9, 0.9, 5.6), Color("#F4EFE2"))
			_box(st, _at(0, 0.66, 0), Vector3(2.0, 0.22, 5.8), Color("#B5322B"))
			_box(st, _at(0, 4.0, 0.4), Vector3(0.13, 7.0, 0.13), Color("#8A6B45"))
			_tri(st, Vector3(0.05, 1.5, 0.2), Vector3(0.05, 7.2, 0.3), Vector3(0.05, 1.5, -2.9), Color("#FBF7EC"), Vector3.RIGHT)
			_tri(st, Vector3(0.05, 1.5, 0.6), Vector3(0.05, 6.4, 0.5), Vector3(0.05, 1.5, 2.9), Color("#E9B44C"), Vector3.RIGHT)
		"ponte": # long red suspension bridge far out on the river
			var red := Color("#B8402F")
			_box(st, _at(0, 15.0, 0), Vector3(5.0, 1.1, 260.0), red)
			for z: float in [-62.0, 62.0]:
				for x: float in [-2.7, 2.7]:
					_box(st, _at(x, 20.0, z), Vector3(1.3, 42.0, 1.8), red)
				for y: float in [24.0, 32.0, 40.0]:
					_box(st, _at(0, y, z), Vector3(5.6, 1.0, 1.4), red)
				_box(st, _at(0, 1.0, z), Vector3(9.0, 4.0, 7.0), Color("#CFC7B4"))
			for x: float in [-2.6, 2.6]:
				for i in range(26):
					var z0: float = -130.0 + 10.0 * float(i)
					var at := func(z: float) -> float:
						return 17.0 + 24.0 * pow(absf(z) / 62.0, 2.0) if absf(z) <= 62.0 else lerpf(41.0, 16.0, (absf(z) - 62.0) / 68.0)
					var y0: float = at.call(z0)
					var y1: float = at.call(z0 + 10.0)
					_box(st, _at(x, (y0 + y1) * 0.5, z0 + 5.0, Vector3(-atan2(y1 - y0, 10.0), 0, 0)), Vector3(0.45, 0.45, sqrt(100.0 + (y1 - y0) * (y1 - y0))), red)
					_box(st, _at(x, (y0 + 15.0) * 0.5, z0), Vector3(0.18, maxf(y0 - 15.0, 0.1), 0.18), red.lightened(0.15))
		"pole_lissabon":
			_cyl(st, _at(0, 0.5, 0), 0.16, 0.13, 1.1, 7, Color("#F4EFE2"), Color("#C23B34"))
		# --- Morocco
		"palm":
			var top := Vector3.ZERO
			for i in range(5): # slightly bent trunk
				_cyl(st, _at(0.05 * float(i * i), 0.7 + 1.35 * float(i), 0, Vector3(0, 0, -0.05 * float(i))), 0.30 - 0.03 * float(i), 0.25 - 0.03 * float(i), 1.42, 6, Color("#8A6B45") if i % 2 else Color("#7A5C3A"), Color("#8A6B45"))
				top = Vector3(0.05 * float(i * i) + 0.1, 1.4 + 1.35 * float(i), 0)
			for i in range(9):
				_frond(st, top, TAU * float(i) / 9.0, 3.1 + 0.4 * float(i % 2), 0.9 if i % 2 else 0.35, Color("#4E8A3A") if i % 2 else Color("#6BA145"))
			for i in range(4):
				_cyl(st, _at(top.x + 0.28 * cos(float(i) * 1.6), top.y - 0.35, 0.28 * sin(float(i) * 1.6)), 0.07, 0.16, 0.42, 5, Color("#C9792B"), Color("#C9792B"))
		"argan": # thorny tree with goats standing in it
			_cyl(st, _at(0, 1.0, 0), 0.42, 0.26, 2.6, 6, Color("#7B6246"), Color("#7B6246"))
			for c: Array in [[0.0, 3.1, 0.0, 2.1], [1.5, 2.7, 0.5, 1.3], [-1.4, 2.8, -0.4, 1.4]]:
				_cyl(st, _at(c[0], c[1], c[2]), float(c[3]), float(c[3]) * 0.72, 1.0, 8, Color("#6E7B3A"), Color("#8C9A4C"))
			for g: Array in [[0.2, 3.62, 0.3, 0.4, "#F2ECE0"], [1.6, 3.22, 0.6, 2.2, "#3A2F2A"], [-1.5, 3.32, -0.4, -1.1, "#C99A66"]]:
				_goat(st, _at(g[0], g[1], g[2], Vector3(0, g[3], 0)), Color(str(g[4])))
		"goat":
			_goat(st, Transform3D.IDENTITY, Color("#D9CDB8"))
		"kasbah": # mud-brick castle with tapering corner towers
			var clay := Color("#C27A4B")
			_box(st, _at(0, 2.4, 0), Vector3(10.0, 6.4, 7.0), clay)
			for x: float in [-5.0, 5.0]:
				for z: float in [-3.5, 3.5]:
					_cyl(st, _at(x, 3.8, z, Vector3(0, PI * 0.25, 0)), 1.75, 1.25, 9.2, 4, clay.lightened(0.07), Color("#8F5230"))
					for k in range(4):
						_box(st, _at(x + (0.72 if k < 2 else -0.72), 8.75, z + (0.72 if k % 2 else -0.72)), Vector3(0.5, 0.8, 0.5), Color("#E3B483"))
			for k in range(6):
				_box(st, _at(-3.2 + 1.28 * float(k), 5.9, 3.35), Vector3(0.62, 0.7, 0.35), Color("#E3B483"))
			_box(st, _at(0, 1.3, 3.55), Vector3(2.2, 3.4, 0.14), Color("#5B3A22"))
			_box(st, _at(0, 3.25, 3.58), Vector3(2.8, 0.45, 0.16), Color("#2D6FA8"))
			for x: float in [-3.1, 3.1]:
				_box(st, _at(x, 3.6, 3.55), Vector3(0.6, 1.1, 0.14), Color("#3A2417"))
		"berber": # low nomad tent of dark wool with colored stripes
			var ends: Array[Vector3] = [Vector3(-3.4, 0.5, 2.2), Vector3(3.4, 0.5, 2.2), Vector3(3.4, 0.2, -2.4), Vector3(-3.4, 0.2, -2.4)]
			for side: float in [-1.0, 1.0]:
				var a: Vector3 = ends[0] if side > 0.0 else ends[3]
				var b: Vector3 = ends[1] if side > 0.0 else ends[2]
				for k in range(6): # stripes along the roof
					var x0: float = lerpf(-3.4, 3.4, float(k) / 6.0)
					var x1: float = lerpf(-3.4, 3.4, float(k + 1) / 6.0)
					_quad(st, Vector3(x0, a.y, a.z), Vector3(x1, b.y, b.z), Vector3(x1 * 0.62, 2.35, 0), Vector3(x0 * 0.62, 2.35, 0), [Color("#3B2A24"), Color("#A8402E"), Color("#3B2A24"), Color("#E0B65A")][k % 4], Vector3(0, 1, side))
			for x: float in [-2.1, 2.1]:
				_cyl(st, _at(x, 1.2, 0), 0.07, 0.07, 2.5, 5, WOOD, WOOD)
			_box(st, _at(0, 0.10, 2.6), Vector3(2.6, 0.12, 1.5), Color("#B23A2E"))
			_box(st, _at(0, 0.14, 2.6), Vector3(1.7, 0.10, 0.8), Color("#E6C46A"))
		"camel":
			_beast(st, Color("#C79A62"), 1.55, 0.66, 2.0, 1.35)
			_cyl(st, _at(0, 2.35, -0.1), 0.42, 0.14, 0.75, 7, Color("#B98A54"), Color("#B98A54"))
			_box(st, _at(0, 1.95, -0.1), Vector3(0.80, 0.55, 0.85), Color("#B23A3A"))
			_box(st, _at(0, 1.70, -0.1), Vector3(0.83, 0.12, 0.88), Color("#E6C46A"))
		# --- Norway
		"stave": # stave church: three roofs above each other, black with tar
			var tar := Color("#4A3022")
			_house(st, Vector3(7.6, 2.6, 6.0), 2.2, tar, Color("#C98B3A"), SNOW)
			_house_at(st, _at(0, 4.2, 0), Vector3(5.2, 1.5, 3.8), 1.9, tar.lightened(0.05), SNOW)
			_house_at(st, _at(0, 7.0, 0), Vector3(2.6, 1.3, 2.2), 1.6, tar.lightened(0.08), SNOW)
			_cyl(st, _at(0, 11.3, 0), 0.85, 0.05, 3.2, 4, SNOW, SNOW)
			for x: float in [-4.1, 4.1]: # dragon heads on the gables
				_box(st, _at(x, 5.3, 0, Vector3(0, 0, -signf(x) * 0.7)), Vector3(0.22, 1.5, 0.22), Color("#C98B3A"))
		"rorbu": # fisherman's cabin
			_house(st, Vector3(5.6, 2.6, 4.4), 2.3, Color("#B3352B"), Color("#F8F2E4"), SNOW)
			_box(st, _at(0, 0.35, 2.9), Vector3(5.6, 0.18, 1.5), WOOD)
			glow_col = Color("#FFC36B")
			for x: float in [-1.57, 1.57]:
				_box(glow, _at(x, 1.40, 2.27), Vector3(0.9, 0.95, 0.08), glow_col)
		"reindeer":
			_beast(st, Color("#8C7663"), 1.05, 0.52, 1.5, 0.9)
			_box(st, _at(0, 1.18, 0.62), Vector3(0.56, 0.42, 0.34), Color("#E6DFD2"))
			for side: float in [-1.0, 1.0]:
				_box(st, _at(side * 0.30, 2.28, 0.95, Vector3(-0.35, 0, -side * 0.45)), Vector3(0.07, 0.95, 0.07), Color("#CDB893"))
				_box(st, _at(side * 0.48, 2.50, 1.10, Vector3(0.5, 0, -side * 0.2)), Vector3(0.06, 0.50, 0.06), Color("#CDB893"))
		"cairn":
			for k in range(5):
				_cyl(st, _at(0.05 * float(k % 2), 0.2 + 0.36 * float(k), 0, Vector3(0, float(k), 0)), 0.85 - 0.15 * float(k), 0.80 - 0.15 * float(k), 0.34, 7, Color("#6E747C") if k % 2 else Color("#858B93"), SNOW)
		# --- beside the road
		"platform": # for spectators behind the guard rail
			_box(st, _at(0, 0, 0), Vector3(6.6, 0.22, 2.0), Color("#B98F5C"))
			for x: float in [-3.1, 0.0, 3.1]:
				for z: float in [-0.85, 0.85]:
					_box(st, _at(x, -2.0, z), Vector3(0.18, 4.0, 0.18), WOOD_DARK)
				_box(st, _at(x, 0.65, -0.95), Vector3(0.12, 1.2, 0.12), WOOD)
			_box(st, _at(0, 1.2, -0.95), Vector3(6.4, 0.12, 0.12), WOOD)
			_box(st, _at(0, -0.45, 1.01), Vector3(6.6, 0.62, 0.05), Color("#D9422C"))
			for x: float in [-2.2, 0.0, 2.2]:
				_box(st, _at(x, -0.45, 1.03), Vector3(1.1, 0.62, 0.05), Color("#F5EFE0"))
		"service_a", "service_b", "service_c": # van of a rally team with its awning, tyres and tools
			var team: Color = { "service_a": Color("#2F6FB5"), "service_b": Color("#D9422C"), "service_c": Color("#E3A72B") }[kind]
			_van(st, _at(-3.1, 0, 0.2), Color("#F1EDE4"), team)
			for x: float in [-1.4, 3.6]:
				for z: float in [-2.3, 2.3]:
					_box(st, _at(x, 1.35, z), Vector3(0.1, 2.7, 0.1), Color("#8D9298"))
			for k in range(4):
				_box(st, _at(-0.775 + 1.25 * float(k), 2.78, 0), Vector3(1.25, 0.14, 4.9), team if k % 2 == 0 else Color("#F5EFE0"))
			_box(st, _at(1.1, 0.07, 0), Vector3(4.6, 0.06, 4.2), Color("#3A3F46"))
			_box(st, _at(0.2, 0.55, -1.7), Vector3(1.9, 0.9, 0.7), team.darkened(0.25))
			for k in range(6):
				_cyl(st, _at(2.9, 0.22 + 0.26 * float(k % 3), -1.6 + 0.95 * float(k / 3)), 0.42, 0.42, 0.24, 10, Color("#22252A"), Color("#4A4E55"))
		"van":
			_van(st, Transform3D.IDENTITY, Color("#E8E2D4"), Color("#3C8C6E"))
		"plinth": # stone terrace, one metre on each side, scaled to what stands on it
			_box(st, Transform3D.IDENTITY, Vector3.ONE, Color("#8E877B"))
		"bunting": # little flags across the road, 12 m wide
			for x: float in [-6.0, 6.0]:
				_box(st, _at(x, 2.6, 0), Vector3(0.16, 7.2, 0.16), Color("#F5EFE0"))
			var cols: Array[Color] = [Color("#D9422C"), Color("#F5EFE0"), Color("#2F6FB5"), Color("#E3A72B")]
			for k in range(14):
				var x0: float = -6.0 + 12.0 * float(k) / 14.0
				var x1: float = x0 + 12.0 / 14.0
				var y0: float = 6.1 - 0.9 * (1.0 - pow(x0 / 6.0, 2.0))
				var y1: float = 6.1 - 0.9 * (1.0 - pow(x1 / 6.0, 2.0))
				_tri(st, Vector3(x0 + 0.08, y0, 0), Vector3(x1 - 0.08, y1, 0), Vector3((x0 + x1) * 0.5, minf(y0, y1) - 0.75, 0.25), cols[k % 4], Vector3(0, 0, 1))
		"pole_sonnenwald":
			_pole(st, 1.5, 0.08, Color("#F07A1E"), Color("#F7F4EC"))
		"pole_regenwald":
			_pole(st, 1.3, 0.11, Color("#F7F4EC"), Color("#D8262C"))
		"pole_wueste": # whitewashed stones
			for k in range(3):
				_cyl(st, _at(0, -0.48 + 0.36 * float(k), 0, Vector3(0, float(k), 0)), 0.38 - 0.09 * float(k), 0.33 - 0.09 * float(k), 0.35, 6, [Color("#F7F4EC"), Color("#D8262C"), Color("#F7F4EC")][k], Color("#F7F4EC"))
		"jump_flag": # beside the crest of a ramp of sand
			_pole(st, 3.4, 0.07, Color("#F7F4EC"), Color("#D8262C"))
			_tri(st, Vector3(0.05, 2.85, 0), Vector3(0.05, 1.85, 0), Vector3(1.55, 2.35, 0.1), Color("#E02A2A"), Vector3(0, 0, 1))
			_tri(st, Vector3(0.05, 2.85, -0.02), Vector3(0.05, 1.85, -0.02), Vector3(1.55, 2.35, 0.08), Color("#E02A2A"), Vector3(0, 0, -1))
		"pole_schneenacht":
			_pole(st, 2.6, 0.08, Color("#D8262C"), Color("#15171C"))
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

## Town house: tiled roof, windows with balconies on the front (+Z), plain sides.
static func _casa(st: SurfaceTool, size: Vector3, wall: Color, trim: Color, floors: int) -> void:
	var z: float = size.z * 0.5
	_box(st, _at(0, size.y * 0.5 - 0.3, 0), size + Vector3(0, 0.6, 0), wall)
	_box(st, _at(0, 0.3, 0), Vector3(size.x + 0.08, 0.7, size.z + 0.08), trim.darkened(0.12))
	_box(st, _at(0, size.y + 0.05, 0), Vector3(size.x + 0.4, 0.22, size.z + 0.4), trim)
	_hip_roof(st, size, 1.35)
	var high: float = (size.y - 0.5) / float(floors)
	for f in range(floors):
		for c: float in [-0.31, 0.0, 0.31]:
			var y: float = 0.45 + high * (float(f) + 0.48)
			if f == 0 and c == 0.0:
				_box(st, _at(0, 1.1, z + 0.04), Vector3(1.15, 2.1, 0.1), Color("#4D6B4A"))
				continue
			_box(st, _at(c * size.x, y, z + 0.03), Vector3(1.25, high * 0.66, 0.08), trim)
			_box(st, _at(c * size.x, y, z + 0.06), Vector3(0.9, high * 0.56, 0.08), Color("#33424F"))
		if f > 0: # balcony
			_box(st, _at(0, 0.45 + high * float(f) + 0.12, z + 0.36), Vector3(size.x * 0.86, 0.12, 0.72), trim)
			_box(st, _at(0, 0.45 + high * float(f) + 0.72, z + 0.70), Vector3(size.x * 0.86, 0.07, 0.07), Color("#2B2F38"))
			for k in range(7):
				_box(st, _at(size.x * 0.43 * (float(k) / 3.0 - 1.0), 0.45 + high * float(f) + 0.42, z + 0.70), Vector3(0.05, 0.6, 0.05), Color("#2B2F38"))

## House of the back rows, drawn by the hundred: every bar through it makes two windows.
static func _bloco(st: SurfaceTool, size: Vector3, wall: Color) -> void:
	_box(st, _at(0, size.y * 0.5 - 2.0, 0), size + Vector3(0, 4.0, 0), wall)
	_hip_roof(st, size, 1.6)
	var floors: int = int(size.y / 2.7)
	for f in range(floors):
		var y: float = 1.5 + 2.7 * float(f)
		for k: float in [-0.27, 0.27]:
			_box(st, _at(k * size.x, y, 0), Vector3(1.1, 1.35, size.z + 0.08), Color("#4A5660"))
			_box(st, _at(0, y, k * size.z), Vector3(size.x + 0.08, 1.35, 1.1), Color("#4A5660"))

static func _hip_roof(st: SurfaceTool, size: Vector3, high: float) -> void:
	var x: float = size.x * 0.5 + 0.35
	var z: float = size.z * 0.5 + 0.35
	var y: float = size.y + 0.12
	var ridge: float = maxf(x - z * 0.8, 0.4)
	var col := Color("#A4583E")
	var a := Vector3(-ridge, y + high, 0)
	var b := Vector3(ridge, y + high, 0)
	for s: float in [-1.0, 1.0]:
		_tri(st, Vector3(-x, y, s * z), Vector3(x, y, s * z), b, col, Vector3(0, 1, s))
		_tri(st, Vector3(-x, y, s * z), b, a, col, Vector3(0, 1, s))
		_tri(st, Vector3(s * x, y, -z), Vector3(s * x, y, z), b if s > 0.0 else a, col.darkened(0.10), Vector3(s, 1, 0))

static func _house_at(st: SurfaceTool, xf: Transform3D, size: Vector3, roof_h: float, wall: Color, roof: Color) -> void:
	_box(st, xf * _at(0, size.y * 0.5, 0), size, wall)
	var z: float = size.z * 0.5
	for s: float in [-1.0, 1.0]:
		_tri(st, xf * Vector3(s * size.x * 0.5, size.y, -z), xf * Vector3(s * size.x * 0.5, size.y, z), xf * Vector3(s * size.x * 0.5, size.y + roof_h, 0), wall, Vector3(s, 0, 0))
		var run: float = sqrt(roof_h * roof_h + z * z) + 0.6
		_box(st, xf * _at(0, size.y + roof_h * 0.5 - 0.05, s * z * 0.5, Vector3(s * atan2(roof_h, z), 0, 0)) * _at(0, 0.14, s * 0.22), Vector3(size.x + 0.9, 0.26, run), roof)

## Four-legged animal looking along +Z. tall: height of the belly, wide, long: trunk, neck: length of the neck
static func _beast(st: SurfaceTool, col: Color, tall: float, wide: float, long: float, neck: float) -> void:
	_box(st, _at(0, tall + 0.10 * long, 0), Vector3(wide, 0.38 * long, long), col)
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.40, 0.40]:
			_box(st, _at(x * wide, tall * 0.5 - 0.15, z * long), Vector3(0.17, tall + 0.3, 0.19), col.darkened(0.25))
	var root := Vector3(0, tall + 0.2 * long, long * 0.45)
	var head := root + Vector3(0, neck * 0.75, neck * 0.55)
	_box(st, Transform3D(Basis.from_euler(Vector3(0.63, 0, 0)), (root + head) * 0.5), Vector3(wide * 0.42, neck + 0.25, wide * 0.5), col)
	_box(st, Transform3D(Basis.from_euler(Vector3(0.25, 0, 0)), head + Vector3(0, 0.06, 0.22)), Vector3(wide * 0.42, 0.34, 0.74), col.lightened(0.05))
	for side: float in [-1.0, 1.0]:
		_box(st, _at(side * wide * 0.30, head.y + 0.22, head.z - 0.02), Vector3(0.16, 0.20, 0.08), col.darkened(0.1))
	_box(st, _at(0, tall + 0.16 * long, -long * 0.53), Vector3(0.12, 0.45, 0.12), col.darkened(0.2))

static func _goat(st: SurfaceTool, xf: Transform3D, col: Color) -> void:
	_box(st, xf * _at(0, 0.62, 0), Vector3(0.36, 0.40, 0.86), col)
	_box(st, xf * _at(0, 0.98, 0.52), Vector3(0.20, 0.26, 0.38), col.darkened(0.12))
	for x: float in [-0.13, 0.13]:
		_box(st, xf * _at(x * 0.6, 1.20, 0.40, Vector3(-0.5, 0, 0)), Vector3(0.05, 0.28, 0.05), Color("#5A4A3A"))
		for z: float in [-0.32, 0.32]:
			_box(st, xf * _at(x, 0.22, z), Vector3(0.09, 0.46, 0.09), col.darkened(0.25))

## Hanging palm leaf from the top of the trunk outwards
static func _frond(st: SurfaceTool, foot: Vector3, a: float, length: float, rise: float, col: Color) -> void:
	var d := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-d.z, 0, d.x) * 0.42
	var mid := foot + d * length * 0.5 + Vector3(0, rise, 0)
	var tip := foot + d * length + Vector3(0, rise - 1.5, 0)
	_tri(st, foot, mid - side, mid + side, col, Vector3.UP)
	_tri(st, mid - side, tip, mid + side, col.darkened(0.12), Vector3.UP + d)

static func _ring(st: SurfaceTool, xf: Transform3D, radius: float, thick: float, col: Color, spots: Color) -> void:
	for i in range(10):
		var a: float = TAU * (float(i) + 0.5) / 10.0
		_box(st, xf * Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * radius), Vector3(thick, radius * 0.66, thick), spots if i % 5 == 0 else col)

## Marker at the edge of stretches without guard rail; the origin is its center like with all movable things
## Nose along +Z.
static func _van(st: SurfaceTool, at: Transform3D, body: Color, stripe: Color) -> void:
	_box(st, at * _at(0, 1.35, -0.5), Vector3(2.0, 1.9, 3.6), body)
	_box(st, at * _at(0, 0.95, 1.9), Vector3(2.0, 1.1, 1.3), body)
	_box(st, at * _at(0, 1.75, 1.42, Vector3(-0.5, 0, 0)), Vector3(1.8, 0.95, 0.12), Color("#2A3440"))
	_box(st, at * _at(0, 1.2, -0.5), Vector3(2.06, 0.34, 3.5), stripe)
	for x: float in [-0.95, 0.95]:
		for z: float in [-1.5, 1.7]:
			_cyl(st, at * _at(x, 0.42, z, Vector3(0, 0, PI * 0.5)), 0.42, 0.42, 0.3, 10, Color("#1E2126"), Color("#7C828A"))

static func _pole(st: SurfaceTool, tall: float, r: float, col: Color, band: Color) -> void:
	for k in range(5):
		_cyl(st, _at(0, -0.56 + tall * (float(k) + 0.5) / 5.0, 0), r, r, tall / 5.0, 6, band if k % 2 else col, col)
