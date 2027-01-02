class_name DuneTrack
extends TrackBuilder

## Open desert of the Wüstentour: no road, only gates in a fixed order. How to get from one to the next is up to the driver.
## The ground is a grid of heights; the wheels stand on exactly the triangles that are drawn.
##
## Spec: gates [x, z] from start to finish, dune { h: height, len: distance between the crests (m), dir: degrees the wind blows to },
## plains / salt: [x, z, radius] hard, flat ground that is faster than sand, soft: number of soft spots in the sand,
## rocks: boulders, mesas / palms: [x, z, count, spread] groups of rock towers or palms, camps: [x, z]

const CELL := 4.0
const LAND := 130.0 # visible land beyond the playing field
const ROOM := 105.0 # playing field around the gates
const GATE_REACH := WALL_HALF_WIDTH - 1.0 # half the free width of a gate
const PROBE := 4.0 # m, how far slopes are measured
## radius of what stands around in the open and its sound when hit
const SOLID := { "palm": [0.45, "wood"], "argan": [0.6, "wood"], "berber": [2.9, "tires"], "kasbah": [5.6, "wall"], "mesa": [3.6, "rock"], "arch": [0.0, "rock"],
	"service_a": [3.4, "wall"], "service_b": [3.4, "wall"], "service_c": [3.4, "wall"], "van": [2.2, "wall"], "camel": [0.9, "hay"], "goat": [0.0, ""] }

var field := Rect2()
var gates: Array[Vector3] = [] # all but the start, the last one is the finish
var gate_s: PackedFloat32Array = []
var _start := Vector3.ZERO
var _org := Vector2.ZERO
var _nx: int = 0
var _nz: int = 0
var _h: PackedFloat32Array = []
var _hard: PackedFloat32Array = [] # 0 = sand, 1 = gravel plain
var _salt: PackedFloat32Array = []
var _soft: PackedFloat32Array = []
var _flat: PackedVector3Array = [] # x, z, radius kept level
var _flat_y: PackedFloat32Array = []
var _noise := FastNoiseLite.new()
var _soft_spots: PackedVector3Array = []
var _beacon: MeshInstance3D
static var _dune_shader: Shader

func _init() -> void:
	is_open_field = true

func build_step(step_idx: int) -> Dictionary:
	match step_idx:
		0:
			_create_water_shader()
			_create_puddle_shader()
			_sample_spline()
			_update_slopes()
			_plan_field()
			_read_surfaces()
			return { "label": "Dünen werden aufgeweht…", "progress": 0.2, "done": false }
		1:
			_shape_ground()
			return { "label": "Dünen werden aufgeweht…", "progress": 0.45, "done": false }
		2:
			_build_replaceable(_terrain_nodes, _build_rolling_terrain)
			return { "label": "Landschaft…", "progress": 0.64, "done": false }
		3:
			collision_posts.clear()
			knockables.clear()
			pacenotes.clear()
			_build_start_finish_graphics()
			_build_rally_checkpoints()
			_build_beacon()
			return { "label": "Tore & Ziel…", "progress": 0.78, "done": false }
		4:
			_build_rocks()
			return { "label": "Felsen…", "progress": 0.86, "done": false }
		5, 6:
			return { "label": "Oasen…", "progress": 0.92, "done": false }
		_:
			_build_replaceable(_scenic_nodes, _place_scenic_props)
			return { "label": "Oasen & Lager…", "progress": 1.0, "done": true }

func _control_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for g: Array in spec["gates"]:
		out.append(Vector3(g[0], 0.0, g[1]))
	return out

func _checkpoint_fracs() -> Array[float]:
	var out: Array[float] = []
	for i in range(gate_s.size() - 1):
		out.append(gate_s[i] / total_length)
	return out

# ------------------------------------------------------------------ ground

