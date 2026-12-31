class_name TrackBuilder
extends Node3D

## Art-of-Rally inspired Scandinavian golden-hour circuit builder.
## Generates rolling sculpted 3D terrain surrounding a flat-cradled spline tarmac road
## with smooth procedural asphalt/gravel shaders, continuous extruded curbs,
## guardrails, pine/birch forests, boulders, rally tents, gantries, and jump ramps.

const ROAD_HALF_WIDTH := 6.6
const GRAVEL_WIDTH := 2.25 # 6.6..8.85 = SAND, 8.85..10.8 = ERDE
const CURB_WIDTH := 1.05
const WALL_HALF_WIDTH := 10.8
const SAMPLE_COUNT := 260
const ROAD_Y := 0.06

var is_rally_stage: bool = false

var points: Array[Vector3] = []
var tangents: Array[Vector3] = []
var normals: Array[Vector3] = []
var curvatures: Array[float] = []
var cum_len: Array[float] = []
var total_length: float = 1.0

var boost_pads: Array[Dictionary] = []
var ramps: Array[Dictionary] = []
var checkpoints: Array[Dictionary] = []
var collision_posts: Array[Dictionary] = []
var puddles: Array[Dictionary] = []
var streams: Array[Dictionary] = []

var _arch_scene: PackedScene
var _ramp_scene: PackedScene
var _pine_scene: PackedScene
var _birch_scene: PackedScene
var _rock_scene: PackedScene
var _tent_scene: PackedScene
var _tribune_scene: PackedScene

var _boost_shader: Shader
var _water_shader: Shader

func build(p_rally_stage: bool = false) -> void:
	is_rally_stage = p_rally_stage
	_arch_scene    = load("res://assets/models/prop_arch.glb")
	_ramp_scene    = load("res://assets/models/prop_ramp.glb")
	_pine_scene    = load("res://assets/models/prop_pine.glb")
	_birch_scene   = load("res://assets/models/prop_birch.glb")
	_rock_scene    = load("res://assets/models/prop_boulder.glb")
	_tent_scene    = load("res://assets/models/prop_tent.glb")
	_tribune_scene = load("res://assets/models/prop_tribune.glb")

	_create_boost_shader()
	_create_water_shader()
	_sample_spline()
	_build_rolling_terrain()
	_build_gravel_shoulder()
	_build_road_mesh()
	_build_smooth_curbs()
	_build_rally_guardrails()
	_build_start_finish_graphics()
	collision_posts.clear()
	if is_rally_stage:
		_build_rally_checkpoints()
		_build_rally_water_features()
	# Boost pads intentionally disabled per user preference
	boost_pads.clear()
	_place_ramps()
	_place_scenic_props()

func _control_points() -> Array[Vector3]:
	if is_rally_stage:
		# EPIC long scrolling Nordic A -> B Special Stage (~490m!) winding from South to North!
		return [
			Vector3( -6.0, 0.0,   72.0), # A: Start Service Village (fast tarmac launch)
			Vector3( -6.0, 0.0,   38.0), # Straight launch into first sweeper
			Vector3( 22.0, 0.0,   14.0), # Fast right 4 -> gravel transition
			Vector3(  6.0, 0.0,  -16.0), # Left 3 gravel bend
			Vector3(-34.0, 0.0,  -26.0), # Sweeping left 3 -> Hairpin approach!
			Vector3(-42.0, 0.0,  -56.0), # Hairpin Right 1 (dramatic rally drift!)
			Vector3(  4.0, 0.0,  -66.0), # Forest mud sprint + puddles!
			Vector3( 42.0, 0.0,  -84.0), # First wide flowing stream ford!
			Vector3( 36.0, 0.0, -122.0), # Tight Left 2 switchback
			Vector3(-14.0, 0.0, -138.0), # Long wide golden sand sweeper
			Vector3(-48.0, 0.0, -168.0), # Fast Right 3 crest (jump ramp!)
			Vector3(-22.0, 0.0, -206.0), # Second sparkling valley stream ford!
			Vector3( 28.0, 0.0, -222.0), # Gravel chicane + puddles
			Vector3( 38.0, 0.0, -258.0), # Fast Left 4 onto final tarmac
			Vector3(  4.0, 0.0, -296.0), # B: Mountain Finish Arch!
		]
	return [
		Vector3(  0.0, 0.0,  29.0),
		Vector3( 30.0, 0.0,  29.0),
		Vector3( 54.0, 0.0,  16.0),
		Vector3( 55.0, 0.0, -10.0),
		Vector3( 35.0, 0.0, -28.0),
		Vector3( 10.0, 0.0, -16.0),
		Vector3(-18.0, 0.0, -29.0),
		Vector3(-46.0, 0.0, -24.0),
		Vector3(-56.0, 0.0,  -2.0),
		Vector3(-46.0, 0.0,  22.0),
		Vector3(-24.0, 0.0,  29.0),
	]

