class_name DuneTrack
extends TrackBuilder

## Open desert of the Wüstentour: no road, only gates in a fixed order. How to get from one to the next is up to the driver.
## The ground is a grid of heights; the wheels stand on exactly the triangles that are drawn.
##
## Spec: gates [x, z] from start to finish, dune { h: height, len: distance between the crests (m), dir: degrees the wind blows to },
## plains / salt: [x, z, radius] hard, flat ground that is faster than sand,
## mesas / palms: [x, z, count, spread] groups of rock towers or palms (around a pond), camps: [x, z]
##
## From gate to gate there are two ways: a worn track (piste) that swings out to one side, and the straight line over the
## dunes. On that line there is a ramp of sand on one leg and a field of small dunes on the next.

const CELL := 4.0
const LAND := 130.0 # visible land beyond the playing field
const ROOM := 105.0 # playing field around the gates
const GATE_REACH := WALL_HALF_WIDTH - 1.0 # half the free width of a gate
const PROBE := 4.0 # m, how far slopes are measured
const PISTE := 4.4 # half width of the worn track
const PISTE_REACH := 14.0 # m to the side it is known, see _lat
const RAMP := 27.0 # m up to the crest of a ramp of sand
const RAMP_HIGH := 3.5
const RIPPLE := 18.0 # m from one small dune to the next
const RIPPLE_HIGH := 1.15
## radius of what stands around in the open and its sound when hit
const SOLID := { "palm": [0.45, "wood"], "argan": [0.6, "wood"], "berber": [2.9, "tires"], "kasbah": [5.6, "wall"], "mesa": [3.6, "rock"], "arch": [0.0, "rock"],
	"service_a": [3.4, "wall"], "service_b": [3.4, "wall"], "service_c": [3.4, "wall"], "van": [2.2, "wall"], "goat": [0.0, ""] }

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
var _soft: PackedFloat32Array = [] # loose sand behind the crests
var _lat: PackedFloat32Array = [] # m from the middle of the piste, negative = left
var _near: PackedFloat32Array = [] # m to the middle of the piste; where it is far away the side above may jump
var _relief: PackedFloat32Array = [] # small dunes and ramps: 1 = crest, -1 = hollow, only for the look
var _green: PackedFloat32Array = [] # plants around a pond
var _piste: PackedVector3Array = []
var _ramps: Array[Dictionary] = [] # pos, tan, normal, y0, y1
var _ripples: Array[Dictionary] = [] # pos, tan, normal
var _ponds: Array[Vector4] = [] # x, water level, z, radius
var _lee: float = 0.0 # of the place _raw_height() looked at last
var _flat: PackedVector3Array = [] # x, z, radius kept level
var _flat_y: PackedFloat32Array = []
var _noise := FastNoiseLite.new()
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
			_build_marks()
			_build_ponds()
			return { "label": "Pisten…", "progress": 0.86, "done": false }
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
	# The rise is still climbing where it ends, so the crest throws a car into the air
	var shape: float = smoothstep(0.0, 1.0, f / 0.64 * 0.8) / 0.896 if f < 0.64 else 1.0 - smoothstep(0.64, 1.0, f)
	var size: float = smoothstep(-0.55, 0.45, _noise.get_noise_2d(x * 0.0085 + 90.0, z * 0.0085 - 40.0))
	var h: float = float(d["h"]) * shape * size * (1.0 - level)
	_lee = smoothstep(0.64, 0.72, f) * (1.0 - smoothstep(0.88, 1.0, f)) * smoothstep(0.35, 0.6, size) * (1.0 - level)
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
	for a: PackedFloat32Array in [_h, _hard, _salt, _soft, _lat, _relief, _green]:
		a.clear()
	_h.resize(_nx * _nz)
	_hard.resize(_nx * _nz)
	_salt.resize(_nx * _nz)
	_soft.resize(_nx * _nz)
	_relief.resize(_nx * _nz)
	_green.resize(_nx * _nz)
	_lat.resize(_nx * _nz)
	_lat.fill(PISTE_REACH)
	_flat.clear()
	_flat_y.clear()
	var level: Array[Vector3] = [_start]
	level.append_array(gates)
	for i in range(level.size()):
		var p: Vector3 = level[i]
		var is_end: bool = i == 0 or i == level.size() - 1
		_flat.append(Vector3(p.x, p.z, 30.0 if is_end else 13.0))
		_flat_y.append(_raw_height(p.x, p.z, _zone(spec["plains"], p.x, p.z)) * (0.35 if is_end else 0.7))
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
			_soft[k] = _lee * (1.0 - salt)
			_h[k] = h
			_hard[k] = plain
			_salt[k] = salt
	_lay_piste()
	_plan_legs()
	for w: Dictionary in _ripples:
		_raise_ripples(w)
	for w: Dictionary in _ramps:
		_raise_ramp(w)
	for c in range(_flat.size()):
		var at := Vector2(_flat[c].x, _flat[c].y)
		var reach: float = _flat[c].z * 2.3
		_each_cell(at, reach, func(k: int, p: Vector2) -> void:
			var w: float = smoothstep(_flat[c].z * 0.9, reach, p.distance_to(at))
			_h[k] = lerpf(_flat_y[c], _h[k], w)
			_soft[k] *= w
			_relief[k] *= w)
	_dig_ponds()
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