func _plan_field() -> void:
	gates.clear()
	gate_s.clear()
	var ctrl := _control_points()
	_start = ctrl[0]
	var at := 0
	for k in range(1, ctrl.size()): # the course passes every gate, find where
		var best := INF
		var found: int = at
		for i in range(at, sample_n):
			var d: float = Vector2(points[i].x - ctrl[k].x, points[i].z - ctrl[k].z).length_squared()
			if d < best:
				best = d
				found = i
			elif d > best + 90000.0:
				break
		at = found if k < ctrl.size() - 1 else sample_n - 1
		gates.append(points[at])
		gate_s.append(cum_len[at])
	field = _bounds.grow(ROOM)
	_bounds = _bounds.grow(40.0)
	_noise.seed = hash(str(spec["id"])) % 100000
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE

func _zone(list: Array, x: float, z: float) -> float:
	var out := 0.0
	for c: Array in list:
		var r: float = float(c[2]) * (1.0 + 0.22 * _noise.get_noise_2d(x * 0.02 + 31.0, z * 0.02))
		out = maxf(out, 1.0 - smoothstep(0.82, 1.12, Vector2(x - float(c[0]), z - float(c[1])).length() / r))
	return out

## Height of the open dunes: a long rise on the windward side, a steep fall behind the crest, gaps in between.
func _raw_height(x: float, z: float, level: float) -> float:
	var d: Dictionary = spec["dune"]
	var wave: float = float(d["len"])
	var dir := Vector2.UP.rotated(deg_to_rad(float(d["dir"])))
	var along: float = (x * dir.x + z * dir.y) / wave + 1.15 * _noise.get_noise_2d(x * 0.0052, z * 0.0052)
	var f: float = along - floorf(along)
	var shape: float = smoothstep(0.0, 0.64, f) if f < 0.64 else 1.0 - smoothstep(0.64, 1.0, f)
	var size: float = smoothstep(-0.55, 0.45, _noise.get_noise_2d(x * 0.0085 + 90.0, z * 0.0085 - 40.0))
	var h: float = float(d["h"]) * shape * size * (1.0 - level)
	h += 2.2 * _noise.get_noise_2d(x * 0.006 - 200.0, z * 0.006) * (1.0 - 0.7 * level)
	# Rocky edge of the basin
	var gap := Vector2(maxf(field.position.x - x, x - field.end.x), maxf(field.position.y - z, z - field.end.y))
	var out: float = maxf(gap.x, gap.y) + 9.0 * _noise.get_noise_2d(x * 0.025, z * 0.025 + 70.0)
	return h + _terrace(34.0 * smoothstep(-16.0, 62.0, out), "wueste")

func _shape_ground() -> void:
	var land := field.grow(LAND)
	_org = land.position
	_nx = int(land.size.x / CELL) + 1
	_nz = int(land.size.y / CELL) + 1
	for a: PackedFloat32Array in [_h, _hard, _salt, _soft]:
		a.clear()
	_h.resize(_nx * _nz)
	_hard.resize(_nx * _nz)
	_salt.resize(_nx * _nz)
	_soft.resize(_nx * _nz)
	_flat.clear()
	_flat_y.clear()
	var level: Array[Vector3] = [_start]
	level.append_array(gates)
	for i in range(level.size()):
		var p: Vector3 = level[i]
		var is_end: bool = i == 0 or i == level.size() - 1
		_flat.append(Vector3(p.x, p.z, 30.0 if is_end else 13.0))
		_flat_y.append(_raw_height(p.x, p.z, _zone(spec["plains"], p.x, p.z)) * (0.35 if is_end else 0.7))
	_find_soft_spots()
	for j in range(_nz):
		var z: float = _org.y + CELL * float(j)
		for i in range(_nx):
			var x: float = _org.x + CELL * float(i)
			var k: int = j * _nx + i
			if not field.grow(70.0).has_point(Vector2(x, z)):
				_h[k] = 34.0 + 5.0 * _noise.get_noise_2d(x * 0.02, z * 0.02) # plateau around the basin
				continue
			var plain: float = _zone(spec["plains"], x, z)
			var salt: float = _zone(spec["salt"], x, z)
			var h: float = _raw_height(x, z, maxf(plain * 0.86, salt))
			if salt > 0.0:
				h = lerpf(h, -1.2, salt)
			for c in range(_flat.size()):
				var dist: float = Vector2(x - _flat[c].x, z - _flat[c].y).length()
				if dist < _flat[c].z * 2.3:
					h = lerpf(_flat_y[c], h, smoothstep(_flat[c].z * 0.9, _flat[c].z * 2.3, dist))
			_h[k] = h
			_hard[k] = plain
			_salt[k] = salt
			for s: Vector3 in _soft_spots:
				var ds: float = Vector2(x - s.x, z - s.y).length()
				if ds < s.z * 1.3:
					_soft[k] = maxf(_soft[k], 1.0 - smoothstep(0.72, 1.28, ds / s.z))
	for i in range(sample_n):
		points[i].y = _sample(_h, points[i].x, points[i].z)
	for i in range(gates.size()):
		gates[i].y = _sample(_h, gates[i].x, gates[i].z)
	_start.y = _sample(_h, _start.x, _start.z)
	_update_slopes()
	_build_spline_chunks()

