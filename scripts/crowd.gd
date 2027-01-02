class_name Crowd
extends Node3D

## Spectators along the track: they wave, take pictures with flash, and jump aside when a car comes their way.
## Like in the days of Group B they stand on the road itself where there is no guard rail, and part just before the car.
## On platforms and grandstands they stay and duck. Nobody jumps over guard rails, rocks or anything else that stands there.
## Nobody can be hit: whoever is still in the way is moved to the side at once.
## Waving, hopping and the flashes happen in the shader; only people near a car cost time here.

const SIZE := 1.0 # life-size like the cars, whose roofs are at about 1.3 m
const SAFE := 2.5 # closer than this to the path of a car: jump
const LEAP_TIME := 0.45
const STAY := 1.6 # s until they dare to come back
const KINDS := {
	"sonnenwald": ["cheer", "photo", "cheer", "flag", "photo"],
	"regenwald": ["cheer", "photo", "brolly", "photo", "flag", "brolly"],
	"wueste": ["cheer", "photo", "cheer", "photo", "flag"],
	"schneenacht": ["cheer", "photo", "flag", "photo", "cheer"],
	"lissabon": ["cheer", "photo", "flag", "cheer", "photo"],
}
const CLOTHES := {
	"sonnenwald": ["#2F6FB5", "#F2C230", "#E8E4DA", "#C23B34", "#3C8C6E"],
	"regenwald": ["#F0B429", "#2E6B46", "#C73A32", "#27476E", "#E58A2B"],
	"wueste": ["#F4EBD8", "#2D5C9E", "#D9A85B", "#8E3F32", "#E7D3AE", "#3F8A86"],
	"schneenacht": ["#D63A32", "#2C6FC4", "#F08A24", "#1F9C8E", "#E9E4F0"],
	"lissabon": ["#C8313A", "#2E8B57", "#F4EBD8", "#F2C230", "#3F6FA3", "#1F2A38"],
}

class Person:
	var mm: MultiMesh
	var index: int
	var home: Vector3
	var at: Vector3
	var yaw: float
	var size: float
	var from: Vector3
	var to: Vector3
	var leap: float = -1.0 # >= 0: seconds since the jump
	var wait: float = 0.0
	var nerve: float = 0.8 # s before the car arrives they let go
	var on_road: bool = false
	var s: float = 0.0 # only for those on the road: position, side, and how far out they jump
	var side: float = 1.0
	var out: float = 0.0
	var time: float = LEAP_TIME
	var duck: float = 0.0 # 0..1, only on platforms
	var bulk: float = 0.0 # m wider than a person: camels

class Group:
	var people: Array[Person] = []
	var mid: Vector3
	var reach: float = 0.0
	var visited: bool = false
	var moving: bool = false
	var fixed: bool = false # on a platform or grandstand
	var around: PackedVector3Array = [] # x, z, radius of what stands nearby

var track: TrackBuilder
var biome: String
var groups: Array[Group] = []
var closeness: float = 0.0 # 0..1: how near the player is to the nearest group
var arrived: bool = false # the player has just reached a group; whoever plays the sound resets it
var scared: bool = false # somebody had to jump; same
var _stands: Array[Transform3D] = []
var _things: PackedVector3Array = [] # x, z, radius of all obstacles and scenery

static var _person_mat: ShaderMaterial
static var _flash_mat: ShaderMaterial

func setup(p_track: TrackBuilder, p_biome: String, grandstands: Array[Transform3D], density: float, scenery: Dictionary) -> void:
	track = p_track
	biome = p_biome
	_make_materials()
	_collect_things(scenery)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("crowd" + str(track.spec["id"]))
	for part: Dictionary in track.open_parts:
		_fill_open_part(part, rng, density)
	if not track.is_open_field:
		_fill_platforms(rng, density)
	for spots: Array[Vector3] in track.free_crowds:
		_add_group(spots, track.query_closest(spots[0].lerp(spots[-1], 0.5))["pos"], rng)
	for spots: Array[Vector3] in track.fixed_crowds:
		_add_group(spots, spots[0].lerp(spots[-1], 0.5) + (track.query_closest(spots[0])["pos"] as Vector3) - spots[0], rng, true)
	for xf: Transform3D in grandstands:
		_fill_grandstand(xf, rng, density)
	if not _stands.is_empty():
		track._add_multimesh_batch(SceneryKit.parts("platform"), _stands, false)

