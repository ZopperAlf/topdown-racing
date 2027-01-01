class_name Crowd
extends Node3D

## Spectators along the track: they wave, take pictures with flash, and jump aside when a car comes their way.
## Nobody can be hit: whoever is still in the way is moved to the side at once.
## Waving, hopping and the flashes happen in the shader; only people near a car cost time here.

const SIZE := 1.3 # a little larger than life, the camera is far away
const SAFE := 2.5 # closer than this to the path of a car: jump
const LEAP_TIME := 0.45
const STAY := 1.6 # s until they dare to come back
const KINDS := {
	"sonnenwald": ["cheer", "photo", "cheer", "flag", "photo"],
	"regenwald": ["cheer", "photo", "brolly", "photo", "flag", "brolly"],
	"wueste": ["cheer", "photo", "cheer", "photo", "flag"],
	"schneenacht": ["cheer", "photo", "flag", "photo", "cheer"],
}
const CLOTHES := {
	"sonnenwald": ["#2F6FB5", "#F2C230", "#E8E4DA", "#C23B34", "#3C8C6E"],
	"regenwald": ["#F0B429", "#2E6B46", "#C73A32", "#27476E", "#E58A2B"],
	"wueste": ["#F4EBD8", "#2D5C9E", "#D9A85B", "#8E3F32", "#E7D3AE", "#3F8A86"],
	"schneenacht": ["#D63A32", "#2C6FC4", "#F08A24", "#1F9C8E", "#E9E4F0"],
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

class Group:
	var people: Array[Person] = []
	var mid: Vector3
	var reach: float = 0.0
	var visited: bool = false
	var moving: bool = false

var track: TrackBuilder
var biome: String
var groups: Array[Group] = []
var closeness: float = 0.0 # 0..1: how near the player is to the nearest group
var arrived: bool = false # the player has just reached a group; whoever plays the sound resets it
var scared: bool = false # somebody had to jump; same
var _stands: Array[Transform3D] = []

static var _person_mat: ShaderMaterial
static var _flash_mat: ShaderMaterial

func setup(p_track: TrackBuilder, p_biome: String, grandstands: Array[Transform3D], density: float) -> void:
	track = p_track
	biome = p_biome
	_make_materials()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("crowd" + str(track.spec["id"]))
	for part: Dictionary in track.open_parts:
		_fill_open_part(part, rng, density)
	_fill_platforms(rng, density)
	for xf: Transform3D in grandstands:
		_fill_grandstand(xf, rng, density)
	if not _stands.is_empty():
		track._add_multimesh_batch(SceneryKit.parts("platform"), _stands, false)

# ------------------------------------------------------------------ places

func _fill_open_part(part: Dictionary, rng: RandomNumberGenerator, density: float) -> void:
	var side: float = part["side"]
	var s0: float = track.cum_len[part["a"]] + 17.0
	var s1: float = track.cum_len[part["b"]] - 17.0
	var count: int = clampi(int((s1 - s0) / 46.0) + 1, 1, 3)
	for k in range(count):
		var s: float = lerpf(s0, s1, (float(k) + rng.randf_range(0.3, 0.7)) / float(count))
		var spots: Array[Vector3] = []
		for _i in range(maxi(int(rng.randi_range(8, 14) * density), 4)):
			for _try in range(5):
				var ps: float = clampf(s + rng.randf_range(-8.0, 8.0), s0 - 2.0, s1 + 2.0)
				var q := track.sample_at_s(ps)
				# The brave ones stand on the shoulder, most of them in the meadow in front of the ditch
				var beyond: float = rng.randf_range(-1.6, 0.4) if rng.randf() < 0.22 else rng.randf_range(0.5, 5.6)
				var p: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * side * (float(q["hw"]) + TrackBuilder.SHOULDER + beyond)
				if spots.any(func(o: Vector3) -> bool: return o.distance_squared_to(p) < 1.7) or _is_blocked(p):
					continue
				p.y = (track.query_closest(p)["pos"] as Vector3).y + 0.05
				spots.append(p)
				break
		_add_group(spots, (track.sample_at_s(s - 9.0)["pos"] as Vector3), rng)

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
		if used.any(func(o: float) -> bool: return absf(o - at) < 32.0) or track._near_split(at):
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
			_add_group(spots, track.sample_at_s(at - 6.0)["pos"], rng)
			used.append(at)
			break

## Four rows of benches, see prop_tribune.glb.
func _fill_grandstand(xf: Transform3D, rng: RandomNumberGenerator, density: float) -> void:
	var spots: Array[Vector3] = []
	for row in range(4):
		for k in range(8):
			if rng.randf() < 0.62 * density:
				spots.append(xf * Vector3(float(k) * 1.6 - 5.6 + rng.randf_range(-0.25, 0.25), 1.37 + 0.72 * float(row), 2.42 - 1.18 * float(row)))
	_add_group(spots, xf * Vector3(0, 0, 30), rng)

func _is_blocked(p: Vector3) -> bool:
	for c: Dictionary in track.collision_posts + track.knockables:
		if Vector2(p.x - (c["pos"] as Vector3).x, p.z - (c["pos"] as Vector3).z).length() < float(c["radius"]) + 1.0:
			return true
	return false

func _add_group(spots: Array[Vector3], look_at_pos: Vector3, rng: RandomNumberGenerator) -> void:
	if spots.is_empty():
		return
	var g := Group.new()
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

func _show(p: Person, lift: float, lean: Vector3) -> void:
	var b := Basis(Vector3.UP, p.yaw)
	if lean != Vector3.ZERO:
		b = Basis(Vector3.UP.cross(lean).normalized(), 0.55 * minf(lift, 1.0)) * b
	p.mm.set_instance_transform(p.index, Transform3D(b * Basis.from_scale(Vector3.ONE * p.size), p.at + Vector3(0, lift, 0)))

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
			if gap < 34.0:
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
		for p: Person in g.people:
			if p.leap < 0.0:
				for car: CarController in near:
					if _must_jump(p, car):
						break
			if p.leap >= 0.0 or p.at != p.home:
				g.moving = true
				_move(p, near, delta)

func _must_jump(p: Person, car: CarController) -> bool:
	if car.speed < 3.0 or absf(car.global_position.y - p.at.y) > 2.2:
		return false
	var rel := Vector2(p.at.x - car.global_position.x, p.at.z - car.global_position.z)
	var v := Vector2(car.velocity.x, car.velocity.z)
	var t: float = clampf(rel.dot(v) / v.length_squared(), 0.0, 0.95)
	var miss: Vector2 = rel - v * t
	var dist: float = miss.length()
	if dist > SAFE or (t <= 0.0 and dist > 1.9):
		return false
	# To the side on which they stand anyway; in the middle of the path away from the road
	var q := track.query_closest(p.at)
	var away: Vector3 = (q["normal"] as Vector3) * signf(float(q["lateral"]))
	var dir := Vector3(miss.x, 0, miss.y).normalized() if dist > 0.7 else away
	p.from = p.at
	p.to = p.at + dir * (SAFE + 0.9 - dist)
	p.to.y = (track.query_closest(p.to)["pos"] as Vector3).y + 0.05
	p.leap = 0.0
	p.wait = STAY + fposmod(p.home.x, 1.0)
	p.yaw = atan2(car.global_position.x - p.at.x, car.global_position.z - p.at.z)
	if car.is_player:
		scared = true
	return true

func _move(p: Person, near: Array[CarController], delta: float) -> void:
	var lift := 0.0
	var lean := Vector3.ZERO
	if p.leap >= 0.0 and p.leap < LEAP_TIME:
		p.leap += delta
		var u: float = minf(p.leap / LEAP_TIME, 1.0)
		p.at = p.from.lerp(p.to, 1.0 - (1.0 - u) * (1.0 - u))
		lift = sin(u * PI) * 0.8
		lean = p.to - p.from
	elif p.leap >= 0.0:
		p.wait -= delta
		if p.wait <= 0.0:
			p.leap = -1.0
	else: # back to the old place
		var left: Vector3 = p.home - p.at
		p.at = p.home if left.length() < 2.0 * delta else p.at + left.normalized() * 2.0 * delta
		lift = absf(sin(left.length() * 4.0)) * 0.08
	for car: CarController in near: # never inside a car
		var rel := Vector3(p.at.x - car.global_position.x, 0, p.at.z - car.global_position.z)
		if rel.length_squared() < 2.9 and absf(car.global_position.y - p.at.y) < 2.2:
			var out: Vector3 = rel.normalized() if rel.length_squared() > 0.01 else car.get_right_vec()
			p.at += out * (1.7 - rel.length())
			p.to = p.at
			if p.leap < 0.0:
				p.leap = LEAP_TIME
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