## Calls back with index and place of every grid point around here.
func _each_cell(at: Vector2, reach: float, what: Callable) -> void:
	for j in range(maxi(int((at.y - reach - _org.y) / CELL), 0), mini(int((at.y + reach - _org.y) / CELL) + 2, _nz)):
		for i in range(maxi(int((at.x - reach - _org.x) / CELL), 0), mini(int((at.x + reach - _org.x) / CELL) + 2, _nx)):
			what.call(j * _nx + i, Vector2(_org.x + CELL * float(i), _org.y + CELL * float(j)))

## The worn track: along the course, but swinging out to one side between two gates. Its ground is graded.
func _lay_piste() -> void:
	_piste.clear()
	var rng := _rng(11)
	var side: float = -1.0 if rng.randf() < 0.5 else 1.0
	var from := 0.0
	for k in range(gate_s.size()):
		var long: float = gate_s[k] - from
		var bow: float = side * clampf(long * rng.randf_range(0.13, 0.17), 20.0, 36.0)
		side = -side
		var n: int = int(long / 4.0)
		for i in range(n):
			var t: float = float(i) / float(n)
			var q := sample_at_s(from + long * t)
			var p: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * bow * pow(sin(PI * t), 2.0)
			p.y = _sample(_h, p.x, p.z)
			_piste.append(p)
		from = gate_s[k]
	_piste.append(gates[-1])
	var raw := _piste.duplicate()
	for i in range(_piste.size()):
		var sum := 0.0
		for d in range(-5, 6):
			sum += raw[clampi(i + d, 0, raw.size() - 1)].y
		_piste[i].y = sum / 11.0
	_near.resize(_h.size())
	_near.fill(99.0)
	var level: PackedFloat32Array = _h.duplicate()
	for i in range(_piste.size() - 1):
		var a := Vector2(_piste[i].x, _piste[i].z)
		var along: Vector2 = Vector2(_piste[i + 1].x, _piste[i + 1].z) - a
		var long: float = maxf(along.length(), 0.01)
		along /= long
		_each_cell(a, PISTE_REACH + 4.0, func(k: int, p: Vector2) -> void:
			var u: float = clampf((p - a).dot(along), 0.0, long)
			var d: float = p.distance_to(a + along * u)
			if d < _near[k]:
				_near[k] = d
				_lat[k] = clampf(along.cross(p - a), -PISTE_REACH, PISTE_REACH) if d < PISTE_REACH else PISTE_REACH * signf(along.cross(p - a))
				level[k] = lerpf(_piste[i].y, _piste[i + 1].y, u / long))
	for k in range(_h.size()):
		if _near[k] < PISTE_REACH + 4.0:
			var w: float = smoothstep(5.0, PISTE_REACH + 2.0, _near[k])
			_h[k] = lerpf(level[k], _h[k], w)
			_soft[k] *= w