func _rng(salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(spec["id"])) + salt
	return rng

func _near_gate(x: float, z: float, room: float) -> bool:
	return _flat.size() > 0 and Array(_flat).any(func(f: Vector3) -> bool: return Vector2(x - f.x, z - f.y).length() < room + (14.0 if f.z > 20.0 else 0.0))

func _find_soft_spots() -> void:
	_soft_spots.clear()
	var rng := _rng(11)
	for i in range(int(spec["soft"])):
		for _try in range(12):
			var q := sample_at_s(total_length * (float(i) + rng.randf()) / float(spec["soft"]))
			var p: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * rng.randf_range(-42.0, 42.0)
			if _near_gate(p.x, p.z, 30.0) or _zone(spec["plains"], p.x, p.z) > 0.0 or _zone(spec["salt"], p.x, p.z) > 0.0:
				continue
			_soft_spots.append(Vector3(p.x, p.z, rng.randf_range(10.0, 17.0)))
			break

## Value on the same two triangles per cell that are drawn.
func _sample(a: PackedFloat32Array, x: float, z: float) -> float:
	var gx: float = clampf((x - _org.x) / CELL, 0.0, float(_nx) - 1.001)
	var gz: float = clampf((z - _org.y) / CELL, 0.0, float(_nz) - 1.001)
	var i: int = int(gx)
	var j: int = int(gz)
	var u: float = gx - float(i)
	var v: float = gz - float(j)
	var k: int = j * _nx + i
	if u >= v:
		return a[k] + (a[k + 1] - a[k]) * u + (a[k + _nx + 1] - a[k + 1]) * v
	return a[k] + (a[k + _nx] - a[k]) * v + (a[k + _nx + 1] - a[k + _nx]) * u

func terrain_height(x: float, z: float) -> float:
	return _sample(_h, x, z)

func _min_dist_to_track(x: float, z: float) -> float:
	return sqrt(_line_closest(x, z).x)

func query_closest(world_pos: Vector3) -> Dictionary:
	return { "s": 0.0, "pos": Vector3(world_pos.x, _sample(_h, world_pos.x, world_pos.z) - 0.07, world_pos.z), "tan": Vector3.FORWARD, "normal": Vector3.RIGHT, "d2": 0.0, "bank": 0.0,
		"lateral": 0.0, "dist": 0.0, "slope": 0.0, "vcurv": 0.0, "hw": 1e6, "open": 0.0, "barrier": 1e7 }

