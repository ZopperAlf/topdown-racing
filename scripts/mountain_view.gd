class_name MountainView
extends Node3D

## Everything that can be seen from a mountain road beyond its own terrain: the valley with fields, woods and villages
## far below, three mountain ranges and low clouds. The nearest range is lower than the summit, so the player
## climbs past it. Fades into the haze by itself because the scene fog would swallow it completely.

const FLOOR := -34.0 # height of the valley; the road starts at 0
const LOOKS := {
	"sonnenwald": { "fields": ["#6E7A35", "#8C8A3C", "#A98F42", "#566B33"], "rock": "#6B6652", "high": "#8A8271", "snow": 0.92, "wood": "#39502C", "clouds": 34 },
	"regenwald": { "fields": ["#2F5A36", "#3C6B3B", "#28502F", "#4B7440"], "rock": "#35543E", "high": "#557060", "snow": 9.0, "wood": "#1F4229", "clouds": 52 },
	"wueste": { "fields": ["#C2854A", "#B87640", "#CC9556", "#A9683A"], "rock": "#A65A35", "high": "#C67E4C", "snow": 9.0, "wood": "#7C7440", "clouds": 0 },
	"schneenacht": { "fields": ["#5E7045", "#73804F", "#81885A", "#4E643F"], "rock": "#58616C", "high": "#77828E", "snow": 0.50, "wood": "#2C4636", "clouds": 40 },
}
const SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
uniform vec3 haze : source_color = vec3(0.7);
uniform vec3 light_col : source_color = vec3(1.0);
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.4);
uniform float thick = 0.0011;
varying float fade;
varying vec3 nrm;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fade = 1.0 - exp(-max(distance(w, CAMERA_POSITION_WORLD) - 60.0, 0.0) * thick);
	nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float l = 0.50 + 0.50 * max(dot(nrm, sun_dir), 0.0);
	ALBEDO = mix(COLOR.rgb * light_col * l, haze, clamp(fade, 0.0, 1.0));
}
"""

var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()

func setup(bounds: Rect2, top: float, biome: String, cliff: float, p_seed: int) -> void:
	_rng.seed = p_seed
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = SHADER
	var look: Dictionary = LOOKS[biome]
	var mid: Vector2 = bounds.get_center()
	var half: Vector2 = bounds.size * 0.5
	_add_valley(mid, look)
	# gap to the road, height as share of the summit
	for range_def: Array in [[260.0, 0.52, 0.20], [460.0, 0.88, 0.28], [740.0, 1.30, 0.34]]:
		_add_range(mid, half, float(range_def[0]), top * float(range_def[1]), float(range_def[2]), look, top)
	_add_valley_life(bounds, cliff, look)
	_add_clouds(bounds, cliff, top, int(look["clouds"]))

func set_light(haze: Color, light: Color, sun: Vector3, fog_density: float) -> void:
	_mat.set_shader_parameter("haze", haze)
	_mat.set_shader_parameter("light_col", light)
	_mat.set_shader_parameter("sun_dir", sun)
	set_fog(fog_density)

func set_fog(fog_density: float) -> void:
	_mat.set_shader_parameter("thick", 0.0006 + maxf(fog_density - 0.001, 0.0) * 0.85)

func _add_mesh(st: SurfaceTool) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	# Always facing up, so that the light fits
	var up: bool = (c - a).cross(b - a).y >= 0.0
	st.set_color(col)
	for v: Vector3 in ([a, b, c] if up else [a, c, b]):
		st.add_vertex(v)

func _add_valley(mid: Vector2, look: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	const CELLS := 34
	const SIZE := 2600.0
	var grid: Array[Vector3] = []
	for j in range(CELLS + 1):
		for i in range(CELLS + 1):
			var jitter := Vector2(_rng.randf_range(-20.0, 20.0), _rng.randf_range(-20.0, 20.0))
			grid.append(Vector3(mid.x + (float(i) / CELLS - 0.5) * SIZE + jitter.x, FLOOR - 3.0 + _rng.randf_range(-2.0, 2.0), mid.y + (float(j) / CELLS - 0.5) * SIZE + jitter.y))
	for j in range(CELLS):
		for i in range(CELLS):
			var k: int = j * (CELLS + 1) + i
			var col := Color(str((look["fields"] as Array)[_rng.randi() % 4])) * _rng.randf_range(0.9, 1.1)
			_tri(st, grid[k], grid[k + 1], grid[k + CELLS + 2], col)
			_tri(st, grid[k], grid[k + CELLS + 2], grid[k + CELLS + 1], col)
	_add_mesh(st)

func _add_range(mid: Vector2, half: Vector2, gap: float, height: float, rough: float, look: Dictionary, top: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	const N := 84
	var foot: Array[Vector3] = []
	var flank: Array[Vector3] = []
	var ridge: Array[Vector3] = []
	var wave: float = _rng.randf() * TAU
	for i in range(N):
		var ang: float = TAU * (float(i) + _rng.randf_range(-0.25, 0.25)) / N
		var dir := Vector2(cos(ang), sin(ang))
		var at := func(g: float) -> Vector2: return mid + Vector2(dir.x * (half.x + g), dir.y * (half.y + g))
		# Broad massifs with single peaks on them
		var h: float = height * (0.80 + 0.20 * sin(ang * 3.0 + wave) + (rough if i % 3 == 0 else -rough * 0.5) * _rng.randf_range(0.4, 1.0))
		var a: Vector2 = at.call(gap - 105.0)
		var b: Vector2 = at.call(gap - 45.0 + _rng.randf_range(-18.0, 18.0))
		var c: Vector2 = at.call(gap + _rng.randf_range(-15.0, 15.0))
		foot.append(Vector3(a.x, FLOOR - 8.0, a.y))
		flank.append(Vector3(b.x, FLOOR + (h - FLOOR) * _rng.randf_range(0.36, 0.56), b.y))
		ridge.append(Vector3(c.x, h, c.y))
	var rock := Color(str(look["rock"]))
	var high := Color(str(look["high"]))
	var wood := Color(str(look["wood"]))
	var snow_y: float = top * float(look["snow"])
	for i in range(N):
		var j: int = (i + 1) % N
		for t: Array in [[foot[i], foot[j], flank[j]], [foot[i], flank[j], flank[i]], [flank[i], flank[j], ridge[j]], [flank[i], ridge[j], ridge[i]]]:
			var y: float = ((t[0] as Vector3).y + (t[1] as Vector3).y + (t[2] as Vector3).y) / 3.0
			var col: Color = wood.lerp(rock, smoothstep(0.1, 0.4, y / top)).lerp(high, smoothstep(0.4, 0.9, y / top))
			if y > snow_y * _rng.randf_range(0.92, 1.08):
				col = Color("#E4ECF4")
			_tri(st, t[0], t[1], t[2], col * _rng.randf_range(0.93, 1.07))
	_add_mesh(st)

## Small houses and trees down there show how high up the road already is.
func _add_valley_life(bounds: Rect2, cliff: float, look: Dictionary) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 3.4
	cone.height = 11.0
	cone.radial_segments = 5
	cone.rings = 1
	var house := PrismMesh.new()
	house.size = Vector3(9.0, 8.0, 12.0)
	var trees: Array[Transform3D] = []
	var houses: Array[Transform3D] = []
	for i in range(13):
		var c: Vector2 = _beside(bounds, cliff, 90.0, 300.0)
		for k in range(26):
			trees.append(Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(0.8, 1.5)), Vector3(c.x + _rng.randfn(0.0, 24.0), FLOOR + 2.5, c.y + _rng.randfn(0.0, 24.0))))
		if i % 3 == 0:
			var v: Vector2 = _beside(bounds, cliff, 100.0, 230.0)
			for k in range(12):
				houses.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(v.x + _rng.randfn(0.0, 22.0), FLOOR + 2.0, v.y + _rng.randfn(0.0, 22.0))))
	_add_many(cone, trees, Color(str(look["wood"])))
	_add_many(house, houses, Color("#D8C9AE"))

func _add_clouds(bounds: Rect2, cliff: float, top: float, count: int) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 5
	var all: Array[Transform3D] = []
	for i in range(count):
		var c: Vector2 = _beside(bounds, cliff, 95.0, 420.0)
		var y: float = top * _rng.randf_range(0.34, 0.50)
		for k in range(4):
			var r: float = _rng.randf_range(11.0, 24.0)
			all.append(Transform3D(Basis.from_scale(Vector3(r * 1.5, r * 0.36, r)), Vector3(c.x + _rng.randf_range(-26.0, 26.0), y + _rng.randf_range(-2.0, 3.0), c.y + _rng.randf_range(-16.0, 16.0))))
	if count > 0:
		_add_many(ball, all, Color("#F4F1EA"))

## Random spot on the open side of the mountain or behind the finish.
func _beside(bounds: Rect2, cliff: float, near: float, far: float) -> Vector2:
	var g: float = _rng.randf_range(near, far)
	if _rng.randf() < 0.3:
		return Vector2(_rng.randf_range(bounds.position.x - 150.0, bounds.end.x + 150.0), bounds.position.y - g)
	return Vector2(bounds.end.x + g if cliff > 0.0 else bounds.position.x - g, _rng.randf_range(bounds.position.y - 150.0, bounds.end.y + 40.0))

func _add_many(mesh: Mesh, all: Array[Transform3D], col: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = all.size()
	for i in range(all.size()):
		mm.set_instance_transform(i, all[i])
		mm.set_instance_color(i, col * _rng.randf_range(0.92, 1.06))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