func _near_piste(x: float, z: float, room: float) -> bool:
	for p: Vector3 in _piste:
		if absf(p.x - x) < room and absf(p.z - z) < room and Vector2(p.x - x, p.z - z).length() < room:
			return true
	return false

## What lies on the straight line of every leg.
func _plan_legs() -> void:
	_ramps.clear()
	_ripples.clear()
	var from := 0.0
	for k in range(gate_s.size()):
		var long: float = gate_s[k] - from
		var q := sample_at_s(from + long * 0.5)
		var w := { "pos": q["pos"], "tan": q["tan"], "normal": q["normal"] }
		if k % 2 == 0 and long > 130.0 and _zone(spec["salt"], w["pos"].x, w["pos"].z) < 0.1:
			var a: Vector3 = (q["pos"] as Vector3) - (q["tan"] as Vector3) * 44.0
			var b: Vector3 = (q["pos"] as Vector3) + (q["tan"] as Vector3) * 56.0
			w["y0"] = _sample(_h, a.x, a.z)
			w["y1"] = minf(_sample(_h, b.x, b.z), float(w["y0"]) + 1.0) # never up a slope after the jump
			_ramps.append(w)
		elif long > 130.0:
			_ripples.append(w)
		from = gate_s[k]

## Small dunes in rows across the line, more a rhythm than an obstacle. They also run over the piste beside them.
func _raise_ripples(w: Dictionary) -> void:
	var o := Vector2(w["pos"].x, w["pos"].z)
	var t := Vector2(w["tan"].x, w["tan"].z)
	_each_cell(o, 52.0, func(k: int, p: Vector2) -> void:
		var along: float = (p - o).dot(t)
		var side: float = (p - o).cross(t)
		var here: float = (1.0 - smoothstep(34.0, 46.0, absf(along))) * (1.0 - smoothstep(26.0, 40.0, absf(side))) * (1.0 - 0.8 * _salt[k])
		var wave: float = cos(TAU * (along / RIPPLE + 0.35 * _noise.get_noise_2d(p.x * 0.02, p.y * 0.02 + 400.0)))
		_h[k] += RIPPLE_HIGH * 0.5 * (wave + 1.0) * here
		_relief[k] = wave * here
		_soft[k] *= 1.0 - here)

## A ramp of sand with a free run up to it and a smooth landing behind it.
func _raise_ramp(w: Dictionary) -> void:
	var o := Vector2(w["pos"].x, w["pos"].z)
	var t := Vector2(w["tan"].x, w["tan"].z)
	_each_cell(o, 78.0, func(k: int, p: Vector2) -> void:
		var along: float = (p - o).dot(t)
		var side: float = absf((p - o).cross(t))
		var here: float = smoothstep(-62.0, -40.0, along) * (1.0 - smoothstep(52.0, 76.0, along)) * (1.0 - smoothstep(13.0, 24.0, side))
		if here <= 0.0:
			return
		_h[k] = lerpf(_h[k], lerpf(float(w["y0"]), float(w["y1"]), clampf((along + 44.0) / 100.0, 0.0, 1.0)), here)
		_soft[k] *= 1.0 - here
		var up: float = pow(clampf((along + RAMP) / RAMP, 0.0, 1.0), 1.6) if along <= 0.0 else 1.0 - smoothstep(0.0, 9.0, along)
		up *= 1.0 - smoothstep(8.0, 14.0, side)
		_h[k] += RAMP_HIGH * up
		_relief[k] = maxf(_relief[k], up) if along <= 0.5 else -0.6 * here * (1.0 - smoothstep(6.0, 16.0, along)))