## Ground below a car that moves in this direction: slope and curve of the land ahead, tilt to the side.
func query_ground(world_pos: Vector3, velocity: Vector3, forward: Vector3) -> Dictionary:
	var q := query_closest(world_pos)
	var dir := Vector3(velocity.x, 0.0, velocity.z)
	dir = dir.normalized() if dir.length_squared() > 6.0 else forward
	var nor := Vector3(-dir.z, 0.0, dir.x)
	var x: float = world_pos.x
	var z: float = world_pos.z
	var here: float = _sample(_h, x, z)
	var ahead: float = _sample(_h, x + dir.x * PROBE, z + dir.z * PROBE)
	var behind: float = _sample(_h, x - dir.x * PROBE, z - dir.z * PROBE)
	q["tan"] = dir
	q["normal"] = nor
	q["slope"] = (ahead - behind) / (2.0 * PROBE)
	q["vcurv"] = (ahead + behind - 2.0 * here) / (PROBE * PROBE)
	q["bank"] = 0.3 * (_sample(_h, x + nor.x * 2.5, z + nor.z * 2.5) - _sample(_h, x - nor.x * 2.5, z - nor.z * 2.5)) / 5.0
	# The edge of the field works like a wall: measured from the middle line of the field
	var mid: Vector2 = field.get_center()
	var half: Vector2 = field.size * 0.5
	if absf(x - mid.x) > half.x - 2.0:
		q.merge({ "pos": Vector3(mid.x, (q["pos"] as Vector3).y, z), "normal": Vector3.RIGHT, "lateral": x - mid.x, "barrier": half.x, "bank": 0.0 }, true)
	elif absf(z - mid.y) > half.y - 2.0:
		q.merge({ "pos": Vector3(x, (q["pos"] as Vector3).y, mid.y), "normal": Vector3.BACK, "lateral": z - mid.y, "barrier": half.y, "bank": 0.0 }, true)
	return q

func query_surface_at(world_pos: Vector3, _q: Dictionary) -> int:
	if _sample(_soft, world_pos.x, world_pos.z) > 0.5:
		return 10
	return 1 if maxf(_sample(_hard, world_pos.x, world_pos.z), _sample(_salt, world_pos.x, world_pos.z)) > 0.5 else 2

# ------------------------------------------------------------------ gates

## Metres of the course done so far: what counts is the way left to the next gate, not where the car drives.
func field_progress(pos: Vector3, next: int) -> float:
	var k: int = mini(next, gates.size() - 1)
	var from: float = gate_s[k - 1] if k > 0 else 0.0
	var last: Vector3 = gates[k - 1] if k > 0 else _start
	var whole: float = Vector2(gates[k].x - last.x, gates[k].z - last.z).length()
	return gate_s[k] - (gate_s[k] - from) * clampf(gate_gap(pos, k) / whole, 0.0, 1.0)

func gate_gap(pos: Vector3, next: int) -> float:
	var g: Vector3 = gates[mini(next, gates.size() - 1)]
	return Vector2(pos.x - g.x, pos.z - g.z).length()

## Point the camera and the arrow turn to: the next gate, just before it already the one behind it.
func aim_at(pos: Vector3, next: int) -> Vector3:
	var k: int = mini(next, gates.size() - 1)
	var after: Vector3 = gates[k + 1] if k + 1 < gates.size() else gates[k] + tangents[-1] * 60.0
	return gates[k].lerp(after, 0.6 * (1.0 - smoothstep(8.0, 34.0, gate_gap(pos, k))))

func is_through(pos: Vector3, next: int) -> bool:
	var q := sample_at_s(gate_s[mini(next, gates.size() - 1)])
	var d: Vector3 = pos - (q["pos"] as Vector3)
	return absf(d.dot(q["normal"])) < GATE_REACH and absf(d.dot(q["tan"])) < 2.6 # from either side

## Where a car goes on after an accident: its last good place, turned to the next gate.
func spot_at(pos: Vector3, next: int) -> Dictionary:
	var p := pos
	for c: Dictionary in collision_posts:
		var d := Vector2(p.x - (c["pos"] as Vector3).x, p.z - (c["pos"] as Vector3).z)
		var need: float = float(c["radius"]) + 2.4
		if d.length() < need:
			d = d.normalized() * need if d.length() > 0.1 else Vector2(need, 0.0)
			p = Vector3((c["pos"] as Vector3).x + d.x, 0.0, (c["pos"] as Vector3).z + d.y)
	p.y = _sample(_h, p.x, p.z)
	var t: Vector3 = gates[mini(next, gates.size() - 1)] - p
	t.y = 0.0
	return { "pos": p, "tan": t.normalized() if t.length() > 1.0 else Vector3.FORWARD }