func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1) +
		(-p0 + p2) * t +
		(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
		(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

func _sample_spline() -> void:
	var ctrl := _control_points()
	var n_ctrl: int = ctrl.size()
	var dense: Array[Vector3] = []
	var dense_len: Array[float] = [0.0]
	var steps_per_seg := 36
	var seg_count: int = (n_ctrl - 1) if is_rally_stage else n_ctrl
	for i in range(seg_count):
		var p0: Vector3 = ctrl[maxi(i - 1, 0)] if is_rally_stage else ctrl[(i - 1 + n_ctrl) % n_ctrl]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[mini(i + 1, n_ctrl - 1)] if is_rally_stage else ctrl[(i + 1) % n_ctrl]
		var p3: Vector3 = ctrl[mini(i + 2, n_ctrl - 1)] if is_rally_stage else ctrl[(i + 2) % n_ctrl]
		for k in range(steps_per_seg):
			var t: float = float(k) / float(steps_per_seg)
			var pt: Vector3 = _catmull_rom(p0, p1, p2, p3, t)
			pt.y = 0.0
			if not dense.is_empty():
				dense_len.append(dense_len[-1] + dense[-1].distance_to(pt))
			dense.append(pt)
	if is_rally_stage:
		var last_p: Vector3 = ctrl[n_ctrl - 1]
		dense_len.append(dense_len[-1] + dense[-1].distance_to(last_p))
		dense.append(last_p)
	var span_len: float = dense_len[-1] if is_rally_stage else (dense_len[-1] + dense[-1].distance_to(dense[0]))
	total_length = span_len

	points.clear()
	cum_len.clear()
	var dense_n: int = dense.size()
	var di := 0
	var denom: float = float(SAMPLE_COUNT - 1) if is_rally_stage else float(SAMPLE_COUNT)
	for i in range(SAMPLE_COUNT):
		var target: float = span_len * (float(i) / denom)
		cum_len.append(target)
		while di < dense_n - 1 and dense_len[di + 1] < target:
			di += 1
		var l0: float = dense_len[di]
		var l1: float = dense_len[di + 1] if di < dense_n - 1 else span_len
		var p0: Vector3 = dense[di]
		var p1: Vector3 = dense[mini(di + 1, dense_n - 1)] if is_rally_stage else dense[(di + 1) % dense_n]
		var u: float = (target - l0) / maxf(l1 - l0, 0.0001)
		points.append(p0.lerp(p1, clampf(u, 0.0, 1.0)))

	# Gentle Laplacian smoothing passes guarantee generous corner radius (> 14m)
	# so offset walls, curbs & earth bands NEVER fold or flicker inside tight hairpins!
	for _pass in range(4):
		var smoothed: Array[Vector3] = []
		smoothed.resize(SAMPLE_COUNT)
		for i in range(SAMPLE_COUNT):
			if is_rally_stage and (i == 0 or i == SAMPLE_COUNT - 1):
				smoothed[i] = points[i]
				continue
			var p_idx: int = maxi(i - 1, 0) if is_rally_stage else ((i - 1 + SAMPLE_COUNT) % SAMPLE_COUNT)
			var n_idx: int = mini(i + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((i + 1) % SAMPLE_COUNT)
			smoothed[i] = points[i] * 0.5 + (points[p_idx] + points[n_idx]) * 0.25
		points = smoothed

	tangents.clear()
	normals.clear()
	curvatures.clear()
	for i in range(SAMPLE_COUNT):
		var prev_idx: int = maxi(i - 1, 0) if is_rally_stage else ((i - 1 + SAMPLE_COUNT) % SAMPLE_COUNT)
		var next_idx: int = mini(i + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((i + 1) % SAMPLE_COUNT)
		var prev: Vector3 = points[prev_idx]
		var curr: Vector3 = points[i]
		var next: Vector3 = points[next_idx]
		var tang: Vector3 = (next - prev).normalized()
		tang.y = 0.0
		tang = tang.normalized()
		tangents.append(tang)
		normals.append(Vector3(-tang.z, 0.0, tang.x))
		var v1: Vector3 = (curr - prev)
		var v2: Vector3 = (next - curr)
		if v1.length_squared() < 0.0001 or v2.length_squared() < 0.0001:
			curvatures.append(0.0)
		else:
			v1 = v1.normalized()
			v2 = v2.normalized()
			var seg_l: float = maxf(prev.distance_to(next) * 0.5, 0.001)
			curvatures.append((v1.x * v2.z - v1.z * v2.x) / seg_l)

func sample_at_s(s: float) -> Dictionary:
	var sw: float = clampf(s, 0.0, total_length) if is_rally_stage else fposmod(s, total_length)
	var max_i: float = float(SAMPLE_COUNT - 1) if is_rally_stage else float(SAMPLE_COUNT)
	var fidx: float = (sw / total_length) * max_i
	var i0: int = clampi(int(floorf(fidx)), 0, SAMPLE_COUNT - 1) if is_rally_stage else (int(floorf(fidx)) % SAMPLE_COUNT)
	var i1: int = mini(i0 + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((i0 + 1) % SAMPLE_COUNT)
	var u: float = fidx - floorf(fidx)
	var p: Vector3 = points[i0].lerp(points[i1], u)
	var t: Vector3 = tangents[i0].lerp(tangents[i1], u).normalized()
	var n: Vector3 = Vector3(-t.z, 0.0, t.x)
	var c: float = lerpf(curvatures[i0], curvatures[i1], u)
	return { "pos": p, "tan": t, "normal": n, "curvature": c, "index": i0 }

func query_closest(world_pos: Vector3) -> Dictionary:
	var p := Vector3(world_pos.x, 0.0, world_pos.z)
	var best_i := 0
	var best_d2 := INF
	for i in range(SAMPLE_COUNT):
		var d2: float = p.distance_squared_to(points[i])
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
	var prev_i: int = maxi(best_i - 1, 0) if is_rally_stage else ((best_i - 1 + SAMPLE_COUNT) % SAMPLE_COUNT)
	var next_i: int = mini(best_i + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((best_i + 1) % SAMPLE_COUNT)
	var seg_a: Vector3 = points[best_i]
	var seg_b: Vector3 = points[next_i]
	var seg_v: Vector3 = seg_b - seg_a
	var t_next: float = clampf((p - seg_a).dot(seg_v) / maxf(seg_v.length_squared(), 0.001), 0.0, 1.0)
	var c_next: Vector3 = seg_a + seg_v * t_next
	var d_next: float = p.distance_squared_to(c_next)

	var seg_p: Vector3 = points[prev_i]
	var seg_pv: Vector3 = seg_a - seg_p
	var t_prev: float = clampf((p - seg_p).dot(seg_pv) / maxf(seg_pv.length_squared(), 0.001), 0.0, 1.0)
	var c_prev: Vector3 = seg_p + seg_pv * t_prev
	var d_prev: float = p.distance_squared_to(c_prev)

	var seg_len: float = total_length / (float(SAMPLE_COUNT - 1) if is_rally_stage else float(SAMPLE_COUNT))
	var s_val: float
	var c_pos: Vector3
	var tang: Vector3
	if d_prev < d_next and prev_i != best_i:
		s_val = (float(prev_i) + t_prev) * seg_len
		c_pos = c_prev
		tang = tangents[prev_i].lerp(tangents[best_i], t_prev).normalized()
	else:
		s_val = (float(best_i) + t_next) * seg_len
		c_pos = c_next
		tang = tangents[best_i].lerp(tangents[next_i], t_next).normalized()
	if not is_rally_stage:
		s_val = fposmod(s_val, total_length)
	else:
		s_val = clampf(s_val, 0.0, total_length)
	var n: Vector3 = Vector3(-tang.z, 0.0, tang.x)
	var signed_lat: float = (p - c_pos).dot(n)
	return {
		"s": s_val, "pos": c_pos, "tan": tang, "normal": n,
		"lateral": signed_lat, "dist": absf(signed_lat),
	}

## Returns road-surface type ID at world position:
## 0 = ASPHALT, 1 = KIES, 2 = SAND, 3 = ERDE, 4 = PFÜTZE (puddle), 5 = BACH (stream)
func query_surface_at(world_pos: Vector3, q: Dictionary) -> int:
	if is_rally_stage:
		# Streams take highest priority — bounded in BOTH length AND width so they never slice across distant bends!
		for st_d: Dictionary in streams:
			var sp: Vector3 = st_d["pos"]
			var st_tan: Vector3 = st_d["tan"]
			var st_nor: Vector3 = st_d["normal"]
			var rel := Vector3(world_pos.x - sp.x, 0.0, world_pos.z - sp.z)
			if absf(rel.dot(st_tan)) <= float(st_d["half_len"]) and absf(rel.dot(st_nor)) <= 12.5:
				return 5 # BACH
		# Rainwater puddles on the road
		for pd: Dictionary in puddles:
			var pp: Vector3 = pd["pos"]
			var dx: float = world_pos.x - pp.x
			var dz: float = world_pos.z - pp.z
			var r: float = float(pd["radius"])
			if dx * dx + dz * dz <= r * r:
				return 4 # PFÜTZE

	var lat: float = float(q["lateral"])
	var lat_dist: float = absf(lat)
	if lat_dist <= ROAD_HALF_WIDTH:
		if not is_rally_stage:
			return 0 # ASPHALT on GP circuit
		var frac: float = float(q["s"]) / maxf(total_length, 1.0)
		if frac < 0.16 or frac >= 0.87:
			return 0 # ASPHALT
		elif frac < 0.34 or (frac >= 0.74 and frac < 0.87):
			return 1 # KIES
		elif frac < 0.56:
			return 3 # ERDE
		else:
			return 2 # SAND
	# Asymmetrical organic shoulder zone matching the world-space shader identically!
	var wx: float = world_pos.x
	var wz: float = world_pos.z
	var zone_val: float = sin(wx * 0.048 + wz * 0.036) * 0.65 + cos(wx * 0.082 - wz * 0.071) * 0.45
	# Gentle push toward earth right near the retaining wall, while allowing full sand/gravel/earth sweeps!
	var bias: float = clampf((lat_dist - 6.6) / 4.2, 0.0, 1.0) * 0.35
	var v: float = zone_val + bias
	if v < -0.18:
		return 1 # KIES
	elif v < 0.42:
		return 2 # SAND
	return 3 # ERDE

func query_ramp_height(world_pos: Vector3) -> Dictionary:
	for ramp in ramps:
		var rpos: Vector3 = ramp["pos"]
		var rtan: Vector3 = ramp["tan"]
		var rnor: Vector3 = ramp["normal"]
		var half_l: float = float(ramp["length"]) * 0.5
		var half_w: float = float(ramp["width"]) * 0.5
		var rel := Vector3(world_pos.x - rpos.x, 0.0, world_pos.z - rpos.z)
		var along: float = rel.dot(rtan)
		var lat: float = rel.dot(rnor)
		if absf(along) <= half_l and absf(lat) <= half_w:
			var u: float = clampf((along + half_l) / float(ramp["length"]), 0.0, 1.0)
			return { "on_ramp": true, "height": float(ramp["height"]) * u * u, "u": u, "ramp": ramp }
	return { "on_ramp": false, "height": 0.0, "u": 0.0 }

func query_boost_pad(world_pos: Vector3) -> Dictionary:
	for pad in boost_pads:
		var ppos: Vector3 = pad["pos"]
		var ptan: Vector3 = pad["tan"]
		var pnor: Vector3 = pad["normal"]
		var rel := Vector3(world_pos.x - ppos.x, 0.0, world_pos.z - ppos.z)
		if absf(rel.dot(ptan)) <= 3.2 and absf(rel.dot(pnor)) <= 2.4:
			return { "hit": true, "dir": ptan, "pad": pad }
	return { "hit": false }

# Deterministic rolling Nordic hillside height function (0.0 around track!)
func _min_dist_to_track(x: float, z: float) -> float:
	var best_d2 := INF
	var p := Vector3(x, 0.0, z)
	for i in range(0, SAMPLE_COUNT, 2):
		var d2: float = p.distance_squared_to(points[i])
		if d2 < best_d2:
			best_d2 = d2
	return sqrt(best_d2)

func terrain_height(x: float, z: float) -> float:
	var d: float = _min_dist_to_track(x, z)
	if d <= 12.2:
		return 0.0
	var blend: float = smoothstep(12.2, 31.0, d)
	# Gentle harmonic rolling Scandinavian hills
	var n1: float = sin(x * 0.032 + 0.6) * cos(z * 0.038 - 0.3)
	var n2: float = sin((x * 0.055 - z * 0.042) + 1.4) * 0.52
	var n3: float = cos(x * 0.095 + z * 0.075) * 0.24
	var hills: float = (n1 + n2 + n3) * 5.6 + 2.6
	if is_rally_stage:
		# Scenic canyon valley walls flanking West & East + mountain backdrop past Finish B
		var valley_wall: float = smoothstep(52.0, 118.0, absf(x)) * (18.0 + 7.0 * sin(z * 0.035))
		var north_peak: float = (1.0 - smoothstep(-368.0, -304.0, z)) * (22.0 + 8.0 * cos(x * 0.045))
		return (maxf(hills, 0.0) + valley_wall + north_peak) * blend
	# Dramatic scenic alpine ridge rising behind the north side of the GP track
	var back_ridge: float = (1.0 - smoothstep(-108.0, -34.0, z)) * (16.5 + 7.5 * sin(x * 0.048 + 0.5))
	var side_ridge: float = smoothstep(64.0, 128.0, absf(x)) * (9.5 + 4.0 * cos(z * 0.055))
	var fg_clear: float = 1.0 - smoothstep(32.0, 74.0, z) * 0.92
	return (maxf(hills, 0.0) + back_ridge + side_ridge) * blend * fg_clear

func _build_rolling_terrain() -> void:
	var nx := 104 if is_rally_stage else 124
	var nz := 156 if is_rally_stage else 96
	var w := 260.0 if is_rally_stage else 360.0
	var d := 520.0 if is_rally_stage else 290.0
	var z_off := -115.0 if is_rally_stage else -12.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid_p: Array[Vector3] = []
	grid_p.resize((nx + 1) * (nz + 1))
	for j in range(nz + 1):
		var vz: float = (float(j) / float(nz) - 0.5) * d + z_off
		for i in range(nx + 1):
			var vx: float = (float(i) / float(nx) - 0.5) * w
			var vy: float = terrain_height(vx, vz)
			grid_p[j * (nx + 1) + i] = Vector3(vx, vy, vz)

	for j in range(nz):
		for i in range(nx):
			var idx00: int = j * (nx + 1) + i
			var idx10: int = idx00 + 1
			var idx01: int = (j + 1) * (nx + 1) + i
			var idx11: int = idx01 + 1
			var p00: Vector3 = grid_p[idx00]
			var p10: Vector3 = grid_p[idx10]
			var p01: Vector3 = grid_p[idx01]
			var p11: Vector3 = grid_p[idx11]
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
	st.generate_normals()

	# Stylized Art of Rally golden-hour Nordic meadow / ochre moss / slate cliff shader!
	var terrain_shader := Shader.new()
	terrain_shader.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 wpos;
varying vec3 wnor;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n_macro = vnoise(wpos.xz * 0.035);
	float n_med   = vnoise(wpos.xz * 0.14);
	float n_fine  = vnoise(wpos.xz * 0.55);

	vec3 meadow_olive = vec3(0.32, 0.40, 0.21);
	vec3 meadow_gold  = vec3(0.55, 0.47, 0.23);
	vec3 moss_deep    = vec3(0.20, 0.29, 0.17);
	vec3 ridge_rock   = vec3(0.42, 0.39, 0.34);

	vec3 col = mix(meadow_olive, meadow_gold, smoothstep(0.30, 0.72, n_macro));
	col = mix(col, moss_deep, smoothstep(0.58, 0.88, n_med) * 0.45);
	col *= 0.92 + n_fine * 0.16;

	// High sunlit golden grass tint on hilltops
	col = mix(col, meadow_gold * 1.08, smoothstep(4.0, 16.0, wpos.y) * 0.38);

	// Warm slate rock on steeper hillside faces
	float steep = 1.0 - clamp(wnor.y, 0.0, 1.0);
	col = mix(col, ridge_rock, smoothstep(0.14, 0.34, steep));

	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.08;
}
"""
	var tmat := ShaderMaterial.new()
	tmat.shader = terrain_shader
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = tmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

func _build_gravel_shoulder() -> void:
	# Airtight left & right shoulder ribbons (ZERO missing pie-slices / "Tortenstücke"!)
	# Uses world-space organic waves so LEFT can be Sand while RIGHT is Gravel or Earth!
	var outer_w: float = WALL_HALF_WIDTH + 0.18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_n: int = (SAMPLE_COUNT - 1) if is_rally_stage else SAMPLE_COUNT

	# Build each half independently so a tight inner pinch NEVER cuts away the outer side!
	for side: float in [-1.0, 1.0]:
		var last_out: Vector3 = points[0] + normals[0] * (side * outer_w) + Vector3(0, 0.032, 0)
		for i in range(seg_n):
			var j: int = mini(i + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((i + 1) % SAMPLE_COUNT)
			var c0: Vector3 = points[i] + Vector3(0, 0.032, 0)
			var c1: Vector3 = points[j] + Vector3(0, 0.032, 0)
			var raw_o0: Vector3 = points[i] + normals[i] * (side * outer_w) + Vector3(0, 0.032, 0)
			var raw_o1: Vector3 = points[j] + normals[j] * (side * outer_w) + Vector3(0, 0.032, 0)
			var o0: Vector3 = last_out if i > 0 else raw_o0
			var o1: Vector3 = raw_o1
			# On tight inner apexes, clamp forward motion cleanly instead of skipping a slice!
			if (o1 - o0).dot(tangents[i]) < 0.02:
				o1 = o0
			last_out = o1

			var v0: float = float(i) / float(SAMPLE_COUNT) * 36.0
			var v1: float = float(i + 1) / float(SAMPLE_COUNT) * 36.0
			var ux_c := 0.5
			var ux_o := 1.0 if side > 0.0 else 0.0
			# Order vertices with guaranteed CW upward winding!
			if side > 0.0:
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_c, v0)); st.add_vertex(c0)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_c, v1)); st.add_vertex(c1)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_o, v1)); st.add_vertex(o1)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_c, v0)); st.add_vertex(c0)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_o, v1)); st.add_vertex(o1)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_o, v0)); st.add_vertex(o0)
			else:
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_o, v0)); st.add_vertex(o0)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_o, v1)); st.add_vertex(o1)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_c, v1)); st.add_vertex(c1)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_o, v0)); st.add_vertex(o0)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_c, v1)); st.add_vertex(c1)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(ux_c, v0)); st.add_vertex(c0)

	var gsh := Shader.new()
	gsh.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dist_m = abs(UV.x - 0.5) * 2.0 * 10.98;
	vec2 wp = wpos.xz;
	float n_fine  = vnoise(wp * 1.45);
	float n_med   = vnoise(wp * 0.42);
	float n_clump = vnoise(wp * 0.16);
	float pebble  = step(0.66, vnoise(wp * 2.9));
	float ripple  = sin(wp.x * 2.4 + wp.y * 1.9 + n_clump * 5.0) * 0.5 + 0.5;

	// KIES: cool grey-beige crushed stone with bright pebble flecks
	vec3 gravel_lo = vec3(0.45, 0.43, 0.40);
	vec3 gravel_hi = vec3(0.66, 0.63, 0.58);
	vec3 gravel_col = mix(gravel_lo, gravel_hi, n_med * 0.6 + n_fine * 0.4);
	gravel_col = mix(gravel_col, vec3(0.78, 0.76, 0.71), pebble * 0.48);

	// SAND: warm golden-yellow sunlit sand with soft wind ripples
	vec3 sand_lo = vec3(0.76, 0.61, 0.33);
	vec3 sand_hi = vec3(0.94, 0.81, 0.49);
	vec3 sand_col = mix(sand_lo, sand_hi, ripple * 0.45 + n_fine * 0.55);

	// ERDE: rich dark brown forest soil/loam with organic clumps
	vec3 earth_lo = vec3(0.20, 0.12, 0.068);
	vec3 earth_hi = vec3(0.39, 0.24, 0.135);
	vec3 earth_col = mix(earth_lo, earth_hi, n_clump * 0.62 + n_fine * 0.38);

	// World-space asymmetrical flow EXACTLY matching query_surface_at()!
	float zone_val = sin(wp.x * 0.048 + wp.y * 0.036) * 0.65 + cos(wp.x * 0.082 - wp.y * 0.071) * 0.45;
	float bias = clamp((dist_m - 6.6) / 4.2, 0.0, 1.0) * 0.35;
	float v = zone_val + bias + (n_clump - 0.5) * 0.22;

	float to_sand  = smoothstep(-0.28, -0.06, v);
	float to_earth = smoothstep( 0.28,  0.54, v);

	vec3 c = mix(gravel_col, sand_col, to_sand);
	c = mix(c, earth_col, to_earth);

	// Gentle shadow directly along the base of the retaining wall
	c *= mix(1.0, 0.78, smoothstep(10.1, 10.95, dist_m));

	ALBEDO = c;
	ROUGHNESS = mix(0.90, 0.98, to_earth);
	SPECULAR = 0.06;
}
"""
	var gmat := ShaderMaterial.new()
	gmat.shader = gsh
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = gmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_road_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_n: int = (SAMPLE_COUNT - 1) if is_rally_stage else SAMPLE_COUNT
	for i in range(seg_n):
		var j: int = mini(i + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((i + 1) % SAMPLE_COUNT)
		var p0: Vector3 = points[i]
		var p1: Vector3 = points[j]
		var n0: Vector3 = normals[i]
		var n1: Vector3 = normals[j]
		var v0: float = float(i) / float(SAMPLE_COUNT)
		var v1: float = float(i + 1) / float(SAMPLE_COUNT)

		var l0: Vector3 = p0 - n0 * ROAD_HALF_WIDTH + Vector3(0, ROAD_Y + 0.02, 0)
		var r0: Vector3 = p0 + n0 * ROAD_HALF_WIDTH + Vector3(0, ROAD_Y + 0.02, 0)
		var l1: Vector3 = p1 - n1 * ROAD_HALF_WIDTH + Vector3(0, ROAD_Y + 0.02, 0)
		var r1: Vector3 = p1 + n1 * ROAD_HALF_WIDTH + Vector3(0, ROAD_Y + 0.02, 0)

		# CW front-face winding visible from +Y: (l0, l1, r1) and (l0, r1, r0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0)); st.add_vertex(l0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v1)); st.add_vertex(l1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1)); st.add_vertex(r1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0)); st.add_vertex(l0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1)); st.add_vertex(r1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v0)); st.add_vertex(r0)

	# Procedural high-contrast tarmac shader (AND multi-surface Rallye transitions along UV.y!)
	var rsh := Shader.new()
	rsh.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float is_rally = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float edge = abs(uv.x - 0.5) * 2.0; // 0 center -> 1 outer edge
	float grain = vnoise(vec2(uv.x * 38.0, uv.y * 420.0));
	float patch_n = vnoise(vec2(uv.x * 7.0, uv.y * 85.0));
	float clump_n = vnoise(vec2(uv.x * 14.0, uv.y * 120.0));
	float pebble = step(0.68, vnoise(vec2(uv.x * 64.0, uv.y * 360.0)));
	float ripple = sin(uv.y * 900.0 + clump_n * 4.0) * 0.5 + 0.5;

	// ASPHALT
	vec3 tarmac_base = vec3(0.115, 0.125, 0.145);
	vec3 tarmac_worn = vec3(0.082, 0.088, 0.104);
	vec3 dust_col    = vec3(0.62, 0.52, 0.36);
	vec3 paint_cream = vec3(0.96, 0.94, 0.88);

	vec3 tarmac = mix(tarmac_base, tarmac_worn, patch_n * 0.42);
	tarmac *= 0.90 + grain * 0.20;
	float groove = exp(-pow((uv.x - 0.34) * 9.5, 2.0)) + exp(-pow((uv.x - 0.66) * 9.5, 2.0));
	tarmac = mix(tarmac, tarmac_worn * 0.82, groove * 0.46);
	float dust_mask = smoothstep(0.89, 1.0, edge + (patch_n - 0.5) * 0.08);
	tarmac = mix(tarmac, dust_col, dust_mask * 0.26);
	float edge_line = smoothstep(0.845, 0.858, edge) * (1.0 - smoothstep(0.905, 0.918, edge));
	tarmac = mix(tarmac, paint_cream, edge_line * 0.98);
	float dash_v = step(0.42, fract(uv.y * 44.0));
	float center_line = (1.0 - smoothstep(0.015, 0.026, abs(uv.x - 0.5))) * dash_v;
	tarmac = mix(tarmac, paint_cream, center_line * 0.88);

	vec3 col = tarmac;
	float rough = mix(0.76, 0.62, groove * 0.4) + dust_mask * 0.16;

	if (is_rally > 0.5) {
		float f = uv.y + (patch_n - 0.5) * 0.018;
		// Distinct KIES / ERDE / SAND surface colors
		vec3 kies = mix(vec3(0.46, 0.44, 0.41), vec3(0.66, 0.63, 0.58), clump_n * 0.6 + grain * 0.4);
		kies = mix(kies, vec3(0.78, 0.76, 0.71), pebble * 0.45);
		kies = mix(kies, kies * 0.84, groove * 0.35);

		vec3 erde = mix(vec3(0.20, 0.12, 0.07), vec3(0.36, 0.22, 0.13), clump_n * 0.65 + grain * 0.35);
		erde = mix(erde, vec3(0.14, 0.08, 0.045), groove * 0.45); // dark wet mud tracks!

		vec3 sand = mix(vec3(0.78, 0.63, 0.34), vec3(0.94, 0.82, 0.50), ripple * 0.5 + grain * 0.5);
		sand = mix(sand, sand * 0.86, groove * 0.35);

		// 0.00..0.16 ASPHALT | 0.16..0.34 KIES | 0.34..0.56 ERDE | 0.56..0.74 SAND | 0.74..0.87 KIES | 0.87..1.00 ASPHALT
		float m_kies1 = smoothstep(0.14, 0.18, f) * (1.0 - smoothstep(0.32, 0.36, f));
		float m_erde  = smoothstep(0.32, 0.36, f) * (1.0 - smoothstep(0.54, 0.58, f));
		float m_sand  = smoothstep(0.54, 0.58, f) * (1.0 - smoothstep(0.72, 0.76, f));
		float m_kies2 = smoothstep(0.72, 0.76, f) * (1.0 - smoothstep(0.85, 0.89, f));

		col = mix(col, kies, max(m_kies1, m_kies2));
		col = mix(col, erde, m_erde);
		col = mix(col, sand, m_sand);
		// Slight wet gloss on forest mud/earth near puddles & streams
		rough = mix(rough, 0.48, m_erde * 0.45);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.22;
}
"""
	var rmat := ShaderMaterial.new()
	rmat.shader = rsh
	rmat.set_shader_parameter("is_rally", 1.0 if is_rally_stage else 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = rmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_smooth_curbs() -> void:
	# Smooth continuous extruded corner rumble strips (ZERO boxy stair-stepping!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_n: int = (SAMPLE_COUNT - 1) if is_rally_stage else SAMPLE_COUNT
	for side: float in [-1.0, 1.0]:
		var inner_off: float = side * (ROAD_HALF_WIDTH - 0.08)
		var outer_off: float = side * (ROAD_HALF_WIDTH + CURB_WIDTH)
		for i in range(seg_n):
			var j: int = mini(i + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((i + 1) % SAMPLE_COUNT)
			var c_val: float = maxf(absf(curvatures[i]), absf(curvatures[j]))
			if c_val < 0.014:
				continue
			var p0: Vector3 = points[i]
			var p1: Vector3 = points[j]
			var n0: Vector3 = normals[i]
			var n1: Vector3 = normals[j]
			var stripe_col: Color = Color("#D93D26") if (i % 2 == 0) else Color("#F5EFE0")

			var a: Vector3 = p0 + n0 * inner_off + Vector3(0, ROAD_Y + 0.025, 0)
			var b: Vector3 = p0 + n0 * outer_off + Vector3(0, ROAD_Y + 0.16, 0)
			var c: Vector3 = p1 + n1 * outer_off + Vector3(0, ROAD_Y + 0.16, 0)
			var d: Vector3 = p1 + n1 * inner_off + Vector3(0, ROAD_Y + 0.025, 0)
			# Skip cramped folded inner-apex curb segments
			if (d - a).dot(tangents[i]) <= 0.08 or (c - b).dot(tangents[i]) <= 0.08:
				continue
			st.set_color(stripe_col)
			_add_quad_up(st, a, b, c, d)

	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.roughness = 0.72
	st.set_material(cmat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

func _add_quad_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# Godot 4 uses CW front faces: normal points UP (+Y) when (c - a).cross(b - a).y > 0
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.y < 0.0:
		var tmp := b
		b = d
		d = tmp
	st.set_normal(Vector3.UP); st.add_vertex(a)
	st.set_normal(Vector3.UP); st.add_vertex(b)
	st.set_normal(Vector3.UP); st.add_vertex(c)
	st.set_normal(Vector3.UP); st.add_vertex(a)
	st.set_normal(Vector3.UP); st.add_vertex(c)
	st.set_normal(Vector3.UP); st.add_vertex(d)

func _build_rally_guardrails() -> void:
	# Continuous solid Alpine concrete/stone retaining walls matching WALL_HALF_WIDTH exactly!
	# Zero invisible boundaries: the visible wall IS the physical barrier.
	var wall_thick := 0.65
	var wall_h := 1.05
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var seg_n: int = (SAMPLE_COUNT - 1) if is_rally_stage else SAMPLE_COUNT
	for side: float in [-1.0, 1.0]:
		var inner_off: float = side * WALL_HALF_WIDTH
		var outer_off: float = side * (WALL_HALF_WIDTH + wall_thick)
		var last_i_b: Vector3 = points[0] + normals[0] * inner_off + Vector3(0, -0.05, 0)
		var last_o_b: Vector3 = points[0] + normals[0] * outer_off + Vector3(0, -0.05, 0)
		for i in range(seg_n):
			var j: int = mini(i + 1, SAMPLE_COUNT - 1) if is_rally_stage else ((i + 1) % SAMPLE_COUNT)
			var p0: Vector3 = points[i]
			var p1: Vector3 = points[j]
			var n0: Vector3 = normals[i]
			var n1: Vector3 = normals[j]

			var sharp: bool = maxf(absf(curvatures[i]), absf(curvatures[j])) > 0.028
			var wall_col: Color
			if sharp:
				wall_col = BauhausPalette.RED if (i % 2 == 0) else BauhausPalette.CREAM
			else:
				wall_col = Color("#C9C0B0") if (i % 4 < 2) else Color("#B3AA9B")

			var i0_b: Vector3 = last_i_b if i > 0 else (p0 + n0 * inner_off + Vector3(0, -0.05, 0))
			var o0_b: Vector3 = last_o_b if i > 0 else (p0 + n0 * outer_off + Vector3(0, -0.05, 0))
			var i1_b: Vector3 = p1 + n1 * inner_off + Vector3(0, -0.05, 0)
			var o1_b: Vector3 = p1 + n1 * outer_off + Vector3(0, -0.05, 0)

			# Seamlessly chain vertices on tight inner bends (NO gaps, NO folded bow-tie Z-fighting!)
			if (i1_b - i0_b).dot(tangents[i]) < 0.04:
				i1_b = i0_b
			if (o1_b - o0_b).dot(tangents[i]) < 0.04:
				o1_b = o0_b
			last_i_b = i1_b
			last_o_b = o1_b

			var i0_t: Vector3 = Vector3(i0_b.x, wall_h, i0_b.z)
			var i1_t: Vector3 = Vector3(i1_b.x, wall_h, i1_b.z)
			var o0_t: Vector3 = Vector3(o0_b.x, wall_h, o0_b.z)
			var o1_t: Vector3 = Vector3(o1_b.x, wall_h, o1_b.z)

			# Top cap (slightly brighter sunlit concrete)
			st.set_color(wall_col.lightened(0.08))
			_add_quad_up(st, i0_t, o0_t, o1_t, i1_t)

			# Track-facing inner face
			st.set_color(wall_col)
			_add_quad_oriented(st, i0_b, i1_b, i1_t, i0_t, -(n0 + n1) * 0.5 * side)

			# Outer face
			st.set_color(wall_col.darkened(0.14))
			_add_quad_oriented(st, o0_b, o1_b, o1_t, o0_t, (n0 + n1) * 0.5 * side)

	var wmat := StandardMaterial3D.new()
	wmat.vertex_color_use_as_albedo = true
	wmat.roughness = 0.80
	wmat.metallic = 0.04
	st.set_material(wmat)
	var wmi := MeshInstance3D.new()
	wmi.mesh = st.commit()
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(wmi)

	# Darker concrete capstone / rail posts spaced cleanly along the wall for extra rhythm & depth!
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.86, 1.32, 0.36)
	post_mesh.material = BauhausPalette.make_matte(Color("#54524C"), 0.84, 0.05)

	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(0.18, 0.92, 2.25)
	var board_mat := StandardMaterial3D.new()
	board_mat.vertex_color_use_as_albedo = true
	board_mat.roughness = 0.62
	board_mesh.material = board_mat

	var posts: Array[Transform3D] = []
	var boards: Array[Transform3D] = []
	var bcols: Array[Color] = []

	for i in range(0, SAMPLE_COUNT, 5):
		var yaw: float = atan2(tangents[i].x, tangents[i].z)
		var c: float = curvatures[i]
		for side: float in [-1.0, 1.0]:
			# Skip cramped inner apex posts so they never overlap & flicker
			if side * c > 0.032:
				continue
			var p_pos: Vector3 = points[i] + normals[i] * (side * (WALL_HALF_WIDTH + wall_thick * 0.5))
			posts.append(Transform3D(Basis(Vector3.UP, yaw), p_pos + Vector3(0, 0.66, 0)))
		if absf(c) > 0.028:
			var outer_side: float = -1.0 if c > 0.0 else 1.0
			var b_pos: Vector3 = points[i] + normals[i] * (outer_side * (WALL_HALF_WIDTH + wall_thick + 0.35))
			boards.append(Transform3D(Basis(Vector3.UP, yaw), b_pos + Vector3(0, 1.48, 0)))
			bcols.append(BauhausPalette.YELLOW if (i % 10 == 0) else BauhausPalette.INK)

	if not posts.is_empty():
		var pmm := MultiMesh.new()
		pmm.transform_format = MultiMesh.TRANSFORM_3D
		pmm.instance_count = posts.size()
		pmm.mesh = post_mesh
		for k in range(posts.size()):
			pmm.set_instance_transform(k, posts[k])
		var pmi := MultiMeshInstance3D.new()
		pmi.multimesh = pmm
		add_child(pmi)

	if not boards.is_empty():
		var bmm := MultiMesh.new()
		bmm.transform_format = MultiMesh.TRANSFORM_3D
		bmm.use_colors = true
		bmm.instance_count = boards.size()
		bmm.mesh = board_mesh
		for k in range(boards.size()):
			bmm.set_instance_transform(k, boards[k])
			bmm.set_instance_color(k, bcols[k])
		var bmi := MultiMeshInstance3D.new()
		bmi.multimesh = bmm
		add_child(bmi)

func _add_quad_oriented(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, desired_n: Vector3) -> void:
	# Godot 4 CW front faces: outward normal is (c - a).cross(b - a)
	var n: Vector3 = (c - a).cross(b - a).normalized()
	var dn: Vector3 = desired_n.normalized()
	if n.dot(dn) < 0.0:
		var tmp := b
		b = d
		d = tmp
	st.set_normal(dn); st.add_vertex(a)
	st.set_normal(dn); st.add_vertex(b)
	st.set_normal(dn); st.add_vertex(c)
	st.set_normal(dn); st.add_vertex(a)
	st.set_normal(dn); st.add_vertex(c)
	st.set_normal(dn); st.add_vertex(d)

func _add_flat_shape(mesh: Mesh, mat: Material, pos: Vector3, rot_y: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_start_finish_graphics() -> void:
	var sf := sample_at_s(0.0)
	var p: Vector3 = sf["pos"]
	var t: Vector3 = sf["tan"]
	var n: Vector3 = sf["normal"]
	var yaw: float = atan2(t.x, t.z)

	var mat_w := BauhausPalette.make_matte(BauhausPalette.CREAM, 0.78, 0.0)
	var mat_b := BauhausPalette.make_matte(BauhausPalette.INK, 0.78, 0.0)
	var tile_sz := 1.06
	for c in range(2):
		for r in range(12):
			var tm := BoxMesh.new()
			tm.size = Vector3(tile_sz, 0.025, tile_sz)
			var along: float = (float(c) - 0.5) * tile_sz
			var lat: float = (float(r) - 5.5) * tile_sz
			var wp: Vector3 = p + t * along + n * lat + Vector3(0, ROAD_Y + 0.035, 0)
			_add_flat_shape(tm, mat_w if (c + r) % 2 == 0 else mat_b, wp, yaw)

	if not is_rally_stage:
		for g in range(4):
			var slot := get_grid_transform(g)
			var gpos: Vector3 = slot["pos"]
			var gtan: Vector3 = slot["tan"]
			var gnor: Vector3 = slot["normal"]
			var gyaw: float = atan2(gtan.x, gtan.z)
			var col: Color = BauhausPalette.RACER_CONFIGS[g]["body"] as Color
			var bar_front := BoxMesh.new()
			bar_front.size = Vector3(2.4, 0.02, 0.24)
			_add_flat_shape(bar_front, BauhausPalette.make_matte(col, 0.6, 0.0), gpos + gtan * 2.1 + Vector3(0, ROAD_Y + 0.038, 0), gyaw)
			for side: float in [-1.0, 1.0]:
				var bar_side := BoxMesh.new()
				bar_side.size = Vector3(0.20, 0.02, 1.75)
				_add_flat_shape(bar_side, mat_w, gpos + gtan * 1.2 + gnor * (side * 1.15) + Vector3(0, ROAD_Y + 0.038, 0), gyaw)

	if _arch_scene:
		var arch := _arch_scene.instantiate() as Node3D
		arch.position = p
		arch.rotation.y = yaw
		arch.scale = Vector3(1.38, 1.10, 1.05) # pillars meet the solid retaining wall seamlessly!
		add_child(arch)

	# In Rallye mode, place a second dramatic Finish Gantry & checkered line at Point B!
	if is_rally_stage:
		var fin := sample_at_s(total_length)
		var fp: Vector3 = fin["pos"]
		var ft: Vector3 = fin["tan"]
		var fn: Vector3 = fin["normal"]
		var fyaw: float = atan2(ft.x, ft.z)
		for c in range(2):
			for r in range(12):
				var tm := BoxMesh.new()
				tm.size = Vector3(tile_sz, 0.025, tile_sz)
				var along: float = (float(c) - 0.5) * tile_sz
				var lat: float = (float(r) - 5.5) * tile_sz
				_add_flat_shape(tm, mat_w if (c + r) % 2 == 0 else mat_b, fp + ft * along + fn * lat + Vector3(0, ROAD_Y + 0.035, 0), fyaw)
		if _arch_scene:
			var f_arch := _arch_scene.instantiate() as Node3D
			f_arch.position = fp
			f_arch.rotation.y = fyaw
			f_arch.scale = Vector3(1.38, 1.10, 1.05)
			add_child(f_arch)

func get_grid_transform(slot_index: int) -> Dictionary:
	if is_rally_stage:
		var sp_r := sample_at_s(5.5)
		var r_tan: Vector3 = sp_r["tan"]
		return {
			"pos": sp_r["pos"] as Vector3,
			"tan": r_tan,
			"normal": sp_r["normal"],
			"yaw": atan2(-r_tan.x, -r_tan.z),
			"s": 5.5,
		}
	var row: int = slot_index >> 1
	var col: int = slot_index % 2
	var s: float = total_length - (6.0 + float(row) * 7.2 + float(col) * 2.6)
	var lat: float = (-2.85 if col == 0 else 2.85)
	var sp := sample_at_s(s)
	var sp_tan: Vector3 = sp["tan"]
	return {
		"pos": (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * lat,
		"tan": sp_tan,
		"normal": sp["normal"],
		"yaw": atan2(-sp_tan.x, -sp_tan.z),
		"s": s,
	}

func _create_water_shader() -> void:
	_water_shader = Shader.new()
	_water_shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform float is_stream = 0.0;
uniform vec3 deep_col    : source_color = vec3(0.055, 0.255, 0.345);
uniform vec3 shallow_col : source_color = vec3(0.20, 0.56, 0.62);
uniform vec3 sky_refl    : source_color = vec3(0.84, 0.78, 0.68);
uniform vec3 bed_stone   : source_color = vec3(0.32, 0.29, 0.25);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float water_h(vec2 p, float t) {
	float h = vnoise(p * 1.8 + vec2(0.0, -t * 1.35)) * 0.55;
	h += vnoise(p * 3.7 + vec2(t * 0.45, -t * 2.15)) * 0.30;
	h += sin(p.x * 5.2 + p.y * 2.4 - t * 3.6) * 0.15;
	return h;
}

void fragment() {
	vec2 uv = UV;
	if (is_stream > 0.5) {
		float bank = abs(uv.x - 0.5) * 2.0; // 0 center -> 1 outer bank
		vec2 p = vec2(uv.x * 6.0, uv.y * 32.0);
		float t = TIME;

		// Perturbed wave normal for dazzling golden-hour sun sparkle!
		float e = 0.08;
		float hc = water_h(p, t);
		float hx = water_h(p + vec2(e, 0.0), t);
		float hy = water_h(p + vec2(0.0, e), t);
		vec3 n_pert = normalize(vec3((hc - hx) * 2.4, 1.0, (hc - hy) * 2.4));
		NORMAL = normalize((VIEW_MATRIX * vec4(n_pert, 0.0)).xyz);

		// Visible submerged river pebbles near the shallow banks
		float peb = vnoise(vec2(uv.x * 26.0, uv.y * 120.0));
		float shallow_mask = smoothstep(0.32, 0.88, bank);
		vec3 water_tint = mix(deep_col, shallow_col, shallow_mask * 0.78 + hc * 0.25);
		vec3 base = mix(water_tint, bed_stone * (0.78 + peb * 0.42), shallow_mask * 0.45);

		// Sky Fresnel reflection + golden sun glint on wave crests (WebGL2 pow NaN-safe!)
		float fres = pow(max(1.0 - max(dot(NORMAL, VIEW), 0.0), 0.001), 3.0);
		base = mix(base, sky_refl, fres * 0.58 + smoothstep(0.66, 0.94, hc) * 0.24);

		// Frothy white current streaks & foaming bank edges
		float streak = vnoise(vec2(uv.x * 11.0, uv.y * 22.0 - t * 2.6));
		float foam = smoothstep(0.76, 0.93, hc * 0.55 + streak * 0.55) * 0.65;
		foam += smoothstep(0.74, 0.93, bank + (streak - 0.5) * 0.14) * 0.72;
		base = mix(base, vec3(0.95, 0.98, 0.99), clamp(foam, 0.0, 0.88));

		float alpha = (1.0 - smoothstep(0.84, 1.0, bank + (streak - 0.5) * 0.08)) * 0.90;
		ALBEDO = base;
		ALPHA = alpha;
		ROUGHNESS = mix(0.06, 0.28, clamp(foam, 0.0, 1.0));
		SPECULAR = 0.95;
		METALLIC = 0.08;
	} else {
		// Next-gen rainwater puddle: dark wet soaking rim + mirror-smooth sky reflection + concentric wind ripples!
		vec2 d = (uv - vec2(0.5)) * 2.0;
		float n = vnoise(uv * 6.5);
		float r = length(d) + (n - 0.5) * 0.26;
		float e = 0.03;
		float rip = sin(r * 22.0 - TIME * 2.8 + n * 3.0) * 0.5 + 0.5;
		float rip2 = vnoise(uv * 18.0 + vec2(TIME * 0.22, -TIME * 0.18));
		vec3 n_pert = normalize(vec3((rip2 - 0.5) * 0.35, 1.0, (rip - 0.5) * 0.28));
		NORMAL = normalize((VIEW_MATRIX * vec4(n_pert, 0.0)).xyz);

		// Wet dark damp soil/asphalt halo outside puddle water edge
		float damp_halo = smoothstep(0.98, 0.76, r);
		float water_mask = smoothstep(0.78, 0.58, r);
		float fres = pow(max(1.0 - max(dot(NORMAL, VIEW), 0.0), 0.001), 2.6);

		vec3 damp_col = vec3(0.07, 0.06, 0.055);
		vec3 puddle_body = mix(vec3(0.11, 0.28, 0.36), sky_refl, 0.38 + fres * 0.52 + rip * 0.12);
		vec3 col = mix(damp_col, puddle_body, water_mask);

		ALBEDO = col;
		ALPHA = max(damp_halo * 0.52, water_mask * 0.88);
		ROUGHNESS = mix(0.28, 0.035, water_mask);
		SPECULAR = mix(0.45, 1.0, water_mask);
		METALLIC = 0.14 * water_mask;
	}
}
"""

func _build_rally_checkpoints() -> void:
	checkpoints.clear()
	var cp_fracs: Array[float] = [0.16, 0.32, 0.48, 0.64, 0.78, 0.90]
	var pillar_off: float = WALL_HALF_WIDTH - 0.55 # flush with outer retaining wall, inner face at 9.70m
	var pillar_w := 1.10
	var pillar_h := 5.20
	var pillar_d := 1.10
	var mat_pillar := BauhausPalette.make_matte(BauhausPalette.CREAM, 0.5, 0.1)
	var mat_plinth := BauhausPalette.make_matte(Color("#3D3B37"), 0.78, 0.12)

	for idx in range(cp_fracs.size()):
		var s: float = cp_fracs[idx] * total_length
		var sp := sample_at_s(s)
		var pos: Vector3 = sp["pos"]
		var tang: Vector3 = sp["tan"]
		var nor: Vector3 = sp["normal"]
		var yaw: float = atan2(tang.x, tang.z)
		var curv_here: float = absf(float(sp["curvature"]))
		var has_curb: bool = curv_here >= 0.014

		var gate := Node3D.new()
		gate.position = pos
		gate.rotation.y = yaw
		add_child(gate)

		# Heavy wall-anchored checkpoint pillars (full collision!) + glowing overhead beam across ENTIRE corridor
		var mat_bar := BauhausPalette.make_emissive(BauhausPalette.YELLOW, 1.8, 0.25)
		var pillar_m := BoxMesh.new()
		pillar_m.size = Vector3(pillar_w, pillar_h, pillar_d)
		var plinth_m := BoxMesh.new()
		plinth_m.size = Vector3(pillar_w + 0.18, 1.25, pillar_d + 0.18)

		for side: float in [-1.0, 1.0]:
			var pm := MeshInstance3D.new()
			pm.mesh = pillar_m
			pm.position = Vector3(side * pillar_off, pillar_h * 0.5, 0.0)
			pm.material_override = mat_pillar
			gate.add_child(pm)

			var pl := MeshInstance3D.new()
			pl.mesh = plinth_m
			pl.position = Vector3(side * pillar_off, 0.625, 0.0)
			pl.material_override = mat_plinth
			gate.add_child(pl)

			# Physics collider (Layer 1) for completeness + Jolt ray/shape queries
			var sb := StaticBody3D.new()
			sb.position = Vector3(side * pillar_off, pillar_h * 0.5, 0.0)
			sb.collision_layer = 1
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = Vector3(pillar_w + 0.12, pillar_h, pillar_d + 0.12)
			cs.shape = bshape
			sb.add_child(cs)
			gate.add_child(sb)

			# Exact world-space collision post for CarController (rotation.y=yaw maps local +X to -nor!)
			var p_world: Vector3 = pos + nor * (-side * pillar_off)
			collision_posts.append({
				"pos": p_world,
				"radius": 0.62,
				"height": pillar_h,
			})

		var beam_m := BoxMesh.new()
		beam_m.size = Vector3(WALL_HALF_WIDTH * 2.0 + 0.5, 0.68, 0.52)
		var bm := MeshInstance3D.new()
		bm.mesh = beam_m
		bm.position = Vector3(0.0, pillar_h - 0.18, 0.0)
		bm.material_override = mat_bar
		gate.add_child(bm)

		# Full wall-to-wall glowing ground strip spanning asphalt, curbs AND sand/gravel/earth shoulders!
		var strip_st := SurfaceTool.new()
		strip_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var curb_out_x: float = ROAD_HALF_WIDTH + CURB_WIDTH
		var curb_in_x: float = ROAD_HALF_WIDTH - 0.08
		var curb_y: float = ROAD_Y + 0.18 if has_curb else ROAD_Y + 0.052
		var flat_y: float = ROAD_Y + 0.052
		var xs: Array[float] = [-WALL_HALF_WIDTH, -curb_out_x, -curb_in_x, curb_in_x, curb_out_x, WALL_HALF_WIDTH]
		var ys: Array[float] = [flat_y, curb_y, flat_y, flat_y, curb_y, flat_y]
		var hd := 0.62
		for bi in range(xs.size() - 1):
			var xa: float = xs[bi]
			var xb: float = xs[bi + 1]
			var ya: float = ys[bi]
			var yb: float = ys[bi + 1]
			_add_quad_up(
				strip_st,
				Vector3(xa, ya, -hd),
				Vector3(xa, ya,  hd),
				Vector3(xb, yb,  hd),
				Vector3(xb, yb, -hd)
			)
		strip_st.set_material(mat_bar)
		var sm := MeshInstance3D.new()
		sm.mesh = strip_st.commit()
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(sm)

		checkpoints.append({
			"index": idx, "s": s, "pos": pos, "tan": tang, "normal": nor,
			"passed": false, "mat": mat_bar, "beam": bm, "strip": sm,
		})
	update_checkpoint_visuals(0)

func update_checkpoint_visuals(next_cp: int) -> void:
	for i in range(checkpoints.size()):
		var cp: Dictionary = checkpoints[i]
		var mat := cp["mat"] as StandardMaterial3D
		if i < next_cp:
			# Passed: calm sage green
			mat.albedo_color = Color("#3D9B70")
			mat.emission = Color("#2C8058")
			mat.emission_energy_multiplier = 0.8
		elif i == next_cp:
			# Active next target: warm crisp golden beacon (never overexposed white!)
			mat.albedo_color = Color("#E8AE20")
			mat.emission = Color("#D99614")
			mat.emission_energy_multiplier = 1.25
		else:
			# Upcoming: muted warm slate blue
			mat.albedo_color = Color("#467BA8")
			mat.emission = Color("#2A5988")
			mat.emission_energy_multiplier = 0.9

func _build_rally_water_features() -> void:
	streams.clear()
	puddles.clear()

	# 2 scenic small flowing streams cutting perpendicular across the rally road & valley!
	var stream_fracs: Array[float] = [0.47, 0.74]
	var stream_mat := ShaderMaterial.new()
	stream_mat.shader = _water_shader
	stream_mat.set_shader_parameter("is_stream", 1.0)

	var post_mat := BauhausPalette.make_matte(Color("#5C4128"), 0.88, 0.0)
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.14
	post_m.bottom_radius = 0.18
	post_m.height = 1.65

	for f: float in stream_fracs:
		var s: float = f * total_length
		var sp := sample_at_s(s)
		var pos: Vector3 = sp["pos"]
		var tang: Vector3 = sp["tan"]
		var nor: Vector3 = sp["normal"]
		var yaw: float = atan2(nor.x, nor.z)

		var st_mesh := PlaneMesh.new()
		st_mesh.size = Vector2(9.2, 86.0) # spans generously across road & into flanking hills!
		var smi := MeshInstance3D.new()
		smi.mesh = st_mesh
		smi.material_override = stream_mat
		smi.position = pos + Vector3(0, ROAD_Y + 0.048, 0)
		smi.rotation.y = yaw
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smi)

		# Scenic wooden ford depth marker posts & river bank stones
		for side: float in [-1.0, 1.0]:
			for bank_s: float in [-4.5, 4.5]:
				var pm := MeshInstance3D.new()
				pm.mesh = post_m
				pm.material_override = post_mat
				pm.position = pos + tang * bank_s + nor * (side * (ROAD_HALF_WIDTH + 1.2)) + Vector3(0, 0.82, 0)
				add_child(pm)
			if _rock_scene:
				for rk_off: float in [14.0, 21.0, 29.0]:
					var rkp: Vector3 = pos + nor * (side * rk_off) + tang * randf_range(-4.0, 4.0)
					var rk := _rock_scene.instantiate() as Node3D
					rk.position = Vector3(rkp.x, terrain_height(rkp.x, rkp.z) - 0.35, rkp.z)
					rk.rotation.y = randf() * TAU
					var sc: float = randf_range(0.95, 1.85)
					rk.scale = Vector3(sc, sc * 0.72, sc)
					add_child(rk)

		streams.append({ "pos": pos, "tan": tang, "normal": nor, "half_len": 3.55, "s": s })

	# 7 shimmering rainwater puddles scattered across the longer special stage!
	var puddle_specs := [
		{ "f": 0.22, "lat":  1.8, "r": 3.0 },
		{ "f": 0.35, "lat": -1.5, "r": 3.6 },
		{ "f": 0.41, "lat":  2.0, "r": 3.3 },
		{ "f": 0.54, "lat": -1.2, "r": 3.2 },
		{ "f": 0.63, "lat": -2.0, "r": 3.1 },
		{ "f": 0.81, "lat":  1.4, "r": 3.0 },
		{ "f": 0.89, "lat": -1.6, "r": 2.8 },
	]
	var puddle_mat := ShaderMaterial.new()
	puddle_mat.shader = _water_shader
	puddle_mat.set_shader_parameter("is_stream", 0.0)

	for ps: Dictionary in puddle_specs:
		var sp := sample_at_s(float(ps["f"]) * total_length)
		var ppos: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * float(ps["lat"])
		var rad: float = float(ps["r"])
		var pm := PlaneMesh.new()
		pm.size = Vector2(rad * 2.5, rad * 2.5)
		var pmi := MeshInstance3D.new()
		pmi.mesh = pm
		pmi.material_override = puddle_mat
		pmi.position = ppos + Vector3(0, ROAD_Y + 0.044, 0)
		pmi.rotation.y = randf() * TAU
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pmi)
		# Trigger strictly inside visible puddle water area (not damp rim!)
		puddles.append({ "pos": ppos, "radius": rad * 0.76 })

## Authentic WRC / Art of Rally co-driver pace-note lookup for upcoming corner, water, or jump!
func query_upcoming_pacenote(s: float, speed: float) -> Dictionary:
	if not is_rally_stage:
		return { "active": false }
	var look_max: float = clampf(56.0 + speed * 2.1, 56.0, 125.0)
	var look_min: float = 8.0

	# Priority 1: check upcoming stream ford
	for st_d: Dictionary in streams:
		var ds: float = float(st_d["s"]) - s
		if ds > look_min and ds < look_max * 0.85:
			return { "active": true, "kind": "WATER", "dir": 0, "grade": 0, "dist": int(roundf(ds)) }

	# Priority 2: check upcoming jump ramp
	for r_d: Dictionary in ramps:
		var dr: float = float(r_d["s"]) - s
		if dr > look_min and dr < look_max * 0.85:
			return { "active": true, "kind": "JUMP", "dir": 0, "grade": 0, "dist": int(roundf(dr)) }

	# Priority 3: scan ahead for sharpest upcoming corner & grade it 1 (hairpin) .. 6 (slight bend)
	var peak_c := 0.0
	var peak_abs := 0.0
	var peak_d := 0.0
	var step := 6.0
	var d: float = look_min
	while d <= look_max:
		var sp := sample_at_s(s + d)
		var c: float = float(sp["curvature"])
		var ac: float = absf(c)
		if ac > peak_abs:
			peak_abs = ac
			peak_c = c
			peak_d = d
		d += step

	if peak_abs < 0.016:
		return { "active": false }

	var grade: int = 6
	if peak_abs >= 0.068:
		grade = 1 # Hairpin!
	elif peak_abs >= 0.052:
		grade = 2
	elif peak_abs >= 0.039:
		grade = 3
	elif peak_abs >= 0.029:
		grade = 4
	elif peak_abs >= 0.021:
		grade = 5
	else:
		grade = 6

	# Positive curvature in our spline turns clockwise/right; negative turns left
	var dir_sign: int = 1 if peak_c > 0.0 else -1
	return { "active": true, "kind": "TURN", "dir": dir_sign, "grade": grade, "dist": int(roundf(peak_d)) }

func _create_boost_shader() -> void:
	_boost_shader = Shader.new()
	_boost_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 col_bg : source_color = vec3(0.11, 0.14, 0.17);
uniform vec3 col_a  : source_color = vec3(0.95, 0.68, 0.16);
uniform vec3 col_b  : source_color = vec3(0.22, 0.84, 0.96);

void fragment() {
	vec2 uv = UV;
	float arrow = abs(uv.x - 0.5) * 1.9;
	float pattern = fract((uv.y * 3.0 - TIME * 2.6) + arrow * 0.9);
	float stripe_a = smoothstep(0.08, 0.14, pattern) * (1.0 - smoothstep(0.36, 0.42, pattern));
	float stripe_b = smoothstep(0.56, 0.62, pattern) * (1.0 - smoothstep(0.76, 0.82, pattern));
	vec3 c = mix(col_bg, col_a * 1.35, stripe_a);
	c = mix(c, col_b * 1.25, stripe_b);
	float border = step(uv.x, 0.06) + step(0.94, uv.x);
	c = mix(c, vec3(0.92, 0.88, 0.78), clamp(border, 0.0, 1.0));
	ALBEDO = c;
}
"""

func _place_boost_pads() -> void:
	var fracs: Array[float] = [0.095, 0.34, 0.785]
	var offsets: Array[float] = [0.0, -1.6, 1.2]
	if is_rally_stage:
		fracs = [0.11, 0.59, 0.92]
		offsets = [0.0, 0.0, 0.0]
	var mat := ShaderMaterial.new()
	mat.shader = _boost_shader

	for idx in range(fracs.size()):
		var s: float = fracs[idx] * total_length
		var sp := sample_at_s(s)
		var pos: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * offsets[idx]
		var tang: Vector3 = sp["tan"]
		var nor: Vector3 = sp["normal"]
		var yaw: float = atan2(tang.x, tang.z)

		var pad_mesh := PlaneMesh.new()
		pad_mesh.size = Vector2(4.2, 6.0)
		var mi := MeshInstance3D.new()
		mi.mesh = pad_mesh
		mi.material_override = mat
		mi.position = pos + Vector3(0, ROAD_Y + 0.025, 0)
		mi.rotation.y = yaw
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

		var frame := BoxMesh.new()
		frame.size = Vector3(4.5, 0.03, 6.3)
		_add_flat_shape(frame, BauhausPalette.make_matte(BauhausPalette.INK, 0.7, 0.0), pos + Vector3(0, ROAD_Y + 0.005, 0), yaw)

		boost_pads.append({ "pos": pos, "tan": tang, "normal": nor, "s": s })

func _place_ramps() -> void:
	var fracs: Array[float] = [0.225, 0.565]
	if is_rally_stage:
		fracs = [0.29, 0.69]
	for f: float in fracs:
		var s: float = f * total_length
		var sp := sample_at_s(s)
		var pos: Vector3 = sp["pos"]
		var tang: Vector3 = sp["tan"]
		var nor: Vector3 = sp["normal"]
		var yaw: float = atan2(-tang.x, -tang.z)

		var ramp_root := Node3D.new()
		ramp_root.position = pos + Vector3(0, ROAD_Y, 0)
		ramp_root.rotation.y = yaw
		add_child(ramp_root)

		if _ramp_scene:
			var rnode := _ramp_scene.instantiate() as Node3D
			ramp_root.add_child(rnode)

		# Real Jolt 3D StaticBody3D collider on Physics Layer 2 matching prop_ramp.glb millimeter-exact!
		# Concave curved kicker h(u) = 1.28 * u^2 (len 8.4m, width 6.8m, solid vertical side & rear walls!)
		var body := StaticBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		ramp_root.add_child(body)

		var ramp_len := 8.4
		var ramp_hw := 3.4
		var ramp_max_h := 1.28
		var segs := 18
		var faces := PackedVector3Array()

		for si in range(segs):
			var u0: float = float(si) / float(segs)
			var u1: float = float(si + 1) / float(segs)
			var z0: float = ramp_len * 0.5 - u0 * ramp_len # entry +4.2 -> exit lip -4.2
			var z1: float = ramp_len * 0.5 - u1 * ramp_len
			var h0: float = ramp_max_h * u0 * u0
			var h1: float = ramp_max_h * u1 * u1

			var l0 := Vector3(-ramp_hw, h0, z0)
			var r0 := Vector3( ramp_hw, h0, z0)
			var l1 := Vector3(-ramp_hw, h1, z1)
			var r1 := Vector3( ramp_hw, h1, z1)
			var lb0 := Vector3(-ramp_hw, 0.0, z0)
			var rb0 := Vector3( ramp_hw, 0.0, z0)
			var lb1 := Vector3(-ramp_hw, 0.0, z1)
			var rb1 := Vector3( ramp_hw, 0.0, z1)

			# Main curved deck
			faces.append(l0); faces.append(l1); faces.append(r1)
			faces.append(l0); faces.append(r1); faces.append(r0)
			# Solid vertical left wall
			faces.append(lb0); faces.append(lb1); faces.append(l1)
			faces.append(lb0); faces.append(l1); faces.append(l0)
			# Solid vertical right wall
			faces.append(rb1); faces.append(rb0); faces.append(r0)
			faces.append(rb1); faces.append(r0); faces.append(r1)

		# Solid vertical rear cliff wall (under launch lip at z = -4.2)
		var rl_b := Vector3(-ramp_hw, 0.0, -ramp_len * 0.5)
		var rr_b := Vector3( ramp_hw, 0.0, -ramp_len * 0.5)
		var rl_t := Vector3(-ramp_hw, ramp_max_h, -ramp_len * 0.5)
		var rr_t := Vector3( ramp_hw, ramp_max_h, -ramp_len * 0.5)
		faces.append(rl_b); faces.append(rr_b); faces.append(rr_t)
		faces.append(rl_b); faces.append(rr_t); faces.append(rl_t)

		var col_shape := CollisionShape3D.new()
		var concave := ConcavePolygonShape3D.new()
		concave.backface_collision = true
		concave.set_faces(faces)
		col_shape.shape = concave
		body.add_child(col_shape)

		ramps.append({
			"pos": pos, "tan": tang, "normal": nor, "s": s,
			"width": 6.8, "length": 8.4, "height": 1.28, "body": body,
		})

func _place_scenic_props() -> void:
	# Grandstands: GP north edge OR Start A / Finish B village in Rallye mode
	if _tribune_scene and not is_rally_stage:
		var t1_pos := Vector3(-16.0, terrain_height(-16.0, -43.5) - 0.15, -43.5)
		var t1 := _tribune_scene.instantiate() as Node3D
		t1.position = t1_pos
		t1.rotation.y = 0.0
		t1.scale = Vector3(1.18, 1.15, 1.15)
		add_child(t1)

		var t2_pos := Vector3(32.0, terrain_height(32.0, -42.5) - 0.15, -42.5)
		var t2 := _tribune_scene.instantiate() as Node3D
		t2.position = t2_pos
		t2.rotation.y = deg_to_rad(-8.0)
		t2.scale = Vector3(0.95, 1.0, 0.95)
		add_child(t2)
	elif _tribune_scene and is_rally_stage:
		var t_fin := _tribune_scene.instantiate() as Node3D
		t_fin.position = Vector3(-12.0, terrain_height(-12.0, -304.0) - 0.15, -304.0)
		t_fin.rotation.y = deg_to_rad(18.0)
		t_fin.scale = Vector3(1.1, 1.1, 1.1)
		add_child(t_fin)

	# Cozy rally spectator & service tents
	if _tent_scene:
		var tent_spots := [
			{ "p": Vector2(-8.0, 13.5), "r": 12.0 },
			{ "p": Vector2(-1.0, 14.0), "r": -8.0 },
			{ "p": Vector2(6.0, 13.5), "r": 5.0 },
			{ "p": Vector2(72.0, -18.0), "r": -65.0 },
			{ "p": Vector2(-73.0, 12.0), "r": 72.0 },
			{ "p": Vector2(-36.0, -44.0), "r": 10.0 },
		]
		if is_rally_stage:
			tent_spots = [
				{ "p": Vector2(-24.0, 68.0), "r": 80.0 },
				{ "p": Vector2( 12.0, 66.0), "r": -85.0 },
				{ "p": Vector2( 12.0, 58.0), "r": -92.0 },
				{ "p": Vector2(-16.0, -296.0), "r": 45.0 },
				{ "p": Vector2( 22.0, -296.0), "r": -40.0 },
				{ "p": Vector2( 58.0, -110.0), "r": -85.0 },
			]
		for ts: Dictionary in tent_spots:
			var xy: Vector2 = ts["p"]
			var tent := _tent_scene.instantiate() as Node3D
			tent.position = Vector3(xy.x, terrain_height(xy.x, xy.y) - 0.05, xy.y)
			tent.rotation.y = deg_to_rad(float(ts["r"]))
			add_child(tent)

	# Lush Scandinavian Pine & Autumn Birch forest groves grounded onto rolling terrain!
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var placed_trees := 0
	var attempts := 0
	var is_lite: bool = OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	var target_trees := (115 if is_rally_stage else 70) if is_lite else (230 if is_rally_stage else 118)
	var max_attempts := 1300 if is_rally_stage else 600
	while placed_trees < target_trees and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-108.0, 108.0)
		var z: float = rng.randf_range(-336.0, 92.0) if is_rally_stage else rng.randf_range(-88.0, 56.0)
		if not is_rally_stage and z > 42.0 and absf(x) < 42.0:
			continue
		var d: float = _min_dist_to_track(x, z)
		if d < 14.8:
			continue
		if not is_rally_stage and absf(z - (-43.0)) < 9.5 and x > -30.0 and x < 44.0:
			continue
		var grove: float = sin(x * 0.075 + 0.5) * cos(z * 0.085 - 0.2)
		if grove < -0.25 and d < 30.0:
			continue
		var y: float = terrain_height(x, z) - 0.12
		var use_birch: bool = rng.randf() < 0.32
		var scene_use: PackedScene = _birch_scene if use_birch else _pine_scene
		if scene_use == null:
			continue
		var tree_node := scene_use.instantiate() as Node3D
		tree_node.position = Vector3(x, y, z)
		tree_node.rotation.y = rng.randf_range(0.0, TAU)
		var sc: float = rng.randf_range(0.80, 1.52)
		tree_node.scale = Vector3(sc, sc * rng.randf_range(0.92, 1.18), sc)
		add_child(tree_node)
		placed_trees += 1

	# Sculpted granite hillside boulders
	var placed_rocks := 0
	attempts = 0
	var target_rocks := (32 if is_rally_stage else 18) if is_lite else (58 if is_rally_stage else 30)
	while placed_rocks < target_rocks and attempts < 450:
		attempts += 1
		var x: float = rng.randf_range(-95.0, 95.0)
		var z: float = rng.randf_range(-320.0, 80.0) if is_rally_stage else rng.randf_range(-72.0, 48.0)
		var d: float = _min_dist_to_track(x, z)
		if d < 13.8 or d > 58.0:
			continue
		if _rock_scene == null:
			continue
		var rk := _rock_scene.instantiate() as Node3D
		rk.position = Vector3(x, terrain_height(x, z) - 0.22, z)
		rk.rotation.y = rng.randf_range(0.0, TAU)
		var sc: float = rng.randf_range(0.75, 1.75)
		rk.scale = Vector3(sc, sc * rng.randf_range(0.75, 1.15), sc)
		add_child(rk)
		placed_rocks += 1