const BODY := 0.45 # m, half a person
const RAIL := 0.9 # m, the guard rail and a little room on both sides
const THIN := { "pine": 0.7, "birch": 0.6, "oak": 0.9, "palm": 0.6, "argan": 0.9, "fence": 1.6, "stonewall": 1.7, "rock": 1.5, "lantern": 0.4, "elk_sign": 0.4, "floodlight": 0.7, "fern": 0.0 }

func _collect_things(scenery: Dictionary) -> void:
	_things.clear()
	for c: Dictionary in track.collision_posts + track.knockables:
		var at: Vector3 = c["pos"]
		_things.append(Vector3(at.x, at.z, float(c["radius"])))
	for kind: String in scenery:
		var base: String = kind.trim_suffix("_snow")
		var size: float = THIN.get(base, 1.1)
		if kind in TrackBuilder.BUILDINGS:
			var box: Vector3 = (track._scenery_parts(kind)[0]["mesh"] as Mesh).get_aabb().size
			size = maxf(box.x, box.z) * 0.5
		if size > 0.0:
			for xf: Transform3D in scenery[kind]:
				_things.append(Vector3(xf.origin.x, xf.origin.z, size * xf.basis.x.length()))

func _things_near(mid: Vector3, reach: float) -> PackedVector3Array:
	var out: PackedVector3Array = []
	for o: Vector3 in _things:
		if Vector2(o.x - mid.x, o.y - mid.z).length() < reach + o.z:
			out.append(o)
	return out

## Can somebody get from a to b without climbing over an obstacle or the guard rail?
func _is_way_free(a: Vector3, b: Vector3, things: PackedVector3Array) -> bool:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	for o: Vector3 in things:
		var c := Vector2(o.x, o.y)
		var gap: float = Geometry2D.get_closest_point_to_segment(c, a2, b2).distance_to(c)
		if gap < o.z + BODY and gap < a2.distance_to(c) - 0.02: # stepping away from it is always fine
			return false
	var qa := track.query_closest(a)
	var from: float = absf(float(qa["lateral"])) - float(qa["barrier"])
	for u: float in [0.5, 1.0]:
		var q := track.query_closest(a.lerp(b, u))
		if float(q["open"]) >= TrackBuilder.OPEN_FROM:
			continue
		var to: float = absf(float(q["lateral"])) - float(q["barrier"])
		if signf(to) != signf(from) or (absf(to) < RAIL and absf(to) < absf(from)):
			return false
	return true

## The landing closest to the wanted one that can be reached, or the starting point if there is none.
func _landing(p: Person, g: Group, want: Vector3) -> Vector3:
	var step: Vector3 = want - p.at
	step.y = 0.0
	for turn: float in [0.0, 0.45, -0.45, 0.85, -0.85]:
		for far: float in [1.0, 1.35]:
			var to: Vector3 = p.at + step.rotated(Vector3.UP, turn) * far
			if _is_way_free(p.at, to, g.around):
				return to
	return p.at

# ------------------------------------------------------------------ places