## Water only where palms grow.
func _dig_ponds() -> void:
	_ponds.clear()
	var rng := _rng(29)
	for g: Array in spec["palms"]:
		var at := Vector2(float(g[0]), float(g[1]))
		var r: float = rng.randf_range(10.0, 13.0)
		for _try in range(12): # beside both ways
			var q := _line_closest(at.x, at.y)
			if sqrt(q.x) > r + 9.0 and not _near_piste(at.x, at.y, r + 9.0) and not _near_gate(at.x, at.y, r + 12.0):
				break
			at += (at - _nearest_way(at)).normalized() * 6.0
		var y: float = INF
		for a in range(8): # level with the lowest place of the shore
			var p: Vector2 = at + Vector2.from_angle(TAU * float(a) / 8.0) * r * 1.3
			y = minf(y, _sample(_h, p.x, p.y))
		y -= 0.25
		_ponds.append(Vector4(at.x, y, at.y, r))
		_each_cell(at, r * 3.0, func(k: int, p: Vector2) -> void:
			var d: float = p.distance_to(at) / r * (1.0 + 0.16 * _noise.get_noise_2d(p.x * 0.05, p.y * 0.05))
			var bed: float = y + lerpf(-0.95, 0.4, smoothstep(0.45, 1.25, d))
			_h[k] = lerpf(bed, _h[k], smoothstep(1.25, 2.9, d))
			_soft[k] *= smoothstep(1.5, 2.6, d)
			_relief[k] *= smoothstep(1.5, 2.6, d)
			_green[k] = maxf(_green[k], 1.0 - smoothstep(1.25, 2.2, d)))

func _nearest_way(at: Vector2) -> Vector2:
	var out := Vector2.ZERO
	var best := INF
	for list: PackedVector3Array in [_piste, PackedVector3Array(points)]:
		for p: Vector3 in list:
			var d: float = at.distance_squared_to(Vector2(p.x, p.z))
			if d < best:
				best = d
				out = Vector2(p.x, p.z)
	return out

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
	q["rise"] = (here - behind) / PROBE
	q["vcurv"] = (ahead + behind - 2.0 * here) / (PROBE * PROBE)
	# Sand gives way on the side of a dune: everything slides down there, the steeper the more. Hard ground holds.
	var tilt: float = (_sample(_h, x + nor.x * 2.5, z + nor.z * 2.5) - _sample(_h, x - nor.x * 2.5, z - nor.z * 2.5)) / 5.0
	var sandy: float = 1.0 if query_surface_at(world_pos, q) in [2, 14] else 0.0
	q["bank"] = lerpf(0.3, 0.72, sandy) * tilt
	q["tilt"] = tilt
	q["slip"] = sandy * smoothstep(0.05, 0.30, Vector2(maxf(float(q["slope"]), 0.35 * absf(float(q["slope"]))), tilt).length())
	# The edge of the field works like a wall: measured from the middle line of the field
	var mid: Vector2 = field.get_center()
	var half: Vector2 = field.size * 0.5
	if absf(x - mid.x) > half.x - 2.0:
		q.merge({ "pos": Vector3(mid.x, (q["pos"] as Vector3).y, z), "normal": Vector3.RIGHT, "lateral": x - mid.x, "barrier": half.x, "bank": 0.0 }, true)
	elif absf(z - mid.y) > half.y - 2.0:
		q.merge({ "pos": Vector3(x, (q["pos"] as Vector3).y, mid.y), "normal": Vector3.BACK, "lateral": z - mid.y, "barrier": half.y, "bank": 0.0 }, true)
	return q

func query_surface_at(world_pos: Vector3, _q: Dictionary) -> int:
	var x: float = world_pos.x
	var z: float = world_pos.z
	for p: Vector4 in _ponds:
		if Vector2(x - p.x, z - p.z).length_squared() < p.w * p.w * 2.0 and _sample(_h, x, z) < p.y - 0.08:
			return 5
	if _sample(_salt, x, z) > 0.5:
		return 13
	if _sample(_hard, x, z) > 0.5:
		return 1
	if maxf(absf(_sample(_lat, x, z)), _sample(_near, x, z) - 3.0) < PISTE:
		return 12
	return 14 if _sample(_soft, x, z) > 0.5 else 2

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