## A shaft of light over the next gate, seen from behind the dunes.
func _build_beacon() -> void:
	var m := CylinderMesh.new()
	m.top_radius = 2.6
	m.bottom_radius = 1.5
	m.height = 46.0
	m.radial_segments = 14
	m.cap_top = false
	m.cap_bottom = false
	var sh := _shared_shader("""
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying float up;
void vertex() { up = clamp(VERTEX.y / 46.0 + 0.5, 0.0, 1.0); }
void fragment() {
	float rim = pow(max(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0001), 1.4);
	ALBEDO = vec3(1.0, 0.78, 0.25);
	ALPHA = 0.34 * pow(max(1.0 - up, 0.0001), 1.3) * rim;
}
""")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_beacon = MeshInstance3D.new()
	_beacon.mesh = m
	_beacon.material_override = mat
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)
	update_checkpoint_visuals(0)

func update_checkpoint_visuals(next_cp: int) -> void:
	super(next_cp)
	if _beacon != null:
		_beacon.position = gates[mini(next_cp, gates.size() - 1)] + Vector3(0.0, 22.0, 0.0)

func query_upcoming_pacenote(_s: float, _speed: float) -> Dictionary:
	return { "active": false }

func compute_endurance_times(_car: CarTuning) -> Array[float]:
	return []

# ------------------------------------------------------------------ things in the way

func _add_solid(kind: String, pos: Vector3, size: float) -> void:
	var r: float = float(SOLID[kind][0]) * size
	if r > 0.0:
		collision_posts.append({ "pos": pos, "radius": r, "height": 4.0 * size, "hit": SOLID[kind][1], "scenic": true })

func _build_rocks() -> void:
	var rng := _rng(23)
	var rock := _get_mesh_parts("res://assets/models/prop_boulder.glb")
	var mat := HazardLook.make_material(HazardLook.LIGHT, HazardLook.SIGNAL_YELLOW, -0.30, 0.52, 0.13, 8)
	for i in range(int(spec["rocks"])):
		for _try in range(10):
			var q := sample_at_s(total_length * (float(i) + rng.randf()) / float(spec["rocks"]))
			var p: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * rng.randf_range(-36.0, 36.0)
			if _near_gate(p.x, p.z, 22.0) or _min_dist_to_track(p.x, p.z) < 5.0:
				continue
			var size: float = rng.randf_range(1.0, 1.7)
			p.y = _sample(_h, p.x, p.z)
			var mi := MeshInstance3D.new()
			mi.mesh = rock[0]["mesh"] as Mesh
			mi.material_override = mat
			mi.position = p + Vector3(0.0, 0.5 * size, 0.0)
			mi.rotation.y = rng.randf() * TAU
			mi.scale = Vector3(0.52, 0.95, 0.80) * size
			add_child(mi)
			collision_posts.append({ "pos": p, "radius": 1.05 * size, "height": 1.9 * size, "hit": "rock" })
			break
	# Oil drums mark the line through some of the gates
	for k in range(gates.size() - 1):
		var c: Dictionary = checkpoints[k]
		for side: float in [-1.0, 1.0]:
			for a: float in [-9.0, 9.0]:
				var p: Vector3 = (c["pos"] as Vector3) + (c["normal"] as Vector3) * side * 8.2 + (c["tan"] as Vector3) * a
				p.y = _sample(_h, p.x, p.z) - 0.05
				_add_knockable("barrel", p, 0.0, k * 4 + int(side) + 1)