func _fill_open_part(part: Dictionary, rng: RandomNumberGenerator, density: float) -> void:
	var side: float = part["side"]
	var s0: float = track.cum_len[part["a"]] + 17.0
	var s1: float = track.cum_len[part["b"]] - 17.0
	var count: int = clampi(int((s1 - s0) / 30.0) + 1, 1, 4)
	for k in range(count):
		var s: float = lerpf(s0, s1, (float(k) + rng.randf_range(0.3, 0.7)) / float(count))
		var spots: Array[Vector3] = []
		var near := _things_near(track.sample_at_s(s)["pos"], 34.0)
		for _i in range(maxi(int(rng.randi_range(13, 19) * density), 5)):
			for _try in range(5):
				var ps: float = clampf(s + rng.randf_range(-11.0, 11.0), s0 - 2.0, s1 + 2.0)
				var q := track.sample_at_s(ps)
				# A third on the road, a third at its very edge, the others in the meadow in front of the ditch
				var who: float = rng.randf()
				var beyond: float = rng.randf_range(0.0, 4.5)
				if not _is_open(ps, side):
					continue # where the rail begins they would be trapped between it and the road
				if who < 0.36:
					beyond = -TrackBuilder.SHOULDER - rng.randf_range(0.2, minf(3.0, float(q["hw"]) * 0.5))
				elif who < 0.72:
					beyond = -TrackBuilder.SHOULDER + rng.randf_range(0.0, 2.6)
				var p: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * side * (float(q["hw"]) + TrackBuilder.SHOULDER + beyond)
				if spots.any(func(o: Vector3) -> bool: return o.distance_squared_to(p) < 1.7) or _is_blocked(p, 2.8 if beyond < 0.4 - TrackBuilder.SHOULDER else 1.0):
					continue
				# There must be a way out
				var hw: float = float(q["hw"])
				var out: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * side * maxf(hw + 2.8, hw + TrackBuilder.SHOULDER + beyond + 2.2)
				if not _is_way_free(p, out, near):
					continue
				p.y = (track.query_closest(p)["pos"] as Vector3).y + 0.05
				spots.append(p)
				break
		_add_group(spots, (track.sample_at_s(s - 9.0)["pos"] as Vector3), rng)

func _is_open(s: float, side: float) -> bool:
	var i: int = clampi(track.cum_len.bsearch(s), 0, track.sample_n - 1)
	for k: int in [-3, 0, 3]:
		if track.open_at(clampi(i + k, 0, track.sample_n - 1), side) < TrackBuilder.OPEN_FROM:
			return false
	return true

## Wooden platforms behind the guard rail, high enough to look over it.
func _fill_platforms(rng: RandomNumberGenerator, density: float) -> void:
	var wanted: Array[float] = [26.0, track.total_length - 12.0]
	for c: float in track.crests:
		wanted.append(c + 14.0)
	var s := 70.0
	while s < track.total_length - 50.0:
		wanted.append(s + rng.randf_range(-15.0, 15.0))
		s += 95.0 / density
	var used: Array[float] = []
	for at: float in wanted:
		if used.any(func(o: float) -> bool: return absf(o - at) < 32.0) or track._near_split(at) or track.in_passage(at, 10.0):
			continue
		var first: float = -1.0 if rng.randf() < 0.5 else 1.0
		for side: float in [first, -first]:
			var q := track.sample_at_s(at)
			var lat: float = float(q["hw"]) + TrackBuilder.SHOULDER + 1.9
			var mid: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * side * lat
			if track.is_open_near(at, side, 9.0) or side * float(q["curvature"]) > 0.02 or absf(float(q["curvature"])) > 0.045:
				continue
			if track._river_defs.any(func(rd: Dictionary) -> bool: return absf(mid.z - track._river_center_z(rd, mid.x)) < 14.0):
				continue
			var back: Vector3 = mid + (q["normal"] as Vector3) * side * 3.0
			if sqrt(track._line_closest(back.x, back.z).x) < lat + 2.5 or (track.joker != null and sqrt(track.joker._line_closest(mid.x, mid.z).x) < 16.0):
				continue
			var t: Vector3 = q["tan"]
			var nor: Vector3 = (q["normal"] as Vector3) * -side # towards the road
			var along := Vector3(t.x, float(q["slope"]), t.z).normalized()
			var right: Vector3 = along * signf(along.dot(Vector3.UP.cross(nor)))
			_stands.append(Transform3D(Basis(right, nor.cross(right).normalized(), nor), mid + Vector3(0, 0.55, 0)))
			var spots: Array[Vector3] = []
			for k in range(6):
				if rng.randf() < 0.8 * density:
					spots.append(mid + Vector3(0, 0.66, 0) + right * (float(k) * 1.05 - 2.6 + rng.randf_range(-0.15, 0.15)) + nor * rng.randf_range(-0.3, 0.45))
			_add_group(spots, track.sample_at_s(at - 6.0)["pos"], rng, true)
			used.append(at)
			break