func _build_marks() -> void:
	# Oil drums mark the line through some of the gates
	for k in range(gates.size() - 1):
		var c: Dictionary = checkpoints[k]
		for side: float in [-1.0, 1.0]:
			for a: float in [-9.0, 9.0]:
				var p: Vector3 = (c["pos"] as Vector3) + (c["normal"] as Vector3) * side * 8.2 + (c["tan"] as Vector3) * a
				p.y = _sample(_h, p.x, p.z) - 0.05
				_add_knockable("barrel", p, 0.0, k * 4 + int(side) + 1)

## Still water, a little darker in the middle.
func _build_ponds() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = _shared_shader("""
shader_type spatial;
render_mode specular_schlick_ggx, shadows_disabled;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = sin(wpos.x * 1.3 + wpos.z * 0.7 + TIME * 0.9) + sin(wpos.z * 1.7 - wpos.x * 0.5 - TIME * 0.7);
	float far = length(UV - 0.5) * 2.0;
	vec3 col = mix(vec3(0.02, 0.17, 0.20), vec3(0.07, 0.36, 0.34), smoothstep(0.35, 0.85, far));
	float fres = pow(max(1.0 - max(dot(NORMAL, VIEW), 0.0), 0.001), 3.0);
	ALBEDO = mix(col, vec3(0.55, 0.66, 0.66), fres * 0.5 + 0.10 * smoothstep(1.2, 1.9, a));
	ROUGHNESS = 0.16;
	SPECULAR = 0.5;
}
""")
	for p: Vector4 in _ponds:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(28):
			for v: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * float(i) / 28.0), Vector2.from_angle(TAU * float(i + 1) / 28.0)]:
				st.set_normal(Vector3.UP)
				st.set_uv(v * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(Vector3(v.x, 0.0, v.y) * p.w * 1.35)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.position = Vector3(p.x, p.y, p.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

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
	# The straight line from gate to gate and the piste stay free of everything solid
	var is_clear := func(x: float, z: float, gate_gap_m: float, line_gap: float) -> bool:
		return not _near_gate(x, z, gate_gap_m) and _min_dist_to_track(x, z) > line_gap and not _near_piste(x, z, line_gap)
	for end: int in [0, 1]:
		_build_camp(put, end == 0)
	for g: Array in spec["mesas"]:
		for i in range(int(g[2])):
			var a: float = rng.randf() * TAU
			var d: float = float(g[3]) * sqrt((float(i) + 0.5) / float(g[2]))
			var x: float = float(g[0]) + cos(a) * d
			var z: float = float(g[1]) + sin(a) * d
			if is_clear.call(x, z, 26.0, 15.0):
				put.call("mesa", x, z, rng.randf() * TAU, rng.randf_range(0.9, 1.9), 1.0)
	for o: int in range(_ponds.size()):
		var g: Array = spec["palms"][o]
		for i in range(int(g[2]) + 5):
			var a: float = TAU * (float(i) + rng.randf() * 0.8) / float(int(g[2]) + 5)
			var d: float = _ponds[o].w * 1.35 + absf(rng.randfn(0.0, float(g[3]) * 0.3))
			var x: float = _ponds[o].x + cos(a) * d
			var z: float = _ponds[o].z + sin(a) * d
			if is_clear.call(x, z, 15.0, 7.0):
				put.call("palm" if i % 7 else "argan", x, z, rng.randf() * TAU, rng.randf_range(0.85, 1.3), 0.15)
	var herds: Array = []
	for g: Array in spec["camps"]:
		for i in range(3):
			var x: float = float(g[0]) + 13.0 * float(i - 1) + rng.randf_range(-2.0, 2.0)
			var z: float = float(g[1]) + rng.randf_range(-4.0, 4.0)
			if is_clear.call(x, z, 19.0, 12.0):
				put.call("berber", x, z, rng.randf_range(-0.6, 0.6), 1.15, 0.05)
		var herd: Array[Vector3] = []
		for i in range(4):
			var x: float = float(g[0]) + rng.randf_range(-20.0, 20.0)
			var z: float = float(g[1]) + rng.randf_range(11.0, 17.0)
			if is_clear.call(x, z, 15.0, 8.0):
				herd.append(Vector3(x, _sample(_h, x, z), z))
		if not herd.is_empty():
			herds.append(herd)
	for w: Dictionary in _ramps: # flags on both sides of the crest
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = (w["pos"] as Vector3) + (w["normal"] as Vector3) * side * 12.5
			put.call("jump_flag", p.x, p.z, atan2(-w["normal"].z, w["normal"].x) + 0.25 * side, 1.0, 0.0)
	for i in range(9, _piste.size() - 6, 9): # whitewashed stones along the piste
		var along: Vector3 = (_piste[i + 1] - _piste[i - 1]).normalized()
		var p: Vector3 = _piste[i] + Vector3(-along.z, 0.0, along.x) * (6.4 if (i / 9) % 2 else -6.4)
		if not _near_gate(p.x, p.z, 16.0) and _min_dist_to_track(p.x, p.z) > 4.0:
			put.call("pole_wueste", p.x, p.z, rng.randf() * TAU, 1.0, 0.0)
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
	for herd: Array[Vector3] in herds:
		crowd.add_herd(herd, SceneryKit.parts("camel"), rng)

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
	var uv: PackedVector2Array = []
	uv.resize(_h.size())
	var uv2: PackedVector2Array = []
	uv2.resize(_h.size())
	for j in range(_nz):
		for i in range(_nx):
			var k: int = j * _nx + i
			var dx: float = _h[j * _nx + mini(i + 1, _nx - 1)] - _h[j * _nx + maxi(i - 1, 0)]
			var dz: float = _h[mini(j + 1, _nz - 1) * _nx + i] - _h[maxi(j - 1, 0) * _nx + i]
			nor[k] = Vector3(-dx, 2.0 * CELL, -dz).normalized()
			col[k] = Color(_hard[k], _salt[k], _soft[k], _lat[k] / (2.0 * PISTE_REACH) + 0.5)
			uv[k] = Vector2(_relief[k], _green[k])
			uv2[k] = Vector2(minf(_near[k], 20.0), 0.0)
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
		arrays[Mesh.ARRAY_TEX_UV] = uv.slice(j0 * _nx, (j1 + 1) * _nx)
		arrays[Mesh.ARRAY_TEX_UV2] = uv2.slice(j0 * _nx, (j1 + 1) * _nx)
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
varying vec4 kind; // gravel plain, salt, loose sand, place across the piste
varying vec3 extra; // crest or hollow of small dunes, plants, metres to the piste

float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }

// Pebbles of different size: light on top, a dark rim below
float pebbles(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p) - 0.5;
	float r = 0.16 + 0.26 * hash(i + 7.0);
	vec2 off = (vec2(hash(i), hash(i + 31.0)) - 0.5) * 0.4;
	float d = length(f - off) / r;
	return (1.0 - smoothstep(0.75, 1.0, d)) * (0.5 + 0.8 * hash(i + 3.0)) - 0.55 * smoothstep(0.85, 1.05, d) * (1.0 - smoothstep(1.05, 1.5, d));
}