func _place_scenic_props() -> void:
	collision_posts = collision_posts.filter(func(c: Dictionary) -> bool: return not c.has("scenic"))
	var prof: Dictionary = GraphicsSettings.get_profile()
	var rng := _rng(37)
	var sets: Dictionary = {}
	_keep_off.clear()
	fixed_crowds.clear()
	free_crowds.clear()
	var put := func(kind: String, x: float, z: float, yaw: float, size: float, sink: float) -> void:
		var p := Vector3(x, _sample(_h, x, z) - sink, z)
		if not sets.has(kind):
			sets[kind] = [] as Array[Transform3D]
		(sets[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), p))
		if SOLID.has(kind) and field.has_point(Vector2(x, z)):
			_add_solid(kind, p, size)
	# The straight line from gate to gate stays free of everything solid
	var is_clear := func(x: float, z: float, gate_gap_m: float, line_gap: float) -> bool:
		return not _near_gate(x, z, gate_gap_m) and _min_dist_to_track(x, z) > line_gap
	for end: int in [0, 1]:
		_build_camp(put, end == 0)
	for g: Array in spec["mesas"]:
		for i in range(int(g[2])):
			var a: float = rng.randf() * TAU
			var d: float = float(g[3]) * sqrt((float(i) + 0.5) / float(g[2]))
			var x: float = float(g[0]) + cos(a) * d
			var z: float = float(g[1]) + sin(a) * d
			if is_clear.call(x, z, 24.0, 11.0):
				put.call("mesa", x, z, rng.randf() * TAU, rng.randf_range(0.9, 1.9), 1.0)
	for g: Array in spec["palms"]:
		for i in range(int(g[2])):
			var x: float = float(g[0]) + rng.randfn(0.0, float(g[3]) * 0.5)
			var z: float = float(g[1]) + rng.randfn(0.0, float(g[3]) * 0.5)
			if is_clear.call(x, z, 15.0, 7.0):
				put.call("palm" if i % 7 else "argan", x, z, rng.randf() * TAU, rng.randf_range(0.85, 1.3), 0.15)
	for g: Array in spec["camps"]:
		for i in range(3):
			var x: float = float(g[0]) + 13.0 * float(i - 1) + rng.randf_range(-2.0, 2.0)
			var z: float = float(g[1]) + rng.randf_range(-4.0, 4.0)
			if is_clear.call(x, z, 19.0, 12.0):
				put.call("berber", x, z, rng.randf_range(-0.6, 0.6), 1.15, 0.05)
		for i in range(4):
			var x: float = float(g[0]) + rng.randf_range(-20.0, 20.0)
			var z: float = float(g[1]) + rng.randf_range(11.0, 17.0)
			if is_clear.call(x, z, 15.0, 8.0):
				put.call("camel", x, z, rng.randf() * TAU, 1.0, 0.05)
	# People wait behind every gate, some of them in the way
	for k in range(gates.size() - 1):
		var q := sample_at_s(gate_s[k])
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var o: Vector3 = (q["pos"] as Vector3) + (q["tan"] as Vector3) * rng.randf_range(4.0, 18.0) + (q["normal"] as Vector3) * side * 14.0
		var spots: Array[Vector3] = []
		for i in range(9):
			var p: Vector3 = o + Vector3(rng.randf_range(-4.5, 4.5), 0.0, rng.randf_range(-4.5, 4.5))
			p.y = _sample(_h, p.x, p.z) + 0.02
			if spots.all(func(a: Vector3) -> bool: return a.distance_to(p) > 1.1):
				spots.append(p)
		free_crowds.append(spots)
	# The plateau around the basin
	for i in range(int(total_length / 16.0)):
		var q := sample_at_s(rng.randf() * total_length)
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var x: float = (field.position.x - 42.0 - rng.randf() * 30.0) if side < 0.0 else (field.end.x + 42.0 + rng.randf() * 30.0)
		put.call("mesa", x, (q["pos"] as Vector3).z + rng.randf_range(-30.0, 30.0), rng.randf() * TAU, rng.randf_range(0.8, 1.7), 1.0)
	for i in range(int(44.0 * float(prof.get("rock_scale", 1.0)))): # small stones, no obstacle
		var x: float = rng.randf_range(field.position.x, field.end.x)
		var z: float = rng.randf_range(field.position.y, field.end.y)
		if not _near_gate(x, z, 12.0):
			put.call("rock", x, z, rng.randf() * TAU, rng.randf_range(0.16, 0.3), 0.05)
	var veg_shadow: bool = bool(prof.get("veg_shadow", false))
	for kind: String in sets:
		_add_in_slices(_scenery_parts(kind), sets[kind], veg_shadow or kind in BUILDINGS or kind == "palm")
	crowd = Crowd.new()
	add_child(crowd)
	crowd.setup(self, scenario.id, [] as Array[Transform3D], clampf(float(prof.get("tree_scale", 1.0)), 0.6, 1.0), sets)