## Four rows of benches, see prop_tribune.glb.
func _fill_grandstand(xf: Transform3D, rng: RandomNumberGenerator, density: float) -> void:
	var spots: Array[Vector3] = []
	for row in range(4):
		for k in range(8):
			if rng.randf() < 0.62 * density:
				spots.append(xf * Vector3(float(k) * 1.6 - 5.6 + rng.randf_range(-0.25, 0.25), 1.37 + 0.72 * float(row), 2.42 - 1.18 * float(row)))
	_add_group(spots, xf * Vector3(0, 0, 30), rng, true)

## On the road they keep more room around obstacles, so that those stay easy to see.
func _is_blocked(p: Vector3, room: float) -> bool:
	for c: Dictionary in track.collision_posts + track.knockables:
		if Vector2(p.x - (c["pos"] as Vector3).x, p.z - (c["pos"] as Vector3).z).length() < float(c["radius"]) + room:
			return true
	return false

func _add_group(spots: Array[Vector3], look_at_pos: Vector3, rng: RandomNumberGenerator, fixed: bool = false) -> void:
	if spots.is_empty():
		return
	var g := Group.new()
	g.fixed = fixed
	var by_kind: Dictionary = {}
	for i in range(spots.size()):
		var kind: String = KINDS[biome][(i + rng.randi() % 2) % KINDS[biome].size()]
		if kind == "flag" and by_kind.has("flag"):
			kind = "cheer" # one flag per group is enough
		if not by_kind.has(kind):
			by_kind[kind] = [] as Array[Vector3]
		(by_kind[kind] as Array[Vector3]).append(spots[i])
		g.mid += spots[i] / float(spots.size())
	for p: Vector3 in spots:
		g.reach = maxf(g.reach, p.distance_to(g.mid))
	if not fixed:
		g.around = _things_near(g.mid, g.reach + 10.0)
	for kind: String in by_kind:
		var list: Array[Vector3] = by_kind[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true # without them the web renderer shows the colors of the model as black
		mm.use_custom_data = true
		mm.mesh = SpectatorKit.mesh(biome, kind, _person_mat, _flash_mat)
		mm.instance_count = list.size()
		for i in range(list.size()):
			var p := Person.new()
			p.mm = mm
			p.index = i
			p.home = list[i]
			p.at = p.home
			var d: Vector3 = look_at_pos - p.home
			p.nerve = rng.randf_range(0.62, 0.92)
			var q := track.query_closest(p.home)
			if not fixed and not track.is_open_field and absf(float(q["lateral"])) < float(q["hw"]) + 0.6 and not q.has("js"):
				p.on_road = true
				p.s = q["s"]
				p.side = signf(float(q["lateral"]))
				p.out = float(q["hw"]) + rng.randf_range(0.7, 2.6)
			p.yaw = atan2(d.x, d.z) + rng.randf_range(-0.35, 0.35)
			p.size = SIZE * rng.randf_range(0.88, 1.08)
			var col := Color(str((CLOTHES[biome] as Array)[rng.randi() % (CLOTHES[biome] as Array).size()]))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(col.r, col.g, col.b, rng.randf()))
			_show(p, 0.0, Vector3.ZERO)
			g.people.append(p)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(GraphicsSettings.get_profile().get("veg_shadow", false)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 5.0 # they leave their places
		add_child(mi)
	groups.append(g)

## Animals that stand about freely: they jump aside like people do, only with more room.
func add_herd(spots: Array[Vector3], look: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	var g := Group.new()
	for at: Vector3 in spots:
		g.mid += at / float(spots.size())
	for at: Vector3 in spots:
		g.reach = maxf(g.reach, at.distance_to(g.mid))
	g.visited = true
	g.around = _things_near(g.mid, g.reach + 12.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = look[0]["mesh"]
	mm.instance_count = spots.size()
	for i in range(spots.size()):
		var p := Person.new()
		p.mm = mm
		p.index = i
		p.home = spots[i]
		p.at = p.home
		p.bulk = 1.1
		p.nerve = rng.randf_range(0.85, 1.1)
		p.yaw = rng.randf() * TAU
		p.size = rng.randf_range(0.92, 1.08)
		mm.set_instance_color(i, Color.WHITE)
		_show(p, 0.0, Vector3.ZERO)
		g.people.append(p)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if look[0].has("mat"):
		mi.material_override = look[0]["mat"]
	mi.extra_cull_margin = 6.0
	add_child(mi)
	groups.append(g)

func _show(p: Person, lift: float, lean: Vector3) -> void:
	var b := Basis(Vector3.UP, p.yaw)
	if lean != Vector3.ZERO:
		b = Basis(Vector3.UP.cross(lean).normalized(), 0.55 * minf(lift, 1.0)) * b
	p.mm.set_instance_transform(p.index, Transform3D(b * Basis.from_scale(Vector3(1.0 + 0.12 * p.duck, 1.0 - 0.42 * p.duck, 1.0 + 0.12 * p.duck) * p.size), p.at + Vector3(0, lift, 0)))

# ------------------------------------------------------------------ what happens

func _physics_process(delta: float) -> void:
	closeness = 0.0
	var cars: Array = track.cars
	if cars.is_empty() or groups.is_empty():
		return
	for car: CarController in cars:
		if car.is_player:
			_person_mat.set_shader_parameter("hero", car.global_position)
			_flash_mat.set_shader_parameter("hero", car.global_position)
	for g: Group in groups:
		var near: Array[CarController] = []
		for car: CarController in cars:
			var gap: float = car.global_position.distance_to(g.mid) - g.reach
			if gap < maxf(34.0, car.speed * 1.1):
				near.append(car)
			if car.is_player:
				closeness = maxf(closeness, 1.0 - smoothstep(6.0, 75.0, gap))
				if gap < 26.0 and not g.visited:
					g.visited = true
					arrived = true
				elif gap > 90.0:
					g.visited = false
		if near.is_empty() and not g.moving:
			continue
		g.moving = false
		if g.fixed:
			for p: Person in g.people:
				_duck(p, g, near, delta)
			continue
		for p: Person in g.people:
			if p.leap < 0.0 or p.leap >= p.time:
				for car: CarController in near:
					if _must_part(p, g, car) or _must_jump(p, g, car):
						break
			if p.leap >= 0.0 or p.at != p.home:
				g.moving = true
				_move(p, g, near, delta)

## On a platform: crouch while a car rushes by right below.
func _duck(p: Person, g: Group, near: Array[CarController], delta: float) -> void:
	var low := false
	for car: CarController in near:
		if car.speed > 9.0:
			var rel := Vector2(p.at.x - car.global_position.x, p.at.z - car.global_position.z)
			var v := Vector2(car.velocity.x, car.velocity.z)
			var t: float = clampf(rel.dot(v) / maxf(v.length_squared(), 1.0), 0.0, p.nerve * 0.7)
			low = low or (rel - v * t).length() < 7.0
	var duck: float = move_toward(p.duck, 1.0 if low else 0.0, delta * (7.0 if low else 2.2))
	if duck != p.duck:
		p.duck = duck
		_show(p, 0.0, Vector3.ZERO)
	g.moving = g.moving or p.duck > 0.0

func _must_jump(p: Person, g: Group, car: CarController) -> bool:
	if car.speed < 3.0 or absf(car.global_position.y - p.at.y) > 2.2:
		return false
	var rel := Vector2(p.at.x - car.global_position.x, p.at.z - car.global_position.z)
	var v := Vector2(car.velocity.x, car.velocity.z)
	var t: float = clampf(rel.dot(v) / v.length_squared(), 0.0, p.nerve)
	var miss: Vector2 = rel - v * t
	var dist: float = miss.length()
	# A car sliding off the road does not keep its line: give it more room, and never wait when it is this close
	var safe: float = SAFE + p.bulk + (1.3 if absf(car.lane_lat) > 5.5 else 0.0)
	if (dist > safe or t <= 0.0) and not (rel.length() < 4.0 + p.bulk and rel.dot(v) > 0.0) and rel.length() > 1.9 + p.bulk:
		return false
	# To the side on which they stand anyway; in the middle of the path away from the road
	var q := track.query_closest(p.at)
	if p.on_road and absf(float(q["lateral"])) < float(q["hw"]) and not car.on_joker:
		return false # see _must_part
	var away: Vector3 = (q["normal"] as Vector3) * signf(float(q["lateral"])) if not track.is_open_field else Vector3(-v.y, 0.0, v.x).normalized()
	var dir := Vector3(miss.x, 0, miss.y).normalized() if dist > 0.7 else away
	if dir.dot(away) < 0.0 and absf(float(q["lateral"])) > float(q["hw"]) - 1.0:
		dir = away # never from the edge onto the road
	var to := _landing(p, g, p.at + dir * maxf(safe + 1.4 - dist, 1.2))
	if to == p.at:
		return false
	p.from = p.at
	p.to = to
	_leap(p, car)
	if car.is_player and p.bulk == 0.0:
		scared = true
	return true

## Those on the road clear it for every car, one after the other like a wave, whatever line it takes.
func _must_part(p: Person, g: Group, car: CarController) -> bool:
	if not p.on_road or car.on_joker or car.speed < 3.0:
		return false
	var gap: float = p.s - car.current_s
	if not track.is_rally_stage:
		gap = wrapf(gap, -track.total_length * 0.5, track.total_length * 0.5)
	if gap < -2.0 or gap > car.speed * p.nerve + 2.5:
		return false
	var q := track.sample_at_s(p.s)
	var n: Vector3 = (q["normal"] as Vector3) * p.side
	var lat: float = (p.at - (q["pos"] as Vector3)).dot(n)
	var want: float = clampf(maxf(p.out, car.lane_lat * p.side + SAFE + 1.2), lat, float(q["hw"]) + TrackBuilder.SHOULDER + 5.0)
	if want - lat < 0.4:
		return false
	var to := _landing(p, g, p.at + n * (want - lat))
	if to == p.at:
		return false
	p.from = p.at
	p.to = to
	_leap(p, car)
	return true

func _leap(p: Person, car: CarController) -> void:
	p.to.y = (track.query_closest(p.to)["pos"] as Vector3).y + 0.05
	p.leap = 0.0
	p.time = clampf(p.from.distance_to(p.to) / 8.5, 0.34, 0.58)
	p.wait = STAY + fposmod(p.home.x, 1.0)
	p.yaw = atan2(car.global_position.x - p.at.x, car.global_position.z - p.at.z)

func _move(p: Person, g: Group, near: Array[CarController], delta: float) -> void:
	var lift := 0.0
	var lean := Vector3.ZERO
	if p.leap >= 0.0 and p.leap < p.time:
		p.leap += delta
		var u: float = minf(p.leap / p.time, 1.0)
		p.at = p.from.lerp(p.to, 1.0 - (1.0 - u) * (1.0 - u))
		lift = sin(u * PI) * 0.8
		lean = p.to - p.from
	elif p.leap >= 0.0:
		p.wait -= delta
		if p.wait <= 0.0 and not near.any(func(c: CarController) -> bool: return c.global_position.distance_squared_to(p.home) < 80.0):
			if _is_way_free(p.at, p.home, g.around):
				p.leap = -1.0
			else: # something is in between: be back there when nobody is looking
				p.wait = 0.5
				if near.is_empty() and closeness <= 0.0:
					p.at = p.home
					p.leap = -1.0
	else: # back to the old place
		var left: Vector3 = p.home - p.at
		p.at = p.home if left.length() < 2.0 * delta else p.at + left.normalized() * 2.0 * delta
		lift = absf(sin(left.length() * 4.0)) * 0.08
	for car: CarController in near: # never inside a car
		var rel := Vector3(p.at.x - car.global_position.x, 0, p.at.z - car.global_position.z)
		if rel.length_squared() < pow(1.7 + p.bulk, 2.0) and absf(car.global_position.y - p.at.y) < 2.2:
			var out: Vector3 = rel.normalized() if rel.length_squared() > 0.01 else car.get_right_vec()
			var push: float = 1.7 + p.bulk - rel.length()
			for turn: float in [0.0, 0.7, -0.7, 1.3, -1.3]:
				var to: Vector3 = p.at + out.rotated(Vector3.UP, turn) * push
				if _is_way_free(p.at, to, g.around):
					out = out.rotated(Vector3.UP, turn)
					break
			p.at += out * push
			p.to = p.at
			if p.leap < 0.0:
				p.leap = p.time
				p.wait = STAY
	_show(p, lift, lean)

# ------------------------------------------------------------------ look

static func _make_materials() -> void:
	if _person_mat != null:
		return
	var body := Shader.new()
	body.code = """shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 hero = vec3(0.0, -999.0, 0.0);
varying vec3 tint;
void vertex() { // UV.x: share of the color of the clothes, UV.y: 0..1 arm, 2..4 cloth of a flag
	float ph = INSTANCE_CUSTOM.a * 6.283;
	tint = INSTANCE_CUSTOM.rgb;
	float near = 1.0 - smoothstep(18.0, 60.0, distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, hero));
	if (UV.y > 1.5) {
		VERTEX.z += sin(TIME * 7.0 + ph - VERTEX.x * 3.5) * 0.14 * (UV.y - 2.0);
	} else {
		VERTEX.x += sin(TIME * (8.0 + ph * 0.4) + ph) * 0.24 * UV.y * (0.2 + 0.8 * near);
	}
	VERTEX.y += max(sin(TIME * (7.0 + ph * 0.5) + ph * 3.0), 0.0) * 0.24 * near * step(0.4, fract(ph * 1.7));
}
void fragment() {
	ALBEDO = mix(pow(COLOR.rgb, vec3(2.2)), pow(tint, vec3(1.7)), UV.x);
	ROUGHNESS = 0.95;
	if (UV.y > 1.5) { NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; } // flags are bright on both sides
}
"""
	_person_mat = ShaderMaterial.new()
	_person_mat.shader = body
	var flash := Shader.new()
	flash.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 hero = vec3(0.0, -999.0, 0.0);
void vertex() { // a star facing the camera, a few frames long, only while the player is near
	float ph = INSTANCE_CUSTOM.a;
	vec4 at = MODELVIEW_MATRIX * vec4(0.0, 1.5, 0.55, 1.0);
	float near = 1.0 - smoothstep(30.0, 62.0, distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, hero));
	float slot = mod(floor(TIME * 10.0 + ph * 10.0), 89.0);
	float luck = fract(sin(slot * 12.9898 + ph * 78.233) * 437.5453);
	float fire = step(1.0 - 0.055 * near, luck) * step(0.01, near);
	at.xy += (UV - 0.5) * 4.6 * fire;
	at.z += 0.6;
	POSITION = PROJECTION_MATRIX * at;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float rays = exp(-abs(p.x) * 26.0) * (1.0 - abs(p.y)) + exp(-abs(p.y) * 26.0) * (1.0 - abs(p.x));
	float glow = exp(-d * 7.0) * 1.6 + rays * 0.75;
	ALBEDO = vec3(1.0, 0.98, 0.92) * glow * (1.0 - smoothstep(0.75, 1.0, d));
}
"""
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = flash