// Plates of dried salt: distance to the nearest edge and a brightness for each plate
vec2 plates(vec2 p) {
	vec2 i = floor(p);
	float a = 9.0;
	float b = 9.0;
	float shade = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = i + vec2(float(x), float(y));
		float d = length(c + 0.15 + 0.7 * vec2(hash(c), hash(c + 57.0)) - p);
		if (d < a) { b = a; a = d; shade = hash(c + 11.0); } else if (d < b) { b = d; }
	}
	return vec2(b - a, shade);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	kind = COLOR;
	extra = vec3(UV, UV2.x);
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
	// Small dunes: light crests, dark hollows
	sand *= 1.0 + 0.17 * extra.x;
	// Loose sand behind the crests: pale and lumpy, without ripples
	float lumps = vnoise(wpos.xz * 0.75) * 0.6 + fine * 0.4;
	vec3 loose = vec3(0.80, 0.655, 0.44) * (0.84 + 0.26 * lumps);
	sand = mix(sand, loose, smoothstep(0.34, 0.66, kind.b + (lumps - 0.5) * 0.25) * 0.9);
	// Plants around the ponds
	float leaf = smoothstep(0.35, 0.75, extra.y + (fine - 0.5) * 0.7 + (mid - 0.5) * 0.4) * smoothstep(0.02, 0.2, extra.y);
	sand = mix(sand, mix(vec3(0.16, 0.24, 0.07), vec3(0.34, 0.40, 0.14), fine), leaf * 0.9);
	// The piste: pressed, reddish ground with two ruts, worn away here and there
	float lat = (kind.a - 0.5) * 28.0;
	float aside = max(abs(lat), extra.z - 3.0);
	float worn = 1.0 - smoothstep(3.3, 5.2, aside + (mid - 0.5) * 2.2 + (fine - 0.5) * 0.8);
	worn *= 0.30 + 0.50 * smoothstep(0.25, 0.6, vnoise(wpos.xz * 0.045 + 50.0)) + 0.15 * fine;
	float rut = 1.0 - smoothstep(0.30, 0.72, abs(aside - 1.55 + (mid - 0.5) * 0.3));
	vec3 track = vec3(0.44, 0.315, 0.215) * (0.92 + 0.20 * fine) * (1.0 - (0.16 + 0.14 * mid) * rut);
	sand = mix(sand, track, worn);
	sand *= 1.0 + 0.12 * smoothstep(3.9, 4.7, aside) * (1.0 - smoothstep(4.9, 6.2, aside)); // thrown up at the edge
	// Gravel plain: gray brown with pebbles of three sizes
	vec2 gp = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz;
	float stones = (pebbles(wpos.xz * 1.15) + 0.8 * pebbles(gp * 2.1 + 13.0)) * near + 0.5 * pebbles(gp * 0.55 + 5.0);
	vec3 reg = mix(vec3(0.235, 0.205, 0.18), vec3(0.315, 0.27, 0.23), big) * (0.9 + 0.2 * fine) * (1.0 + 0.62 * stones);
	reg = mix(reg, track * 0.9, worn * 0.45);
	vec3 col = mix(sand, reg, smoothstep(0.42, 0.58, kind.r + (mid - 0.5) * 0.18));
	// Salt pan: white plates with cracks
	vec3 salt = vec3(0.62, 0.66, 0.70) * (0.90 + 0.12 * fine);
	if (kind.g > 0.2) {
		vec2 pl = plates(wpos.xz * 0.30 + vec2(mid, fine) * 0.25);
		float rim = 1.0 - smoothstep(0.03, 0.16, pl.x); // salt grows up at the edges of the plates
		salt *= (0.93 + 0.14 * pl.y) * (1.0 + (0.16 * rim - 0.42 * (1.0 - smoothstep(0.0, 0.045, pl.x))) * near);
	}
	salt = mix(salt, salt * vec3(0.78, 0.70, 0.60), worn * (0.35 + 0.5 * rut));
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
			c = c.lerp(Color("#6B3A1C"), 0.75 * (1.0 - smoothstep(3.0, 5.5, absf(_lat[k]))))
			c = c.lerp(Color("#4E8A3A"), 0.8 * smoothstep(0.3, 0.7, _green[k]))
			img.set_pixel(i, j, c)
	for p: Vector4 in _ponds:
		for j in range(h):
			for i in range(w):
				if Vector2(field.position.x + CELL * float(i) - p.x, field.position.y + CELL * float(j) - p.z).length() < p.w:
					img.set_pixel(i, j, Color("#2E8FA0"))
	return ImageTexture.create_from_image(img)