## Service vans behind the start, tents behind the finish, people behind concrete blocks on both sides.
func _build_camp(put: Callable, at_start: bool) -> void:
	var i: int = 0 if at_start else sample_n - 1
	var t: Vector3 = tangents[i] * (-1.0 if at_start else 1.0) # away from the course
	var n := Vector3(-t.z, 0.0, t.x)
	var o: Vector3 = points[i]
	var kinds: Array = ["service_a", "service_b", "service_c"] if at_start else ["berber", "service_b", "berber"]
	for k in range(3):
		var p: Vector3 = o + t * 31.0 + n * 11.0 * float(k - 1)
		put.call(kinds[k], p.x, p.z, atan2(-t.x, -t.z), 1.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var p0: Vector3 = o + n * side * 14.5 + t * (4.0 if at_start else -4.0)
		for k in range(4):
			var b: Vector3 = p0 - t * (float(k) * 3.1)
			b.y = _sample(_h, b.x, b.z)
			put.call("block", b.x, b.z, atan2(-t.z, t.x), 1.0, 0.0)
			collision_posts.append({ "pos": b, "radius": 1.25, "height": 1.2, "hit": "wall", "scenic": true })
		var spots: Array[Vector3] = []
		for k in range(11):
			var q: Vector3 = p0 - t * (float(k) * 0.92 - 0.2) + n * side * (2.3 + 0.9 * float(k % 2))
			q.y = _sample(_h, q.x, q.z) + 0.02
			spots.append(q)
		fixed_crowds.append(spots)

# ------------------------------------------------------------------ look

func _build_rolling_terrain() -> void:
	var nor: PackedVector3Array = []
	nor.resize(_h.size())
	var col: PackedColorArray = []
	col.resize(_h.size())
	for j in range(_nz):
		for i in range(_nx):
			var k: int = j * _nx + i
			var dx: float = _h[j * _nx + mini(i + 1, _nx - 1)] - _h[j * _nx + maxi(i - 1, 0)]
			var dz: float = _h[mini(j + 1, _nz - 1) * _nx + i] - _h[maxi(j - 1, 0) * _nx + i]
			nor[k] = Vector3(-dx, 2.0 * CELL, -dz).normalized()
			col[k] = Color(_hard[k], _salt[k], _soft[k])
	var mat := ShaderMaterial.new()
	mat.shader = _shared_shader(_DUNE_CODE)
	_terrain_mat = mat
	const SLICE := 44
	for j0 in range(0, _nz - 1, SLICE):
		var j1: int = mini(j0 + SLICE, _nz - 1)
		var verts: PackedVector3Array = []
		for j in range(j0, j1 + 1):
			for i in range(_nx):
				verts.append(Vector3(_org.x + CELL * float(i), _h[j * _nx + i], _org.y + CELL * float(j)))
		var idx: PackedInt32Array = []
		for j in range(j1 - j0):
			for i in range(_nx - 1):
				var a: int = j * _nx + i
				var b: int = a + _nx
				idx.append_array([a, a + 1, b + 1, a, b + 1, b])
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = nor.slice(j0 * _nx, (j1 + 1) * _nx)
		arrays[Mesh.ARRAY_COLOR] = col.slice(j0 * _nx, (j1 + 1) * _nx)
		arrays[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		add_child(mi)

func _apply_terrain_colors() -> void:
	pass

const _DUNE_CODE := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 wpos;
varying vec3 wnor;
varying vec3 kind; // gravel plain, salt, soft sand

float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	kind = COLOR.rgb;
}

void fragment() {
	float big = vnoise(wpos.xz * 0.03);
	float mid = vnoise(wpos.xz * 0.16);
	float fine = vnoise(wpos.xz * 0.9);
	// Sand with ripples of the wind; higher ground is paler
	float wave = sin(wpos.x * 2.1 + wpos.z * 0.9 + mid * 7.0 + big * 9.0) * 0.5 + 0.5;
	vec3 sand = mix(vec3(0.47, 0.35, 0.235), vec3(0.68, 0.565, 0.42), smoothstep(-2.0, 10.0, wpos.y) * 0.75 + big * 0.25);
	float near = 1.0 - smoothstep(60.0, 230.0, length(VERTEX)); // no flickering lines in the distance
	sand *= 0.96 + (0.15 * (wave - 0.5) + 0.06 * (fine - 0.5)) * near;
	// Soft spots: pale, with wide waves and a dark edge
	float edge = smoothstep(0.30, 0.50, kind.b) * (1.0 - smoothstep(0.50, 0.72, kind.b));
	vec3 soft = vec3(0.84, 0.76, 0.60) * (0.86 + 0.20 * (sin(wpos.x * 1.05 - wpos.z * 1.3 + mid * 5.0) * 0.5 + 0.5));
	sand = mix(sand, soft, smoothstep(0.38, 0.62, kind.b));
	sand *= 1.0 - 0.42 * edge;
	// Gravel plain: darker, with many stones
	float stones = smoothstep(0.66, 0.80, vnoise(wpos.xz * 2.3)) * 0.5 + smoothstep(0.60, 0.85, fine) * 0.3;
	vec3 reg = mix(vec3(0.27, 0.215, 0.175), vec3(0.36, 0.29, 0.235), big) * (1.0 + 0.55 * stones);
	vec3 col = mix(sand, reg, smoothstep(0.42, 0.58, kind.r + (mid - 0.5) * 0.18));
	// Salt pan: white plates with cracks
	vec2 g = wpos.xz * 0.24 + vec2(mid, big) * 1.3;
	vec2 c = abs(fract(g) - 0.5);
	vec2 c2 = abs(fract(g.yx * 0.71 + 0.3) - 0.5);
	float crack = max(smoothstep(0.462, 0.492, max(c.x, c.y)), smoothstep(0.470, 0.494, max(c2.x, c2.y)) * 0.7);
	vec3 salt = vec3(0.70, 0.70, 0.68) * (0.90 + 0.12 * fine) * (1.0 - 0.34 * crack);
	col = mix(col, salt, smoothstep(0.42, 0.58, kind.g + (mid - 0.5) * 0.14));
	// Layered rock where it is steep
	float steep = 1.0 - clamp(wnor.y, 0.0, 1.0);
	float layer = sin(wpos.y * 1.15 + big * 3.0) * 0.5 + 0.5;
	vec3 rock = mix(vec3(0.50, 0.27, 0.15), vec3(0.68, 0.42, 0.24), layer);
	col = mix(col, rock, smoothstep(0.15, 0.24, steep) * smoothstep(6.0, 15.0, wpos.y));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
"""

## Picture of the field from above for the map of the HUD, one pixel per cell, shaded like an old map.
func make_map() -> ImageTexture:
	var i0: int = int((field.position.x - _org.x) / CELL)
	var j0: int = int((field.position.y - _org.y) / CELL)
	var w: int = int(field.size.x / CELL)
	var h: int = int(field.size.y / CELL)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for j in range(h):
		for i in range(w):
			var k: int = (j0 + j) * _nx + i0 + i
			var light: float = clampf(0.5 + (_h[k + 1] - _h[k - 1] + _h[k + _nx] - _h[k - _nx]) * 0.10, 0.12, 1.0)
			var c := Color("#8A5526").lerp(Color("#F0C67C"), light)
			c = c.lerp(Color("#5A4334"), 0.8 * smoothstep(0.4, 0.6, _hard[k])).lerp(Color("#EFEBDD"), smoothstep(0.4, 0.6, _salt[k]))
			c = c.lerp(Color("#FFF0B8"), 0.75 * smoothstep(0.4, 0.6, _soft[k]))
			img.set_pixel(i, j, c)
	return ImageTexture.create_from_image(img)
