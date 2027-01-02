class_name TrackBuilder
extends Node3D

## Art-of-Rally inspired Scandinavian golden-hour circuit builder.
## Generates rolling sculpted 3D terrain surrounding a flat-cradled spline tarmac road
## with smooth procedural asphalt/gravel shaders, continuous extruded curbs,
## guardrails, pine/birch forests, boulders, rally tents, gantries, and jump ramps.

const ROAD_HALF_WIDTH := 6.6
const GRAVEL_WIDTH := 2.25 # 6.6..8.85 = SAND, 8.85..10.8 = ERDE
const CURB_WIDTH := 1.05
const WALL_HALF_WIDTH := 10.8 # where the road has its normal width
const SHOULDER := WALL_HALF_WIDTH - ROAD_HALF_WIDTH
const RUN_OFF := 7.0 # open sections: grass beside the shoulder, then the ditch
const CLASSIC_SAMPLES := 260 # tracks from before the catalog: their courses must not change, ghosts depend on them
const ROAD_Y := 0.06

## Ground of every biome: surface ids of the three shoulder zones, of the soft spots on the road and of random tracks.
const BIOME_GROUND: Dictionary = {
	"sonnenwald": { "shoulder": [1, 2, 3], "soft": [6], "road": "AKEK" },
	"regenwald": { "shoulder": [1, 6, 3], "soft": [6], "road": "WMEMK" },
	"wueste": { "shoulder": [1, 2, 2], "soft": [10], "road": "SKAS" },
	"schneenacht": { "shoulder": [7, 7, 11], "soft": [8, 11], "road": "NANIN" },
	"lissabon": { "shoulder": [0, 0, 0], "soft": [6], "road": "A" }, # pavement
}
const SURFACE_CODES: Dictionary = { "A": 0, "K": 1, "S": 2, "E": 3, "M": 6, "N": 7, "I": 8, "W": 9 }
## Dark and light tone of each surface (shoulder & soft spots)
const SURFACE_TONES: Dictionary = {
	0: [Color(0.60, 0.57, 0.52), Color(0.80, 0.77, 0.70)], # only beside the road: light paving stones
	1: [Color(0.45, 0.43, 0.40), Color(0.68, 0.65, 0.60)],
	2: [Color(0.76, 0.61, 0.33), Color(0.94, 0.81, 0.49)],
	3: [Color(0.20, 0.12, 0.068), Color(0.39, 0.24, 0.135)],
	6: [Color(0.18, 0.12, 0.07), Color(0.34, 0.23, 0.14)],
	7: [Color(0.66, 0.74, 0.85), Color(0.90, 0.94, 0.99)],
	8: [Color(0.42, 0.68, 0.84), Color(0.74, 0.91, 0.99)],
	10: [Color(0.86, 0.66, 0.34), Color(1.0, 0.88, 0.58)],
	11: [Color(0.78, 0.84, 0.93), Color(0.97, 0.99, 1.0)],
}
const SOFT_NAMES: Dictionary = { 6: "SCHLAMMLOCH", 8: "EISPLATTE", 10: "SANDWEHE", 11: "SCHNEEWEHE" }
const ARENA_WALL := 14.0

const ENDURANCE_DIFFICULTIES: Array[Dictionary] = [
	{
		"id": "easy",
		"label": "LEICHT",
		"col": Color("#38A882"),
		"segments": 20,
		"z_min": 38.0, "z_max": 48.0,
		"x_amp": 38.0,
		"y_max": 16.0, "max_slope": 0.17, "crests": 0,
		"cp_spacing": 135.0,
		"pace_start": 1.12, "pace_end": 1.00, "start_pad": 4.0,
		"streams": 1, "puddles": 6, "boulders": 5, "props": 16,
	},
	{
		"id": "medium",
		"label": "MITTEL",
		"col": Color("#E09F26"),
		"segments": 24,
		"z_min": 35.0, "z_max": 44.0,
		"x_amp": 52.0,
		"y_max": 28.0, "max_slope": 0.26, "crests": 2,
		"cp_spacing": 140.0,
		"pace_start": 0.98, "pace_end": 0.86, "start_pad": 2.5,
		"streams": 2, "puddles": 7, "boulders": 10, "props": 24,
	},
	{
		"id": "hard",
		"label": "SCHWER",
		"col": Color("#D9422C"),
		"segments": 28,
		"z_min": 32.0, "z_max": 40.0,
		"x_amp": 66.0,
		"y_max": 42.0, "max_slope": 0.34, "crests": 4,
		"cp_spacing": 145.0,
		"pace_start": 0.90, "pace_end": 0.76, "start_pad": 1.5,
		"streams": 2, "puddles": 8, "boulders": 16, "props": 32,
	},
]

var spec: Dictionary = {} # entry of TrackCatalog or endurance_spec()
var is_rally_stage: bool = false # open course from A to B, otherwise a closed circuit
var is_endurance_stage: bool = false
var scenario: ScenarioTuning = null
var endurance_difficulty: int = 1
var endurance_seed: int = 0
var _endurance_stream_fracs: Array[float] = [0.35, 0.70]
var sample_n: int = CLASSIC_SAMPLES
var half_w: PackedFloat32Array = [] # half width of the road, see _plan_widths()
var open_l: PackedFloat32Array = [] # 0 = guard rail right behind the shoulder, 1 = none; in between it bends away
var open_r: PackedFloat32Array = []
var open_parts: Array[Dictionary] = [] # { side, a, b }: samples without guard rail
var narrows: Array[Vector2] = [] # start and end (m)
var shoulder_w: PackedFloat32Array = [] # ground between road and guard rail, next to nothing on bridges and in villages
var passages: Array[Dictionary] = [] # bridges and villages: { kind, s, half }, see _find_villages()
var ends: Array[StageEnd] = [] # yards behind start and finish
var is_open_field: bool = false # no road at all, see DuneTrack
var free_crowds: Array = [] # the same for people in open country, who jump aside
var fixed_crowds: Array = [] # Array[Vector3] each: people who stay where they are
var _keep_off: PackedVector3Array = [] # x, z, radius of the houses beside the road
var banks: PackedFloat32Array = [] # sideways tilt of the road: height per metre to the right
var _surf_id: PackedInt32Array = [] # road surface sections ...
var _surf_s: PackedFloat32Array = [] # ... and where they begin (m)
var patches: Array[Dictionary] = [] # soft spots: mud holes, sand drifts, ice plates
var is_stage_end: bool = false # piece of road behind start or finish, see StageEnd
var ditches: Array[float] = [] # water across a circuit (s)
var blocks: Array[Dictionary] = [] # concrete chicanes of a circuit: { s, side }

## Joker detour of a circuit: a second road with its own geometry between two points of the lap.
const JOKER_ROAD_DROP := 0.014 # lies slightly lower, so both roads never flicker where they overlap
var joker: TrackBuilder = null
var joker_from: float = 0.0
var joker_to: float = 0.0
var joker_side: float = 1.0 # 1 = turns off to the right, -1 = to the left
var _main: TrackBuilder = null # set on the joker road itself
var _joker_ctrl: Array[Vector3] = []
var _bounds := Rect2()
var _env_lo: PackedFloat32Array = [] # westernmost / easternmost road position per slice of 12 m
var _env_hi: PackedFloat32Array = []

var points: Array[Vector3] = []
var tangents: Array[Vector3] = []
var normals: Array[Vector3] = []
var curvatures: Array[float] = []
var slopes: Array[float] = []
var vcurvs: Array[float] = [] # change of slope per metre: negative on crests, positive in dips
var crests: Array[float] = [] # position (s) of the short jump crests
var _far_heights: Array[Vector3] = [] # a few road points for smooth hills between two road sections
const FAR_MARGIN := 120.0
const FAR_CELL := 12.0
var _far_grid: PackedFloat32Array = []
var _far_nx: int = 0
var cum_len: Array[float] = []
var total_length: float = 1.0

var boost_pads: Array[Dictionary] = []
var ramps: Array[Dictionary] = []
var checkpoints: Array[Dictionary] = []
var collision_posts: Array[Dictionary] = []
var knockables: Array[Dictionary] = []
var pacenotes: Array[Dictionary] = []
var puddles: Array[Dictionary] = []
var streams: Array[Dictionary] = []
var _river_defs: Array[Dictionary] = [] # world-spanning meandering rivers per stage

var _arch_scene: PackedScene
var _rock_scene: PackedScene
var _tent_scene: PackedScene
var _tribune_scene: PackedScene

var _water_shader: Shader
var _puddle_shader: Shader
var _puddle_mats: Array[ShaderMaterial] = []
var _ground_mats: Array[ShaderMaterial] = [] # road and shoulder

# Spline segments grouped into bounded chunks -> whole chunks are skipped during closest-point lookups
const CHUNK_SIZE := 13
var _chunk_min := PackedVector2Array()
var _chunk_max := PackedVector2Array()
var _chunk_hint: int = 0 # chunk of the previous hit (neighbouring lookups usually land there again)
# Nodes whose density depends on the graphics tier (terrain & vegetation), see rebuild_quality_detail()
var _terrain_nodes: Array[Node] = []
var _scenic_nodes: Array[Node] = []
var crowd: Crowd
var cars: Array = [] # everyone driving here, set by the game
var _terrain_mat: ShaderMaterial
static var _scene_cache: Dictionary = {}
static var _shader_cache: Dictionary = {} # code -> Shader: building one takes long in browsers, so tracks share them
static var _mesh_parts_cache: Dictionary = {}

static func _load_cached_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var sc := load(path) as PackedScene
	_scene_cache[path] = sc
	return sc

static func _get_mesh_parts(path: String) -> Array[Dictionary]:
	if _mesh_parts_cache.has(path):
		return _mesh_parts_cache[path]
	var parts: Array[Dictionary] = []
	var sc := _load_cached_scene(path)
	if sc == null:
		_mesh_parts_cache[path] = parts
		return parts
	var inst := sc.instantiate()
	_collect_mesh_parts_recursive(inst, Transform3D.IDENTITY, parts)
	inst.free()
	_mesh_parts_cache[path] = parts
	return parts

static func _collect_mesh_parts_recursive(node: Node, parent_xf: Transform3D, out: Array[Dictionary]) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append({ "mesh": mi.mesh, "mat": mi.material_override, "xf": xf })
	for c in node.get_children():
		_collect_mesh_parts_recursive(c, xf, out)

func _build_spline_chunks() -> void:
	_chunk_min.clear()
	_chunk_max.clear()
	_chunk_hint = 0
	for first in range(0, sample_n, CHUNK_SIZE):
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		# Includes the first point of the next chunk so every segment is fully covered
		for i in range(first, mini(first + CHUNK_SIZE, sample_n) + 1):
			var p: Vector3 = points[mini(i, sample_n - 1) if is_rally_stage else (i % sample_n)]
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
		_chunk_min.append(lo)
		_chunk_max.append(hi)

## Squared XZ distance to a chunk's bounds: no point inside the chunk can be closer than this.
func _chunk_dist2(c: int, x: float, z: float) -> float:
	var lo: Vector2 = _chunk_min[c]
	var hi: Vector2 = _chunk_max[c]
	var dx: float = maxf(maxf(lo.x - x, x - hi.x), 0.0)
	var dz: float = maxf(maxf(lo.y - z, z - hi.y), 0.0)
	return dx * dx + dz * dz

## Rebuilds only terrain & vegetation for the current graphics tier. Road, checkpoints, obstacles
## and every reference held by the cars stay untouched, so this is safe in the middle of a session.
func rebuild_quality_detail() -> void:
	_build_replaceable(_terrain_nodes, _build_rolling_terrain)
	_build_replaceable(_scenic_nodes, _place_scenic_props)

## Switches ground colors and vegetation to another biome without rebuilding the track.
func apply_scenario_look(scn: ScenarioTuning) -> void:
	if scn == null or scn == scenario:
		return
	scenario = scn
	_apply_terrain_colors()
	_build_replaceable(_scenic_nodes, _place_scenic_props)

func _apply_terrain_colors() -> void:
	if scenario == null or _terrain_mat == null:
		return
	# Below the snow line of a high pass it is still green
	var low: ScenarioTuning = ScenarioCatalog.get_by_id("sonnenwald") if spec.has("snow_line") else scenario
	_terrain_mat.set_shader_parameter("meadow_olive", low.meadow_olive)
	_terrain_mat.set_shader_parameter("meadow_gold", low.meadow_gold)
	_terrain_mat.set_shader_parameter("moss_deep", low.moss_deep)
	_terrain_mat.set_shader_parameter("ridge_rock", low.ridge_rock)
	_terrain_mat.set_shader_parameter("strata", 1.0 if scenario.id == "wueste" else 0.0)
	if spec.has("snow_line"):
		_terrain_mat.set_shader_parameter("snow_line", float(spec["snow_line"]))
		_terrain_mat.set_shader_parameter("snow_steep", 0.32)
	if str(spec["kind"]) == "hill":
		var top: float = points[-1].y
		_terrain_mat.set_shader_parameter("ridge_rock", low.ridge_rock.lightened(0.16)) # large cliffs in the shade stay readable
		_terrain_mat.set_shader_parameter("tint_range", Vector2(top * 0.25, top * 0.7))
		if scenario.id == "sonnenwald":
			_terrain_mat.set_shader_parameter("bare_line", top * 0.75)

## Runs a builder and remembers the nodes it added in `slot`, replacing what was there before.
func _build_replaceable(slot: Array[Node], builder: Callable) -> void:
	for n: Node in slot:
		remove_child(n)
		n.queue_free()
	slot.clear()
	var before: int = get_child_count()
	builder.call()
	for i in range(before, get_child_count()):
		slot.append(get_child(i))

## Spec of a random track: same seed, difficulty and biome give the same track on every device.
static func endurance_spec(p_seed: int, diff: int, biome: String) -> Dictionary:
	var cfg: Dictionary = ENDURANCE_DIFFICULTIES[diff]
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed * 53 + diff * 7 + 5
	var codes: String = BIOME_GROUND[biome]["road"]
	var surf: Array = [[0.0, codes[0]]]
	var at := 0.0
	var k := 0
	while at < 0.86:
		at += rng.randf_range(0.11, 0.20)
		k += 1
		surf.append([at, codes[k % codes.length()]])
	return {
		"id": "random_%d_%d_%s" % [p_seed, diff, biome], "name": "Zufallsstrecke", "kind": "endurance", "biome": biome,
		"seed": p_seed, "diff": diff, "surf": surf, "max_slope": cfg["max_slope"], "crests": [], "streams": [],
		"puddles": cfg["puddles"] if biome != "wueste" and biome != "schneenacht" else 0,
		"boulders": cfg["boulders"], "props": cfg["props"], "patches": 2 + diff * 2,
		"villages": [rng.randf_range(0.22, 0.40)], "bridges": [[rng.randf_range(0.55, 0.82), "lane" if rng.randf() < 0.5 else "river"]],
	}

func build_begin(p_spec: Dictionary, p_scenario: ScenarioTuning = null) -> void:
	spec = p_spec
	is_rally_stage = str(spec["kind"]) != "cross"
	is_endurance_stage = str(spec["kind"]) == "endurance"
	endurance_difficulty = int(spec.get("diff", 1))
	endurance_seed = int(spec.get("seed", 0))
	scenario = p_scenario if p_scenario != null else ScenarioCatalog.get_by_id(str(spec["biome"]))
	_arch_scene    = _load_cached_scene("res://assets/models/prop_arch.glb")
	_rock_scene    = _load_cached_scene("res://assets/models/prop_boulder.glb")
	_tent_scene    = _load_cached_scene("res://assets/models/prop_tent.glb")
	_tribune_scene = _load_cached_scene("res://assets/models/prop_tribune.glb")

func build_step(step_idx: int) -> Dictionary:
	const TOTAL_STEPS := 8
	match step_idx:
		0:
			_create_water_shader()
			_create_puddle_shader()
			_sample_spline()
			_prepare_stage_rivers()
			_build_spline_chunks()
			_read_surfaces()
			_build_joker_line()
			_plan_ends()
			_plan_widths()
			return { "label": "Streckengeometrie…", "progress": 0.14, "done": false }
		1:
			_build_replaceable(_terrain_nodes, _build_rolling_terrain)
			return { "label": "Landschaft…", "progress": 0.34, "done": false }
		2:
			for line: TrackBuilder in _roads():
				line._build_gravel_shoulder()
				line._build_road_mesh()
			return { "label": "Fahrbahn & Belag…", "progress": 0.50, "done": false }
		3:
			for line: TrackBuilder in _roads():
				line._build_smooth_curbs()
				line._build_rally_guardrails()
			return { "label": "Curbs & Leitplanken…", "progress": 0.64, "done": false }
		4:
			_build_start_finish_graphics()
			_build_bridges()
			for e: StageEnd in ends:
				e.build_yard(_ground_mats[0])
			if str(spec["kind"]) == "test":
				TestGround.decorate(self)
			collision_posts.clear()
			knockables.clear()
			pacenotes.clear()
			return { "label": "Start & Ziel…", "progress": 0.74, "done": false }
		5:
			if is_rally_stage:
				_build_rally_checkpoints()
			_build_rally_water_features()
			_build_patches()
			if is_rally_stage:
				_build_ditch_water()
			return { "label": "Checkpoints & Bäche…", "progress": 0.84, "done": false }
		6:
			_build_rally_obstacles()
			if is_rally_stage:
				_build_fixed_pacenotes()
			else:
				_build_circuit_furniture()
			return { "label": "Hindernisse & Co-Driver…", "progress": 0.91, "done": false }
		_:
			_build_replaceable(_scenic_nodes, _place_scenic_props)
			return { "label": "Vegetation (MultiMesh)…", "progress": 1.0, "done": true }

func build(p_spec: Dictionary, p_scenario: ScenarioTuning = null) -> void:
	build_begin(p_spec, p_scenario)
	for s in range(8):
		build_step(s)

func _roads() -> Array[TrackBuilder]:
	var out: Array[TrackBuilder] = [self]
	if joker != null:
		out.append(joker)
	for e: StageEnd in ends:
		out.append(e.line)
	return out

func _plan_ends() -> void:
	ends.clear()
	if not is_rally_stage or str(spec["kind"]) == "test":
		return
	for at_start: bool in [true, false]:
		var e := StageEnd.plan(self, at_start)
		if e == null:
			continue
		e.build_line()
		ends.append(e)
	for e: StageEnd in ends:
		for p: Vector3 in e.outline():
			_bounds = _bounds.expand(Vector2(p.x, p.z))
			_far_heights.append(p)
	_update_envelope()

func _read_surfaces() -> void:
	_surf_id.clear()
	_surf_s.clear()
	for e: Array in spec["surf"]:
		_surf_id.append(int(SURFACE_CODES[e[1]]))
		_surf_s.append(float(e[0]) * total_length)

func road_surface_at(s: float) -> int:
	var id: int = _surf_id[0]
	for i in range(1, _surf_s.size()):
		if s >= _surf_s[i]:
			id = _surf_id[i]
	return id

## Second road between two points of the lap. It meets the main road at the same height and direction.
func _build_joker_line() -> void:
	if not spec.has("joker"):
		return
	var cfg: Dictionary = spec["joker"]
	joker_from = float(cfg["from"]) * total_length
	joker_to = float(cfg["to"]) * total_length
	joker = TrackBuilder.new()
	joker._main = self
	joker.is_rally_stage = true
	joker.scenario = scenario
	joker.spec = { "id": spec["id"], "kind": "joker", "biome": spec["biome"], "surf": [[0, cfg.get("surf", "K")]] }
	joker._joker_ctrl = [sample_at_s(joker_from - 15.0)["pos"], sample_at_s(joker_from)["pos"]]
	for p: Array in cfg["pts"]:
		joker._joker_ctrl.append(Vector3(p[0], 0.0, p[1]))
	joker._joker_ctrl.append_array([sample_at_s(joker_to)["pos"], sample_at_s(joker_to + 15.0)["pos"]])
	add_child(joker)
	joker._sample_spline()
	var a: float = joker.points[0].y
	var b: float = joker.points[-1].y
	for i in range(joker.sample_n):
		var p: Vector3 = joker.points[i]
		var c := _line_closest(p.x, p.z)
		p.y = lerpf(c.y, lerpf(a, b, float(i) / float(joker.sample_n - 1)), smoothstep(14.0, 32.0, sqrt(c.x)))
		joker.points[i] = p
	joker._prepare_stage_rivers()
	joker._build_spline_chunks()
	joker._read_surfaces()
	var split := sample_at_s(joker_from)
	joker_side = signf(((joker.sample_at_s(30.0)["pos"] as Vector3) - (split["pos"] as Vector3)).dot(split["normal"]))
	_far_heights.append_array(joker._far_heights)
	for p: Vector3 in joker.points:
		_bounds = _bounds.expand(Vector2(p.x, p.z))

## True where a wall, curb or shoulder of this road would stand in the middle of the other one.
func _blocked_by_other_road(p: Vector3, reach: float) -> bool:
	var other: TrackBuilder = _main if _main != null else joker
	return other != null and other._line_closest(p.x, p.z).x < reach * reach

## Road ahead of a car. Cars that want the joker get the detour from the split on.
func sample_path(s: float, ahead: float, use_joker: bool, real_js: float = -1.0) -> Dictionary:
	if joker == null or not use_joker:
		return sample_at_s(s + ahead)
	var stretch: float = joker.total_length / (joker_to - joker_from)
	var rest: float = s
	var go: float = ahead
	if rest < joker_from:
		if rest + go < joker_from:
			return sample_at_s(rest + go)
		go -= joker_from - rest
		rest = joker_from
	if rest >= joker_to:
		return sample_at_s(rest + go)
	var js: float = (real_js if real_js >= 0.0 and s >= joker_from else (rest - joker_from) * stretch) + go
	if js >= joker.total_length:
		return sample_at_s(joker_to + js - joker.total_length)
	return joker.sample_at_s(js)

## Puts knocked-over barrels & tire stacks back in place when a built track is reused for a restart.
func reset_knockables() -> void:
	for k_d: Dictionary in knockables:
		if not bool(k_d["hit"]):
			continue
		var node := k_d["node"] as Node3D
		node.transform = k_d["home"]
		node.reset_physics_interpolation()
		k_d["hit"] = false
		k_d["settled"] = false
		k_d["vel"] = Vector3.ZERO
		k_d["ang_vel"] = Vector3.ZERO

func _physics_process(delta: float) -> void:
	# Animate knocked barrels & tire stacks with crisp gravity, road bounce & tumble!
	if knockables.is_empty():
		return
	for k_d: Dictionary in knockables:
		if not bool(k_d["hit"]):
			continue
		var node := k_d["node"] as Node3D
		if node == null or bool(k_d["settled"]):
			continue
		var vel: Vector3 = k_d["vel"]
		var avel: Vector3 = k_d["ang_vel"]
		vel.y -= 24.0 * delta
		node.position += vel * delta
		node.rotation += avel * delta
		var floor_y: float = float(k_d["floor_y"])
		if node.position.y < floor_y:
			node.position.y = floor_y
			if absf(vel.y) > 2.2:
				vel.y = absf(vel.y) * 0.36
				vel.x *= 0.72
				vel.z *= 0.72
				avel *= 0.65
			else:
				vel.y = 0.0
				vel.x *= exp(-5.0 * delta)
				vel.z *= exp(-5.0 * delta)
				avel *= exp(-5.5 * delta)
				if vel.length() < 0.25 and avel.length() < 0.3:
					k_d["settled"] = true
		k_d["vel"] = vel
		k_d["ang_vel"] = avel

func _control_points() -> Array[Vector3]:
	if is_endurance_stage:
		return _generate_endurance_control_points()
	if not _joker_ctrl.is_empty():
		return _joker_ctrl
	var out: Array[Vector3] = []
	for p: Array in spec["pts"]:
		out.append(Vector3(p[0], p[1], p[2]))
	return out

## Course from straights and bends ("path"), one point per metre, heights from the profile "h".
func _trace_path() -> Array[Vector3]:
	var flat: Array[Vector3] = [Vector3(0.0, 0.0, 80.0)]
	var heading := 0.0 # 0 = north, positive = right
	var steep: PackedFloat32Array = [1.0] # mountain roads: share of the climb per metre
	var ramps := 0
	for m: Array in spec["path"]:
		var is_bend: bool = str(m[0]) != "S"
		var length: float = deg_to_rad(float(m[1])) * float(m[2]) if is_bend else float(m[1])
		var bend: float = (1.0 if str(m[0]) == "R" else -1.0) / float(m[2]) if is_bend else 0.0
		var n: int = maxi(int(roundf(length)), 1)
		var d: float = length / float(n)
		# Bends are flatter the tighter they are, every second straight is a real ramp
		var push: float = lerpf(0.55, 1.0, clampf((float(m[2]) - 24.0) / 56.0, 0.0, 1.0)) if is_bend else 1.15
		if not is_bend:
			ramps += 1
			if ramps % 2 == 0:
				push = 1.6
		for _i in range(n):
			steep.append(push * d)
			heading += bend * d * 0.5
			flat.append(flat[-1] + Vector3(sin(heading) * d, 0.0, -cos(heading) * d))
			heading += bend * d * 0.5
	var prof: Array = spec["h"]
	var is_climb: bool = str(spec["kind"]) == "hill"
	var k := 0
	for i in range(flat.size()):
		var u: float = float(i) / float(flat.size() - 1)
		while k < prof.size() - 2 and u > float(prof[k + 1][0]):
			k += 1
		var t: float = clampf((u - float(prof[k][0])) / maxf(float(prof[k + 1][0]) - float(prof[k][0]), 0.0001), 0.0, 1.0)
		flat[i].y = lerpf(float(prof[k][1]), float(prof[k + 1][1]), t if is_climb else smoothstep(0.0, 1.0, t))
	if is_climb:
		_shape_climb(flat, steep)
	return flat

## Gives the even climb of a mountain road its ramps and flatter bends; start, finish and total height stay as they are.
func _shape_climb(flat: Array[Vector3], steep: PackedFloat32Array) -> void:
	var n: int = flat.size()
	var even: PackedFloat32Array = []
	for i in range(n):
		even.append(maxf(flat[i].y - flat[maxi(i - 1, 0)].y, 0.0) * steep[i])
	var sum := 0.0
	var soft: PackedFloat32Array = []
	for i in range(n): # changes of slope are spread over about 20 m
		var v := 0.0
		for j in range(-10, 11):
			v += even[clampi(i + j, 0, n - 1)]
		sum += v
		soft.append(sum)
	var top: float = flat[-1].y
	for i in range(n):
		flat[i].y = top * soft[i] / sum

var mountain_view: MountainView

## Too steep for houses and hay bales.
func _is_steep(x: float, z: float) -> bool:
	var y: float = terrain_height(x, z)
	return absf(terrain_height(x + 4.0, z) - y) > 2.4 or absf(terrain_height(x, z + 4.0) - y) > 2.4

func is_climb() -> bool:
	return str(spec["kind"]) == "hill"

## Boards with the height gained so far, every 25 m, facing the driver.
## Yellow board on two legs beside the road, facing the drivers.
func add_sign_board(pos: Vector3, tang: Vector3, text: String) -> void:
	var board_node := Node3D.new()
	board_node.position = pos
	board_node.rotation.y = atan2(-tang.x, -tang.z)
	add_child(board_node)
	for part: Array in [[Vector3(6.6, 2.3, 0.25), Vector3(0, 3.5, 0), HazardLook.SIGNAL_YELLOW], [Vector3(0.3, 6.4, 0.2), Vector3(-2.6, 0.2, -0.1), HazardLook.BLACK], [Vector3(0.3, 6.4, 0.2), Vector3(2.6, 0.2, -0.1), HazardLook.BLACK]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mi.mesh = box
		mi.material_override = BauhausPalette.make_emissive(part[2], 0.4, 0.6) if part[2] == HazardLook.SIGNAL_YELLOW else BauhausPalette.make_matte(part[2], 0.8, 0.0)
		mi.position = part[1]
		board_node.add_child(mi)
	var txt := Label3D.new()
	txt.text = text
	txt.font_size = 220
	txt.pixel_size = minf(0.0075, 6.0 / ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 220).x)
	txt.modulate = HazardLook.BLACK
	txt.outline_size = 0
	txt.position = Vector3(0, 3.5, 0.15)
	board_node.add_child(txt)

func _build_height_boards() -> void:
	var next := 25.0
	for i in range(20, sample_n - 20):
		if points[i].y - points[0].y < next:
			continue
		var side: float = 1.0 if int(next / 25.0) % 2 == 0 else -1.0
		if is_open_near(cum_len[i], side, 6.0):
			if is_open_near(cum_len[i], -side, 6.0):
				continue
			side = -side
		add_sign_board(points[i] + normals[i] * (side * (half_w[i] + SHOULDER + 2.4)), tangents[i], "+%d m" % int(next))
		next += 25.0

func _dense_course() -> Array[Vector3]:
	if spec.has("path"):
		return _trace_path()
	var ctrl := _control_points()
	var n_ctrl: int = ctrl.size()
	var dense: Array[Vector3] = []
	var steps_per_seg := 36
	# The outer points of a joker road only set its direction at the split
	var first: int = 1 if _main != null else 0
	var last: int = (n_ctrl - 2 if _main != null else n_ctrl - 1) if is_rally_stage else n_ctrl
	for i in range(first, last):
		var p0: Vector3 = ctrl[maxi(i - 1, 0)] if is_rally_stage else ctrl[(i - 1 + n_ctrl) % n_ctrl]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[mini(i + 1, n_ctrl - 1)] if is_rally_stage else ctrl[(i + 1) % n_ctrl]
		var p3: Vector3 = ctrl[mini(i + 2, n_ctrl - 1)] if is_rally_stage else ctrl[(i + 2) % n_ctrl]
		for k in range(steps_per_seg):
			dense.append(_catmull_rom(p0, p1, p2, p3, float(k) / float(steps_per_seg)))
	if is_rally_stage:
		dense.append(ctrl[last])
	return dense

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
	var dense := _dense_course()
	var dense_len: Array[float] = [0.0]
	for i in range(1, dense.size()):
		dense_len.append(dense_len[-1] + dense[i - 1].distance_to(dense[i]))
	var span_len: float = dense_len[-1] if is_rally_stage else (dense_len[-1] + dense[-1].distance_to(dense[0]))
	total_length = span_len
	var passes := 6
	if is_endurance_stage or spec.has("legacy"):
		sample_n = CLASSIC_SAMPLES
	elif _main != null:
		sample_n = int(span_len / 2.0)
		passes = 14
	elif is_rally_stage:
		sample_n = int(span_len / 2.8)
	else:
		sample_n = int(span_len / 6.0) * 4 # fine steps for jumps and waves, multiple of 4 for the curb pattern
		passes = 24

	points.clear()
	cum_len.clear()
	var dense_n: int = dense.size()
	var di := 0
	var denom: float = float(sample_n - 1) if is_rally_stage else float(sample_n)
	for i in range(sample_n):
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

	# Generous Laplacian smoothing passes guarantee smooth corner radii & hill curves
	# so offset walls, curbs & earth bands NEVER fold or flicker inside tight hairpins!
	for _pass in range(passes):
		var smoothed: Array[Vector3] = []
		smoothed.resize(sample_n)
		for i in range(sample_n):
			if is_rally_stage and (i == 0 or i == sample_n - 1):
				smoothed[i] = points[i]
				continue
			var p_idx: int = maxi(i - 1, 0) if is_rally_stage else ((i - 1 + sample_n) % sample_n)
			var n_idx: int = mini(i + 1, sample_n - 1) if is_rally_stage else ((i + 1) % sample_n)
			smoothed[i] = points[i] * 0.5 + (points[p_idx] + points[n_idx]) * 0.25
		points = smoothed

	banks.resize(sample_n)
	banks.fill(0.0)
	half_w.resize(sample_n)
	half_w.fill(ROAD_HALF_WIDTH)
	shoulder_w.resize(sample_n)
	shoulder_w.fill(SHOULDER)
	for side_open: PackedFloat32Array in [open_l, open_r]:
		side_open.resize(sample_n)
		side_open.fill(0.0)
	_bounds = Rect2(points[0].x, points[0].z, 0.0, 0.0)
	for p: Vector3 in points:
		_bounds = _bounds.expand(Vector2(p.x, p.z))
	tangents.clear()
	normals.clear()
	curvatures.clear()
	for i in range(sample_n):
		var prev_idx: int = maxi(i - 1, 0) if is_rally_stage else ((i - 1 + sample_n) % sample_n)
		var next_idx: int = mini(i + 1, sample_n - 1) if is_rally_stage else ((i + 1) % sample_n)
		var prev: Vector3 = points[prev_idx]
		var curr: Vector3 = points[i]
		var next: Vector3 = points[next_idx]
		var d_raw: Vector3 = next - prev
		var horz_len: float = maxf(Vector2(d_raw.x, d_raw.z).length(), 0.001)
		var tang := Vector3(d_raw.x, 0.0, d_raw.z).normalized()
		tangents.append(tang)
		normals.append(Vector3(-tang.z, 0.0, tang.x))
		var v1 := Vector3(curr.x - prev.x, 0.0, curr.z - prev.z)
		var v2 := Vector3(next.x - curr.x, 0.0, next.z - curr.z)
		if v1.length_squared() < 0.0001 or v2.length_squared() < 0.0001:
			curvatures.append(0.0)
		else:
			v1 = v1.normalized()
			v2 = v2.normalized()
			var seg_l: float = maxf(horz_len * 0.5, 0.001)
			curvatures.append((v1.x * v2.z - v1.z * v2.x) / seg_l)

func sample_at_s(s: float) -> Dictionary:
	var sw: float = clampf(s, 0.0, total_length) if is_rally_stage else fposmod(s, total_length)
	var max_i: float = float(sample_n - 1) if is_rally_stage else float(sample_n)
	var fidx: float = (sw / total_length) * max_i
	var i0: int = clampi(int(floorf(fidx)), 0, sample_n - 1) if is_rally_stage else (int(floorf(fidx)) % sample_n)
	var i1: int = mini(i0 + 1, sample_n - 1) if is_rally_stage else ((i0 + 1) % sample_n)
	var u: float = fidx - floorf(fidx)
	var p: Vector3 = points[i0].lerp(points[i1], u)
	var t: Vector3 = tangents[i0].lerp(tangents[i1], u).normalized()
	var n: Vector3 = Vector3(-t.z, 0.0, t.x)
	var c: float = lerpf(curvatures[i0], curvatures[i1], u)
	var slp: float = lerpf(slopes[i0], slopes[i1], u)
	return { "pos": p, "tan": t, "normal": n, "curvature": c, "slope": slp, "vcurv": lerpf(vcurvs[i0], vcurvs[i1], u), "hw": lerpf(half_w[i0], half_w[i1], u) }

## Height of the open ground beside the shoulder relative to the road: gentle edge, then a ditch.
static func verge(beyond: float) -> float:
	return -0.30 * smoothstep(0.0, 3.0, beyond) - 1.5 * smoothstep(6.6, 8.6, beyond) * (1.0 - smoothstep(9.0, 11.5, beyond))

func _checkpoint_fracs() -> Array[float]:
	if not is_rally_stage:
		return []
	if str(spec["kind"]) == "test":
		return []
	if not is_endurance_stage:
		return [0.16, 0.32, 0.48, 0.64, 0.78, 0.90]
	var out: Array[float] = []
	var spacing: float = float(ENDURANCE_DIFFICULTIES[endurance_difficulty]["cp_spacing"])
	var s: float = spacing
	while s < total_length - 85.0:
		out.append(s / maxf(total_length, 1.0))
		s += spacing
	return out

## Distance along the road; on a circuit the short way round.
func _gap(a: float, b: float) -> float:
	return absf(a - b) if is_rally_stage else _lap_dist(a, b)

## Narrow and wide stretches, and stretches without guard rail. Start, finish, gates, fords, jumps and junctions keep
## the normal width. Always the same for the same track.
func _plan_widths() -> void:
	open_parts.clear()
	narrows.clear()
	var ds: float = total_length / float(sample_n)
	var level: int = { "LEICHT": 0, "MITTEL": 1, "SCHWER": 2, "EXPERTE": 3 }.get(str(spec.get("difficulty", "")), mini(endurance_difficulty, 3))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("width%s%d%d" % [spec["id"], endurance_seed, endurance_difficulty])
	var fixed: Array[Vector2] = [Vector2(0.0, 50.0), Vector2(total_length, 42.0)] # position, reach
	for f: float in _checkpoint_fracs():
		fixed.append(Vector2(f * total_length, 9.0))
	for rd: Dictionary in _river_defs:
		fixed.append(Vector2(float(rd["s"]), 40.0))
	_find_villages()
	for p: Dictionary in passages:
		fixed.append(Vector2(float(p["s"]), float(p["half"]) + 16.0))
	for d: float in ditches:
		fixed.append(Vector2(d, 14.0))
	for b: Dictionary in blocks:
		fixed.append(Vector2(float(b["s"]), 26.0))
	for c: float in crests:
		fixed.append(Vector2(c, 16.0))
	if not is_rally_stage:
		for b: Array in spec["bumps"]:
			fixed.append(Vector2(float(b[0]) * total_length, 18.0))
		for j: float in [joker_from, joker_to]:
			fixed.append(Vector2(j, 62.0))
	# Room beside the road: other parts of the track, rivers and banked bends need the guard rail
	var room_l: PackedByteArray = []
	var room_r: PackedByteArray = []
	room_l.resize(sample_n)
	room_r.resize(sample_n)
	var sharpest: float = [0.020, 0.034, 0.060, 0.060][level]
	for i in range(sample_n):
		var s: float = cum_len[i]
		var free: bool = banks[i] == 0.0 and not fixed.any(func(v: Vector2) -> bool: return _gap(v.x, s) < v.y)
		for side: float in [-1.0, 1.0]:
			var ok: bool = free and side * curvatures[i] < 0.016 and absf(curvatures[i]) < sharpest
			if ok:
				var p: Vector3 = points[i] + normals[i] * side * 27.0
				ok = float(_closest_track_dist_y(p.x, p.z)["d"]) > 25.0
				for rd: Dictionary in _river_defs:
					ok = ok and absf(p.z - _river_center_z(rd, p.x)) > 32.0
			(room_l if side < 0.0 else room_r)[i] = int(ok)

	# 1. Widths
	var want: PackedFloat32Array = []
	want.resize(sample_n)
	want.fill(ROAD_HALF_WIDTH)
	var on_square: bool = str(spec["kind"]) == "test" # only its start is wider
	var at: float = 50.0 if not on_square else total_length
	var last := 0
	while at < total_length - 50.0:
		var run: float = rng.randf_range(42.0, 88.0)
		var kind: int = [0, -1, 1, -1, 1][rng.randi() % 5]
		if kind == last:
			kind = -kind if kind != 0 else (1 if rng.randf() < 0.5 else -1)
		last = kind
		var tight: float = [5.5, 5.1, 4.7, 4.5][level] if is_rally_stage else 5.5
		var w: float = ROAD_HALF_WIDTH if kind == 0 else (tight + rng.randf_range(0.0, 0.5) if kind < 0 else rng.randf_range(8.2, 9.8))
		for i in range(int(at / ds), mini(int((at + run) / ds), sample_n)):
			want[i] = w
		at += run
	for i in range(sample_n):
		if fixed.any(func(v: Vector2) -> bool: return _gap(v.x, cum_len[i]) < v.y + 11.0):
			want[i] = ROAD_HALF_WIDTH
		elif want[i] > ROAD_HALF_WIDTH:
			want[i] = clampf(0.44 / maxf(absf(curvatures[i]), 0.001), ROAD_HALF_WIDTH, want[i])
			for side: float in [-1.0, 1.0]:
				var p: Vector3 = points[i] + normals[i] * side * 19.0
				if float(_closest_track_dist_y(p.x, p.z)["d"]) < 18.6:
					want[i] = ROAD_HALF_WIDTH
	# Circuits and the easier stages do not get narrower in the middle of a sharp bend
	if not is_rally_stage or level < 2:
		var reach: int = int(20.0 / ds)
		for i in range(sample_n):
			if absf(curvatures[i]) > 0.042:
				for k in range(i - reach, i + reach + 1):
					var at_k: int = clampi(k, 0, sample_n - 1) if is_rally_stage else posmod(k, sample_n)
					want[at_k] = maxf(want[at_k], ROAD_HALF_WIDTH)
	if on_square:
		for i in range(int(44.0 / ds), int((TestGround.GATE_AT + 14.0) / ds)):
			want[i] = TestGround.LANES_HALF
	var beside: PackedFloat32Array = []
	beside.resize(sample_n)
	beside.fill(SHOULDER)
	for p: Dictionary in passages:
		for i in range(sample_n):
			if absf(cum_len[i] - float(p["s"])) < float(p["half"]) + 5.0:
				want[i] = [5.5, 5.2, 4.9, 4.7][level]
				beside[i] = 1.25
	shoulder_w = _soften(_soften(beside, 6.0), 4.0)
	half_w = _soften(_soften(want, 7.0), 5.0)
	var i0 := -1
	for i in range(sample_n):
		var tight_here: bool = half_w[i] < 5.9
		if tight_here and i0 < 0:
			i0 = i
		elif not tight_here and i0 >= 0:
			if cum_len[i] - cum_len[i0] > 20.0 and not in_passage((cum_len[i0] + cum_len[i]) * 0.5, 0.0):
				narrows.append(Vector2(cum_len[i0], cum_len[i]))
			i0 = -1

	# 2. Stretches without guard rail, the longest free ones first
	var runs: Array[Dictionary] = []
	for side: float in [-1.0, 1.0]:
		var room: PackedByteArray = room_l if side < 0.0 else room_r
		var k := 1
		while k < sample_n - 1:
			var k0: int = k
			while k < sample_n - 1 and room[k] == 1 and cum_len[k] - cum_len[k0] < 105.0:
				k += 1
			if cum_len[k] - cum_len[k0] > 42.0:
				runs.append({ "side": side, "a": k0, "b": k - 1, "rank": cum_len[k] - cum_len[k0] + rng.randf_range(0.0, 60.0) })
				k += int(14.0 / ds) # a piece of guard rail before the next one
			k += 1
	runs.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["rank"] > q["rank"])
	var budget: float = total_length * float([0.22, 0.30, 0.38, 0.44][level])
	for run: Dictionary in runs:
		if budget <= 0.0:
			break
		budget -= cum_len[run["b"]] - cum_len[run["a"]]
		open_parts.append(run)
		var target: PackedFloat32Array = open_l if run["side"] < 0.0 else open_r
		for i in range(run["a"], run["b"] + 1):
			target[i] = smoothstep(0.0, 15.0, minf(cum_len[i] - cum_len[run["a"]], cum_len[run["b"]] - cum_len[i]))

func _soften(src: PackedFloat32Array, reach: float) -> PackedFloat32Array:
	var k: int = maxi(int(roundf(reach / (total_length / float(sample_n)))), 1)
	var out: PackedFloat32Array = []
	out.resize(sample_n)
	for i in range(sample_n):
		var sum := 0.0
		for j in range(i - k, i + k + 1):
			sum += src[clampi(j, 0, sample_n - 1) if is_rally_stage else posmod(j, sample_n)]
		out[i] = sum / float(2 * k + 1)
	return out

func open_at(i: int, side: float) -> float:
	return open_l[i] if side < 0.0 else open_r[i]

## Guard rail, or where the ditch begins: distance from the center line.
func barrier_at(i: int, side: float) -> float:
	return half_w[i] + shoulder_w[i] + RUN_OFF * open_at(i, side)

## True close to a stretch without guard rail.
func is_open_near(s: float, side: float, reach: float) -> bool:
	return open_parts.any(func(o: Dictionary) -> bool: return float(o["side"]) == signf(side) and s > cum_len[o["a"]] - reach and s < cum_len[o["b"]] + reach)

## Closest road position; on a circuit that may be the joker road. Its s is mapped into the lap, so positions stay
## comparable; "js" is then the real distance on the joker road.
func query_closest(world_pos: Vector3) -> Dictionary:
	var q := _query_line(world_pos)
	if joker == null or joker._bounds.grow(12.0).has_point(Vector2(world_pos.x, world_pos.z)) == false:
		return q
	var jq := joker._query_line(world_pos)
	var js: float = float(jq["s"])
	if float(jq["d2"]) >= float(q["d2"]) or js < 0.5 or js > joker.total_length - 0.5:
		return q
	jq["js"] = js
	jq["main_d2"] = q["d2"]
	jq["s"] = lerpf(joker_from, joker_to, js / joker.total_length)
	return jq

## What the car stands on. In open country the slopes follow the way it moves, see DuneTrack.
func query_ground(world_pos: Vector3, _velocity: Vector3, _forward: Vector3) -> Dictionary:
	return query_closest(world_pos)

func _query_line(world_pos: Vector3) -> Dictionary:
	var px: float = world_pos.x
	var pz: float = world_pos.z
	var best_i := 0
	var best_d2 := INF
	var chunk_n: int = _chunk_min.size()
	var hint: int = _chunk_hint
	for k in range(chunk_n):
		var c: int = (hint + k) % chunk_n
		if _chunk_dist2(c, px, pz) >= best_d2:
			continue
		for i in range(c * CHUNK_SIZE, mini((c + 1) * CHUNK_SIZE, sample_n)):
			var pt: Vector3 = points[i]
			var dx: float = px - pt.x
			var dz: float = pz - pt.z
			var d2: float = dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_i = i
				_chunk_hint = c
	var prev_i: int = maxi(best_i - 1, 0) if is_rally_stage else ((best_i - 1 + sample_n) % sample_n)
	var next_i: int = mini(best_i + 1, sample_n - 1) if is_rally_stage else ((best_i + 1) % sample_n)
	var seg_a: Vector3 = points[best_i]
	var seg_b: Vector3 = points[next_i]
	var avx: float = seg_b.x - seg_a.x
	var avz: float = seg_b.z - seg_a.z
	var t_next: float = clampf(((px - seg_a.x) * avx + (pz - seg_a.z) * avz) / maxf(avx * avx + avz * avz, 0.001), 0.0, 1.0)
	var c_next: Vector3 = seg_a.lerp(seg_b, t_next)
	var d_next: float = (px - c_next.x) * (px - c_next.x) + (pz - c_next.z) * (pz - c_next.z)

	var seg_p: Vector3 = points[prev_i]
	var pvx: float = seg_a.x - seg_p.x
	var pvz: float = seg_a.z - seg_p.z
	var t_prev: float = clampf(((px - seg_p.x) * pvx + (pz - seg_p.z) * pvz) / maxf(pvx * pvx + pvz * pvz, 0.001), 0.0, 1.0)
	var c_prev: Vector3 = seg_p.lerp(seg_a, t_prev)
	var d_prev: float = (px - c_prev.x) * (px - c_prev.x) + (pz - c_prev.z) * (pz - c_prev.z)

	var seg_len: float = total_length / (float(sample_n - 1) if is_rally_stage else float(sample_n))
	var s_val: float
	var c_pos: Vector3
	var tang: Vector3
	var slp: float
	var vcv: float
	var bank: float
	var ia: int = best_i
	var ib: int = next_i
	var along: float = t_next
	if d_prev < d_next and prev_i != best_i:
		s_val = (float(prev_i) + t_prev) * seg_len
		c_pos = c_prev
		tang = tangents[prev_i].lerp(tangents[best_i], t_prev).normalized()
		slp = lerpf(slopes[prev_i], slopes[best_i], t_prev)
		vcv = lerpf(vcurvs[prev_i], vcurvs[best_i], t_prev)
		bank = lerpf(banks[prev_i], banks[best_i], t_prev)
		ia = prev_i
		ib = best_i
		along = t_prev
	else:
		s_val = (float(best_i) + t_next) * seg_len
		c_pos = c_next
		tang = tangents[best_i].lerp(tangents[next_i], t_next).normalized()
		slp = lerpf(slopes[best_i], slopes[next_i], t_next)
		vcv = lerpf(vcurvs[best_i], vcurvs[next_i], t_next)
		bank = lerpf(banks[best_i], banks[next_i], t_next)
	if not is_rally_stage:
		s_val = fposmod(s_val, total_length)
	else:
		s_val = clampf(s_val, 0.0, total_length)
	var n: Vector3 = Vector3(-tang.z, 0.0, tang.x)
	var signed_lat: float = (px - c_pos.x) * n.x + (pz - c_pos.z) * n.z
	c_pos.y += bank * clampf(signed_lat, -WALL_HALF_WIDTH, WALL_HALF_WIDTH) # road height right below the car
	var hw: float = lerpf(half_w[ia], half_w[ib], along)
	var beside: float = lerpf(shoulder_w[ia], shoulder_w[ib], along)
	var sides: PackedFloat32Array = open_l if signed_lat < 0.0 else open_r
	var open: float = lerpf(sides[ia], sides[ib], along)
	if open > 0.0:
		c_pos.y += verge(absf(signed_lat) - hw - SHOULDER)
	return {
		"s": s_val, "pos": c_pos, "tan": tang, "normal": n, "d2": minf(d_prev, d_next), "bank": bank,
		"lateral": signed_lat, "dist": absf(signed_lat), "slope": slp, "vcurv": vcv,
		"hw": hw, "open": open, "barrier": hw + beside + RUN_OFF * open,
	}

## Returns the surface ID at a world position, see SurfaceCatalog (4 = puddle, 5 = stream)
func query_surface_at(world_pos: Vector3, q: Dictionary) -> int:
	var s: float = float(q["s"])
	var lat_dist: float = absf(float(q["lateral"])) - float(q["hw"]) + ROAD_HALF_WIDTH # as if the road had its normal width
	# Streams take highest priority — match the EXACT visible East-West meandering river sheet!
	for rd: Dictionary in _river_defs:
		if rd.has("bridge"):
			continue
		var rcz: float = _river_center_z(rd, world_pos.x)
		if absf(world_pos.z - rcz) <= float(rd["half_w"]) - 0.45 and absf(s - float(rd["s"])) <= 28.0 and lat_dist <= WALL_HALF_WIDTH + 0.5:
			return 5 # BACH
	for pd: Dictionary in puddles:
		if _is_in_puddle(pd, world_pos):
			return 4 # PFÜTZE
	for pt: Dictionary in patches:
		if _is_in_puddle(pt, world_pos):
			return int(pt["surface"])
	if q.has("js"):
		if lat_dist <= ROAD_HALF_WIDTH:
			return joker.road_surface_at(float(q["js"]))
	else:
		for ds: float in ditches:
			if absf(s - ds) < DITCH_HALF - 0.4:
				return 5
		if lat_dist <= ROAD_HALF_WIDTH:
			return road_surface_at(s)
	# Asymmetrical organic shoulder zone matching the world-space shader identically!
	var wx: float = world_pos.x
	var wz: float = world_pos.z
	var zone_val: float = sin(wx * 0.048 + wz * 0.036) * 0.65 + cos(wx * 0.082 - wz * 0.071) * 0.45
	var bias: float = clampf((lat_dist - 6.6) / 4.2, 0.0, 1.0) * 0.35
	var v: float = zone_val + bias
	var zones: Array = BIOME_GROUND[spec["biome"]]["shoulder"]
	if lat_dist > WALL_HALF_WIDTH:
		return int(zones[2])
	return int(zones[0 if v < -0.18 else (1 if v < 0.42 else 2)])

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

func _generate_endurance_control_points() -> Array[Vector3]:
	var cfg: Dictionary = ENDURANCE_DIFFICULTIES[endurance_difficulty]
	var rng := RandomNumberGenerator.new()
	rng.seed = endurance_seed * 97 + endurance_difficulty * 131 + 17
	var seg_count: int = int(cfg["segments"])
	var z_min: float = float(cfg["z_min"])
	var z_max: float = float(cfg["z_max"])
	var x_amp: float = float(cfg["x_amp"])
	var y_max: float = float(cfg["y_max"])

	var pts: Array[Vector3] = []
	var cur_x: float = rng.randf_range(-6.0, 6.0)
	var cur_z: float = 84.0
	var side_sign: float = 1.0 if rng.randf() < 0.5 else -1.0

	# Clean straight launch grid & approach
	pts.append(Vector3(cur_x, 0.0, cur_z))
	cur_z -= 42.0
	pts.append(Vector3(cur_x, 0.0, cur_z))

	for i in range(2, seg_count):
		var dz: float = rng.randf_range(z_min, z_max)
		cur_z -= dz
		var is_finish: bool = (i >= seg_count - 1)
		if is_finish:
			cur_x = lerpf(cur_x, 0.0, 0.45)
		else:
			# Alternate gently left/right for sweeping flowing rally rhythm (zero self-intersections!)
			if i % 2 == 0 or rng.randf() < 0.35:
				side_sign = -side_sign
			var target_x: float = side_sign * rng.randf_range(x_amp * 0.42, x_amp)
			# Clamp max lateral swing relative to dz so walls/curbs never fold sharply
			var max_dx: float = dz * (1.05 if endurance_difficulty == 0 else (1.22 if endurance_difficulty == 1 else 1.38))
			cur_x = clampf(cur_x + clampf(target_x - cur_x, -max_dx, max_dx), -x_amp, x_amp)
			rng.randf() # keeps the course of older seeds
		pts.append(Vector3(cur_x, 0.0, cur_z))

	# River crossings first: evenly spread, where the road runs mostly North-South (clean ford angles)
	var along: Array[float] = [0.0]
	for i in range(1, pts.size()):
		along.append(along[-1] + pts[i].distance_to(pts[i - 1]))
	var target_streams: int = int(cfg["streams"]) if str(spec["biome"]) != "wueste" else 0
	var fords: Array[int] = []
	_endurance_stream_fracs.clear()
	for k in range(target_streams):
		var want: float = (float(k) + 1.0) / (float(target_streams) + 1.0)
		var best := -1
		var best_cost := INF
		for i in range(4, pts.size() - 3):
			var d_v: Vector3 = pts[i + 1] - pts[i - 1]
			var cost: float = absf(along[i] / along[-1] - want) + maxf(absf(d_v.x) / maxf(absf(d_v.z), 0.001) - 0.5, 0.0) * 0.4
			if cost < best_cost:
				best_cost = cost
				best = i
		fords.append(best)
		_endurance_stream_fracs.append(along[best] / along[-1])

	# Heights: the fords are the valley floors, hills of varying height rise between them
	var rise := true
	var i_y := 1
	while i_y < pts.size():
		var target: float = y_max * (rng.randf_range(0.55, 1.0) if rise else rng.randf_range(0.10, 0.35))
		var steps: int = rng.randi_range(2, 3)
		var from_y: float = pts[i_y - 1].y
		for st in range(steps):
			if i_y < pts.size():
				pts[i_y].y = lerpf(from_y, target, float(st + 1) / float(steps))
				i_y += 1
		rise = not rise
	for fi: int in fords:
		pts[fi].y = rng.randf_range(0.0, 0.08) * y_max
		for side: int in [-1, 1]:
			pts[fi + side].y = maxf(pts[fi + side].y, pts[fi].y + 2.0)

	return pts

## Final height profile: fords at the lowest point of their valley, flat start & finish, limited steepness, crests.
func _prepare_stage_rivers() -> void:
	_river_defs.clear()
	passages.clear()
	crests.clear()
	ditches.clear()
	blocks.clear()
	if _main != null:
		pass # follows the main road
	elif not is_rally_stage:
		_shape_circuit()
	else:
		var fords: Array[int] = []
		var level: Array[bool] = []
		level.resize(sample_n)
		level.fill(false)
		for sf in (_endurance_stream_fracs if is_endurance_stage else spec["streams"]):
			var fi: int = _find_ford(float(sf))
			fords.append(fi)
			# The water is level, so the road is too, as far as the river touches it (longer on diagonal fords)
			var sin_a: float = maxf(absf(tangents[fi].z), 0.5)
			_flatten(fi, 7.0 / sin_a + WALL_HALF_WIDTH * sqrt(1.0 - sin_a * sin_a) / sin_a, level)
		var bridged: Dictionary = {} # sample -> "river" or "lane" below
		for b: Array in spec.get("bridges", []):
			var fi: int = _find_bridge(float(b[0]), fords)
			if fi >= 0:
				fords.append(fi)
				bridged[fi] = "lane" if str(spec["biome"]) == "wueste" else str(b[1]) # no rivers in the desert
				_flatten(fi, 15.0, level)
		_flatten(0, 11.0, level)
		_flatten(sample_n - 1, 9.0, level)
		_limit_slopes(float(spec["max_slope"]), level)
		_add_crests(fords)
		_dig_ditches(spec.get("ditches", []))
		for fi: int in bridged:
			var sin_a: float = maxf(absf(tangents[fi].z), 0.5)
			var half: float = (3.2 if bridged[fi] == "lane" else 4.4) + 2.6
			_river_defs.append({
				"s": cum_len[fi], "pos": points[fi], "tan": tangents[fi], "normal": normals[fi], "river_z": points[fi].z, "phase_x": points[fi].x,
				"river_y": points[fi].y - BRIDGE_DROP, "half_w": half - 2.6, "flow": 1.0 if fi % 2 == 0 else -1.0, "bridge": bridged[fi],
			})
			passages.append({ "kind": "bridge", "s": cum_len[fi], "half": half / sin_a + 1.0 })
		for fi: int in fords:
			if bridged.has(fi):
				continue
			var pos: Vector3 = points[fi]
			_river_defs.append({
				"s": cum_len[fi],
				"pos": pos,
				"tan": tangents[fi],
				"normal": normals[fi],
				"river_z": pos.z,
				"phase_x": pos.x,
				"river_y": pos.y + ROAD_Y + 0.046,
				"half_w": 4.4,
				"flow": 1.0 if fi % 2 == 0 else -1.0, # +1 flows East, -1 West
			})
	_update_slopes()
	_far_heights.clear()
	for i in range(0, sample_n, maxi(9, sample_n / 50)):
		_far_heights.append(points[i])
	_update_envelope()

const DITCH_HALF := 3.2

func _lap_dist(a: float, b: float) -> float:
	return absf(wrapf(a - b, -total_length * 0.5, total_length * 0.5))

## Jumps, waves, banked bends and water ditches of a circuit. All of them are part of the road height itself,
## so cars, wheels, shadows and walls follow them without special cases.
func _shape_circuit() -> void:
	# Level where the joker road leaves and joins, otherwise one road would stick out of the other
	for key: String in ["from", "to"]:
		var at: float = float(spec["joker"][key]) * total_length
		var y: float = points[int(at / total_length * sample_n) % sample_n].y
		for i in range(sample_n):
			points[i].y = lerpf(y, points[i].y, smoothstep(26.0, 52.0, _lap_dist(cum_len[i], at)))
	for b: Array in spec["bumps"]:
		for i in range(sample_n):
			var d: float = _lap_dist(cum_len[i], float(b[0]) * total_length)
			if d < float(b[2]):
				points[i].y += float(b[1]) * (0.5 + 0.5 * cos(PI * d / float(b[2])))
	_dig_ditches(spec["ditch"])
	for b: Array in spec["bank"]:
		for i in range(sample_n):
			var f: float = cum_len[i] / total_length
			var w: float = smoothstep(float(b[0]), float(b[0]) + 0.045, f) * (1.0 - smoothstep(float(b[1]) - 0.045, float(b[1]), f))
			banks[i] = -signf(curvatures[i]) * float(b[2]) * w # outside higher
			points[i].y += float(b[2]) * WALL_HALF_WIDTH * 0.5 * w
	for b: Array in spec["blocks"]:
		blocks.append({ "s": float(b[0]) * total_length, "side": float(b[1]) })

func _update_envelope() -> void:
	var n: int = int(_bounds.size.y / 12.0) + 2
	var lo: PackedFloat32Array = []
	var hi: PackedFloat32Array = []
	lo.resize(n)
	hi.resize(n)
	lo.fill(INF)
	hi.fill(-INF)
	var all: Array[Vector3] = points.duplicate()
	for e: StageEnd in ends:
		all.append_array(e.outline())
	for p: Vector3 in all:
		var k: int = int((p.z - _bounds.position.y) / 12.0)
		for j in range(maxi(k - 2, 0), mini(k + 3, n)):
			lo[j] = minf(lo[j], p.x)
			hi[j] = maxf(hi[j], p.x)
	_env_lo = lo
	_env_hi = hi

## How far a point lies outside the road corridor: x = to the west, y = to the east (negative inside).
func _outside(x: float, z: float) -> Vector2:
	var f: float = clampf((z - _bounds.position.y) / 12.0 - 0.5, 0.0, float(_env_lo.size() - 1))
	var i: int = int(f)
	var j: int = mini(i + 1, _env_lo.size() - 1)
	return Vector2(lerpf(_env_lo[i], _env_lo[j], f - i) - x, x - lerpf(_env_hi[i], _env_hi[j], f - i))

## Lowest nearby spot that the river can cross at a clean angle without touching another part of the road.
func _find_ford(frac: float) -> int:
	var mid: int = int(roundf(frac * (sample_n - 1)))
	var ds: float = total_length / float(sample_n - 1)
	var reach: int = int(45.0 / ds)
	var best: int = mid
	var best_cost := INF
	for i in range(maxi(mid - reach, 8), mini(mid + reach, sample_n - 9) + 1):
		var cost: float = points[i].y + maxf(0.78 - absf(tangents[i].z), 0.0) * 45.0
		var rd := { "river_z": points[i].z, "phase_x": points[i].x }
		for j in range(sample_n):
			if absf(j - i) * ds > 36.0:
				var gap: float = absf(points[j].z - _river_center_z(rd, points[j].x))
				if gap < 18.0:
					cost += (18.0 - gap) * 1.5
		if cost < best_cost:
			best_cost = cost
			best = i
	return best

const BRIDGE_DROP := 3.0 # m from the road down to the water or lane below

## Straight spot with nothing else in the way of the valley below. -1: none.
func _find_bridge(frac: float, taken: Array[int]) -> int:
	var ds: float = total_length / float(sample_n - 1)
	var mid: int = int(roundf(frac * (sample_n - 1)))
	var best := -1
	var best_cost := 9.0
	for i in range(maxi(mid - int(80.0 / ds), int(70.0 / ds)), mini(mid + int(80.0 / ds), sample_n - 1 - int(70.0 / ds)) + 1):
		if absf(tangents[i].z) < 0.6 or taken.any(func(f: int) -> bool: return absf(cum_len[f] - cum_len[i]) < 90.0):
			continue
		if _checkpoint_fracs().any(func(f: float) -> bool: return absf(f * total_length - cum_len[i]) < 26.0):
			continue
		var cost: float = absf(cum_len[i] - cum_len[clampi(mid, 0, sample_n - 1)]) * 0.02 + (1.0 - absf(tangents[i].z)) * 2.0
		for k in range(-int(18.0 / ds), int(18.0 / ds) + 1):
			cost += maxf(absf(curvatures[i + k]) - 0.012, 0.0) * 30.0
		var rd := { "river_z": points[i].z, "phase_x": points[i].x }
		for j in range(0, sample_n, 2):
			if absf(cum_len[j] - cum_len[i]) > 40.0 and absf(points[j].z - _river_center_z(rd, points[j].x)) < 24.0:
				cost = INF
				break
		if cost < best_cost:
			best_cost = cost
			best = i
	return best

## Villages need a fairly straight, gentle stretch with room on both sides.
func _find_villages() -> void:
	var ds: float = total_length / float(sample_n - 1)
	for frac: float in spec.get("villages", []):
		var best := {}
		var best_cost := INF
		for half: float in [30.0, 23.0, 17.0]:
			var s: float = maxf(frac * total_length - 90.0, half + 62.0)
			while s < minf(frac * total_length + 90.0, total_length - half - 58.0):
				var at: float = s
				s += 4.0
				if crests.any(func(c: float) -> bool: return absf(c - at) < half + 24.0) or _river_defs.any(func(rd: Dictionary) -> bool: return absf(float(rd["s"]) - at) < half + 44.0) \
						or passages.any(func(p: Dictionary) -> bool: return absf(float(p["s"]) - at) < half + 70.0) or _checkpoint_fracs().any(func(f: float) -> bool: return absf(f * total_length - at) < half + 9.0):
					continue
				var cost: float = absf(at - frac * total_length) * 0.004
				var free := true
				for i in range(int((at - half - 4.0) / ds), int((at + half + 4.0) / ds) + 1):
					cost = maxf(cost, absf(curvatures[i]) * 60.0 + absf(slopes[i]) * 6.0)
					free = free and absf(curvatures[i]) < 0.030 and absf(slopes[i]) < 0.16
					for side: float in [-1.0, 1.0]:
						var p: Vector3 = points[i] + normals[i] * side * 20.0
						free = free and sqrt(_line_closest(p.x, p.z).x) > 19.0
					if not free:
						break
				if free and cost < best_cost:
					best_cost = cost
					best = { "kind": "village", "s": at, "half": half }
			if not best.is_empty():
				passages.append(best)
				break

func in_passage(s: float, reach: float) -> bool:
	return passages.any(func(p: Dictionary) -> bool: return absf(float(p["s"]) - s) < float(p["half"]) + reach)

func _flatten(center: int, half_s: float, level: Array[bool]) -> void:
	var y: float = points[center].y
	for i in range(sample_n):
		if absf(cum_len[i] - cum_len[center]) <= half_s:
			y = minf(y, points[i].y)
	for i in range(sample_n):
		if absf(cum_len[i] - cum_len[center]) <= half_s:
			points[i].y = y
			level[i] = true

## Lowers hills until no climb is steeper than allowed, then rounds the edges.
func _dig_ditches(shares: Array) -> void:
	for d: float in shares:
		ditches.append(d * total_length)
		for i in range(sample_n):
			var gap: float = _gap(cum_len[i], ditches[-1])
			if gap < 6.0:
				points[i].y -= 0.45 * (0.5 + 0.5 * cos(PI * gap / 6.0))

func _limit_slopes(max_slope: float, level: Array[bool]) -> void:
	# First down to the level parts, then up again where a level part is higher than its surroundings
	for raise: bool in [false, true]:
		for dir: int in [1, -1]:
			var i: int = 1 if dir == 1 else sample_n - 2
			while i >= 0 and i < sample_n:
				var run: float = Vector2(points[i].x - points[i - dir].x, points[i].z - points[i - dir].z).length() * max_slope
				if not level[i]:
					points[i].y = maxf(points[i].y, points[i - dir].y - run) if raise else minf(points[i].y, points[i - dir].y + run)
				i += dir
	for _pass in range(14):
		var ys: PackedFloat32Array = []
		ys.resize(sample_n)
		for i in range(sample_n):
			ys[i] = points[i].y if level[i] else points[i].y * 0.5 + (points[i - 1].y + points[i + 1].y) * 0.25
		for i in range(sample_n):
			points[i].y = ys[i]

## Short crests on straight sections: cars get light there, fast ones take off.
func _add_crests(fords: Array[int]) -> void:
	var ds: float = total_length / float(sample_n - 1)
	var wanted: Array = []
	if is_endurance_stage:
		var n: int = int(ENDURANCE_DIFFICULTIES[endurance_difficulty]["crests"])
		for k in range(n):
			wanted.append([(float(k) + 0.9) / (float(n) + 0.8), 1.6])
	else:
		wanted = spec["crests"]
	for w: Array in wanted:
		var mid: int = int(float(w[0]) * (sample_n - 1))
		var best := -1
		var best_cost := INF
		for i in range(maxi(mid - int(40.0 / ds), 12), mini(mid + int(40.0 / ds), sample_n - 13)):
			var free := true
			for fi: int in fords:
				if absf(i - fi) * ds < 60.0:
					free = false
			if not free:
				continue
			# Straight from a bit before to well after the crest, so the landing is not inside a corner
			var cost := 0.0
			for j in range(-int(12.0 / ds), int(26.0 / ds) + 1):
				cost = maxf(cost, absf(curvatures[clampi(i + j, 0, sample_n - 1)]))
			if cost > 0.05:
				continue
			cost += absf(points[i + 2].y - points[i - 2].y) / (ds * 4.0) * 0.12 # rather on top of a hill than on its side
			if cost < best_cost:
				best_cost = cost
				best = i
		if best < 0:
			continue
		var half: float = maxf(13.0, ds * 3.0)
		var h: float = float(w[1]) * pow(half / 13.0, 2.0)
		for i in range(sample_n):
			var d: float = absf(cum_len[i] - cum_len[best])
			if d < half:
				points[i].y += h * (0.5 + 0.5 * cos(PI * d / half))
		crests.append(cum_len[best])

func _update_slopes() -> void:
	slopes.clear()
	vcurvs.clear()
	var last: int = sample_n - 1
	for i in range(sample_n):
		var d: Vector3 = points[mini(i + 1, last) if is_rally_stage else (i + 1) % sample_n] - points[maxi(i - 1, 0) if is_rally_stage else (i - 1 + sample_n) % sample_n]
		slopes.append(d.y / maxf(Vector2(d.x, d.z).length(), 0.001))
	var step: float = total_length / float(last if is_rally_stage else sample_n)
	for i in range(sample_n):
		var a: float = slopes[maxi(i - 1, 0) if is_rally_stage else (i - 1 + sample_n) % sample_n]
		var b: float = slopes[mini(i + 1, last) if is_rally_stage else (i + 1) % sample_n]
		vcurvs.append((b - a) / (2.0 * step))

## Water surface height: level at the ford, falling in flow direction away from the road.
func _river_level(rd: Dictionary, x: float) -> float:
	var dx: float = x - float(rd["phase_x"])
	return float(rd["river_y"]) - float(rd["flow"]) * signf(dx) * maxf(absf(dx) - 26.0, 0.0) * 0.045

func _river_center_z(rd: Dictionary, x: float) -> float:
	return float(rd["river_z"]) + sin((x - float(rd["phase_x"])) * 0.022) * 5.5

# Exact closest-segment projection; chunks that cannot beat the current best are skipped.
# x = squared distance, y = height, z = sample, w = side of the road
func _line_closest(x: float, z: float) -> Vector4:
	var best_d2 := INF
	var best_i := 0.0
	var best_side := 1.0
	var best_y := 0.0
	var seg_n: int = (sample_n - 1) if is_rally_stage else sample_n
	var chunk_n: int = _chunk_min.size()
	var hint: int = _chunk_hint
	for k in range(chunk_n):
		var c: int = (hint + k) % chunk_n
		if _chunk_dist2(c, x, z) >= best_d2:
			continue
		var first: int = c * CHUNK_SIZE
		var a: Vector3 = points[first]
		for i in range(first, mini(first + CHUNK_SIZE, seg_n)):
			var b: Vector3 = points[(i + 1) % sample_n]
			var vx: float = b.x - a.x
			var vz: float = b.z - a.z
			var t: float = clampf(((x - a.x) * vx + (z - a.z) * vz) / maxf(vx * vx + vz * vz, 0.0001), 0.0, 1.0)
			var dx: float = x - (a.x + vx * t)
			var dz: float = z - (a.z + vz * t)
			var d2: float = dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_y = lerpf(a.y, b.y, t)
				best_i = float(i) + t
				best_side = 1.0 if dz * vx - dx * vz >= 0.0 else -1.0
				_chunk_hint = c
			a = b
	return Vector4(best_d2, best_y, best_i, best_side)

func _closest_track_dist_y(x: float, z: float) -> Dictionary:
	var c := _line_closest(x, z)
	var line: TrackBuilder = self
	if joker != null:
		var j := joker._line_closest(x, z)
		if j.x < c.x:
			c = j
			line = joker
	var best_y: float = c.y
	var i0: int = int(c.z) % line.sample_n
	var i1: int = mini(i0 + 1, line.sample_n - 1) if is_rally_stage else (i0 + 1) % line.sample_n
	var u: float = c.z - floorf(c.z)
	# Measured as if the road had its normal width, so hills and everything on them keep clear of wide stretches
	var d: float = sqrt(c.x) - lerpf(line.half_w[i0] + line.shoulder_w[i0], line.half_w[i1] + line.shoulder_w[i1], u) + WALL_HALF_WIDTH
	var open: float = lerpf(line.open_at(i0, c.w), line.open_at(i1, c.w), u)
	for e: StageEnd in ends:
		var g: float = e.gap(x, z)
		if g < d:
			d = g
			best_y = e.origin.y
			open = 0.0
	# Away from the road the hill follows all nearby road sections, otherwise cliffs appear halfway between two of them
	var far_w: float = smoothstep(lerpf(13.5, 22.5, open), lerpf(44.0, 50.0, open), d)
	if far_w > 0.0 and not _far_heights.is_empty():
		best_y = lerpf(best_y, _far_height(x, z), far_w)
	return { "d": d, "y": best_y, "open": open, "clear": d - 10.0 * open }

## Average of all road heights weighted by distance. Too slow for every terrain vertex, so it is read from a coarse grid.
func _far_height(x: float, z: float) -> float:
	var origin: Vector2 = _bounds.position - Vector2(FAR_MARGIN, FAR_MARGIN)
	if _far_grid.is_empty():
		_far_nx = int((_bounds.size.x + FAR_MARGIN * 2.0) / FAR_CELL) + 2
		var rows: int = int((_bounds.size.y + FAR_MARGIN * 2.0) / FAR_CELL) + 2
		_far_grid.resize(_far_nx * rows)
		for k in range(_far_grid.size()):
			var gx: float = origin.x + float(k % _far_nx) * FAR_CELL
			var gz: float = origin.y + floorf(float(k) / _far_nx) * FAR_CELL
			var sum_y := 0.0
			var sum_w := 0.0
			for fp: Vector3 in _far_heights:
				var fx: float = gx - fp.x
				var fz: float = gz - fp.z
				var w: float = 1.0 / (fx * fx + fz * fz + 60.0)
				w *= w
				sum_y += fp.y * w
				sum_w += w
			_far_grid[k] = sum_y / sum_w
	var u: float = clampf((x - origin.x) / FAR_CELL, 0.0, float(_far_nx) - 1.01)
	var v: float = clampf((z - origin.y) / FAR_CELL, 0.0, float(_far_grid.size()) / _far_nx - 1.01)
	var a: int = int(v) * _far_nx + int(u)
	var fu: float = u - floorf(u)
	return lerpf(lerpf(_far_grid[a], _far_grid[a + 1], fu), lerpf(_far_grid[a + _far_nx], _far_grid[a + _far_nx + 1], fu), v - floorf(v))

func _min_dist_to_track(x: float, z: float) -> float:
	return float(_closest_track_dist_y(x, z)["clear"])

func terrain_height(x: float, z: float) -> float:
	var info := _closest_track_dist_y(x, z)
	return _ground_height(x, z, info)

## Visible ground. Where the guard rail is missing it reaches up to the shoulder, see _build_verges().
func _ground_height(x: float, z: float, info: Dictionary, sunk: bool = false) -> float:
	var d: float = info["d"]
	var base_y: float = info["y"]
	var open: float = info["open"]
	if open <= 0.0:
		return _terrain_height_from_info(x, z, d, base_y)
	var beside: float = base_y + verge(d - WALL_HALF_WIDTH) + _terrain_height_from_info(x, z, d, base_y, 22.5) - base_y + 2.2
	if sunk: # the coarse hills stay below the fine ground beside the road
		beside -= 2.2 * (1.0 - smoothstep(22.5, 27.0, d))
	return lerpf(_terrain_height_from_info(x, z, d, base_y), beside, open)

func _terrain_height_from_info(x: float, z: float, d: float, base_y: float, from: float = 13.5) -> float:
	if d <= from:
		for rd: Dictionary in _river_defs:
			var dz_b: float = absf(z - _river_center_z(rd, x)) if rd.has("bridge") else INF
			if dz_b < 42.0: # the valley goes on below the bridge
				return lerpf(base_y - 2.2, _river_level(rd, x) - 1.3, 1.0 - smoothstep(8.0, 42.0, dz_b))
		# Safely buried well underneath road, curbs & retaining walls!
		return base_y - 2.2
	var blend: float = smoothstep(from, from + 22.5, d)
	# Gentle harmonic rolling Scandinavian hills
	var n1: float = sin(x * 0.032 + 0.6) * cos(z * 0.038 - 0.3)
	var n2: float = sin((x * 0.055 - z * 0.042) + 1.4) * 0.52
	var n3: float = cos(x * 0.095 + z * 0.075) * 0.24
	var hills: float = maxf((n1 + n2 + n3) * 5.6 + 2.6, 0.0)
	var biome: String = spec["biome"]
	if not is_rally_stage:
		# Arena: low ground inside the circuit, a natural grandstand all around
		var gap := Vector2(maxf(_bounds.position.x - x, x - _bounds.end.x), maxf(_bounds.position.y - z, z - _bounds.end.y))
		var rim: float = smoothstep(16.0, 92.0, Vector2(maxf(gap.x, 0.0), maxf(gap.y, 0.0)).length()) * (ARENA_WALL + 7.0 * sin(x * 0.03) * cos(z * 0.035))
		return base_y - 2.2 + (hills * 0.55 + _terrace(rim, biome) + 2.0) * blend

	# Scenic canyon valley walls flanking West & East + mountain backdrop past Finish B
	var side := _outside(x, z)
	var out: float = maxf(side.x, side.y)
	var tall: float = 1.5 if biome == "schneenacht" or biome == "wueste" else 1.0
	var valley_wall: float = smoothstep(14.0, 80.0, out) * (18.0 + 7.0 * sin(z * 0.035)) * tall
	var end_z: float = _end_z() if str(spec["kind"]) != "test" else _bounds.position.y # its road does not end in the north
	var north_peak: float = (1.0 - smoothstep(end_z - 72.0, end_z - 8.0, z)) * (22.0 + 8.0 * cos(x * 0.045))
	var rise: float = hills + _terrace(valley_wall, biome) + north_peak + 2.0
	var drop := 0.0
	if spec.has("cliff"):
		# Mountain road: one side falls away into the valley, the other one climbs on
		var down: float = side.y if float(spec["cliff"]) > 0.0 else side.x
		# The road ends on the summit: nothing higher behind the finish, only the view
		rise = (rise - north_peak) * (1.0 + 0.9 * smoothstep(20.0, 90.0, -down))
		drop = maxf(smoothstep(8.0, 104.0, down), 1.0 - smoothstep(end_z - 108.0, end_z - 34.0, z))
	var h_out: float = base_y - 2.2 + rise * blend
	if spec.has("cliff"):
		h_out = lerpf(h_out, maxf(MountainView.FLOOR, base_y - 150.0) + hills, drop * blend)
	# Carve continuous river valley channels cleanly all the way across the map (zero hills blocking the river!)
	for rd: Dictionary in _river_defs:
		var rcz: float = _river_center_z(rd, x)
		var dz_r: float = absf(z - rcz)
		if dz_r < 42.0:
			var carve_t: float = 1.0 - smoothstep(8.0, 42.0, dz_r)
			# The banks rise through the water level, so the water ends at the ground and not in the air
			var bed_y: float = _river_level(rd, x) + lerpf(-1.3, 0.75, smoothstep(2.4, 6.6, dz_r))
			h_out = lerpf(h_out, bed_y, carve_t)
	return h_out

## How far north the last thing of a stage stands.
func _end_z() -> float:
	var z: float = points[sample_n - 1].z
	for e: StageEnd in ends:
		if e.dir.dot(tangents[sample_n - 1]) > 0.9:
			z = minf(z, minf(e.at(e.length + e.depth, -e.half).z, e.at(e.length + e.depth, e.half).z))
	return z

## Desert mountains rise in steps with flat tops, all others smoothly.
func _terrace(h: float, biome: String) -> float:
	if biome != "wueste":
		return h
	const STEP := 7.5
	var k: float = floorf(h / STEP)
	return (k + smoothstep(0.55, 0.95, h / STEP - k)) * STEP

func _build_rolling_terrain() -> void:
	var is_circuit: bool = not is_rally_stage
	var area := _bounds.grow(115.0)
	var g_prof: Dictionary = GraphicsSettings.get_profile()
	var t_scale: float = float(g_prof.get("terrain_scale", 1.0))
	var nx := clampi(int(area.size.x / 3.25 * t_scale), 48, 150)
	var nz := clampi(int(area.size.y / 4.3 * t_scale), 48, 330)
	var stride: int = nx + 1
	var grid_p: PackedVector3Array = []
	var grid_d: PackedFloat32Array = []
	grid_p.resize(stride * (nz + 1))
	grid_d.resize(stride * (nz + 1))
	# Every second vertex first; between four of them far off the road the average is good enough
	for pass_i in range(2):
		for j in range(nz + 1):
			var vz: float = area.position.y + area.size.y * float(j) / float(nz)
			for i in range(stride):
				var coarse: bool = i % 2 == 0 and j % 2 == 0
				if coarse != (pass_i == 0):
					continue
				var vx: float = area.position.x + area.size.x * float(i) / float(nx)
				if pass_i == 1:
					var i0: int = i - i % 2
					var j0: int = j - j % 2
					var i1: int = i + i % 2
					var j1: int = j + j % 2
					if i1 <= nx and j1 <= nz:
						var c00: int = j0 * stride + i0
						var c11: int = j1 * stride + i1
						if grid_d[c00] > 42.0 and grid_d[c11] > 42.0:
							var c10: int = j0 * stride + i1
							var c01: int = j1 * stride + i0
							grid_d[j * stride + i] = grid_d[c00]
							grid_p[j * stride + i] = Vector3(vx, (grid_p[c00].y + grid_p[c10].y + grid_p[c01].y + grid_p[c11].y) * 0.25, vz)
							continue
				var info_g := _closest_track_dist_y(vx, vz)
				var dg: float = float(info_g["d"])
				grid_d[j * stride + i] = dg
				grid_p[j * stride + i] = Vector3(vx, _ground_height(vx, vz, info_g, true), vz)
	var grid_n: PackedVector3Array = []
	grid_n.resize(grid_p.size())
	for j in range(nz + 1):
		for i in range(stride):
			var dx: Vector3 = grid_p[j * stride + mini(i + 1, nx)] - grid_p[j * stride + maxi(i - 1, 0)]
			var dz: Vector3 = grid_p[mini(j + 1, nz) * stride + i] - grid_p[maxi(j - 1, 0) * stride + i]
			grid_n[j * stride + i] = dz.cross(dx).normalized()

	# Slices from north to south, so that parts out of view are not drawn
	const SLICE := 48
	var slices: Array[ArrayMesh] = []
	for j0 in range(0, nz, SLICE):
		var j1: int = mini(j0 + SLICE, nz)
		var idx: PackedInt32Array = []
		for j in range(j0, j1):
			for i in range(nx):
				var a: int = j * stride + i
				var b: int = a + stride
				# Skip terrain quads completely inside the solid road+shoulder corridor (zero sand spikes!)
				var behind_end: bool = not is_circuit and ends.size() < 2 and ((grid_p[b] - points[0]).dot(tangents[0]) < 3.0 or (grid_p[a] - points[-1]).dot(tangents[-1]) > -3.0)
				if not behind_end and grid_d[a] < 10.6 and grid_d[a + 1] < 10.6 and grid_d[b] < 10.6 and grid_d[b + 1] < 10.6:
					continue
				var o: int = j0 * stride
				idx.append_array([a - o, a + 1 - o, b + 1 - o, a - o, b + 1 - o, b - o])
		if idx.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = grid_p.slice(j0 * stride, (j1 + 1) * stride)
		arrays[Mesh.ARRAY_NORMAL] = grid_n.slice(j0 * stride, (j1 + 1) * stride)
		arrays[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		slices.append(am)

	# Stylized Art of Rally golden-hour Nordic meadow / ochre moss / slate cliff shader!
	var terrain_shader := _shared_shader("""
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 meadow_olive : source_color = vec3(0.32, 0.40, 0.21);
uniform vec3 meadow_gold  : source_color = vec3(0.55, 0.47, 0.23);
uniform vec3 moss_deep    : source_color = vec3(0.20, 0.29, 0.17);
uniform vec3 ridge_rock   : source_color = vec3(0.42, 0.39, 0.34);
uniform vec3 snow_col     : source_color = vec3(0.80, 0.87, 0.95);
uniform vec2 tint_range = vec2(4.0, 16.0); // height where the grass turns golden
uniform float snow_line = 100000.0;
uniform float bare_line = 100000.0; // above this only rock and dry grass
uniform float snow_steep = 0.0;     // > 0: snow also sticks to steep faces
uniform float strata = 0.0;         // colored sandstone layers

varying vec3 wpos;
varying vec3 wnor;

// Integer noise: a sine based one rounds differently in neighbouring cells, which shows as hard edges on the ground
float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }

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

	vec3 col = mix(meadow_olive, meadow_gold, smoothstep(0.30, 0.72, n_macro));
	col = mix(col, moss_deep, smoothstep(0.58, 0.88, n_med) * 0.45);
	col *= 0.92 + n_fine * 0.16;

	// High sunlit golden grass tint on hilltops
	col = mix(col, meadow_gold * 1.08, smoothstep(tint_range.x, tint_range.y, wpos.y) * 0.38);
	col = mix(col, mix(meadow_gold * 0.9, ridge_rock, 0.35 + n_med * 0.5), smoothstep(bare_line - 18.0, bare_line + 22.0, wpos.y + n_med * 14.0) * 0.8);

	// Warm slate rock on steeper hillside faces
	float steep = 1.0 - clamp(wnor.y, 0.0, 1.0);
	vec3 rock = ridge_rock;
	float layer = sin(wpos.y * 1.15 + n_macro * 3.0) * 0.5 + 0.5;
	rock = mix(rock, mix(ridge_rock * vec3(1.55, 1.25, 1.05), ridge_rock * vec3(2.1, 1.9, 1.6), layer), strata);
	col = mix(col, rock, smoothstep(0.14, 0.34, steep));
	float snow = smoothstep(snow_line - 9.0, snow_line + 9.0, wpos.y + (n_med - 0.5) * 16.0) * (1.0 - smoothstep(0.34 + snow_steep, 0.60 + snow_steep, steep + (n_med - 0.5) * 0.15));
	col = mix(col, snow_col * (0.94 + n_fine * 0.08), snow);

	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.08;
}
""")
	var tmat := ShaderMaterial.new()
	tmat.shader = terrain_shader
	_terrain_mat = tmat
	_apply_terrain_colors()
	for am: ArrayMesh in slices:
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = tmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(g_prof.get("terrain_shadow", true)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_build_verges(tmat)

## Ground between the shoulder and the hills where the guard rail is missing, finer than the rest of the landscape.
func _build_verges(mat: Material) -> void:
	const ROWS: Array[float] = [-0.15, 1.5, 3.2, 5.0, 6.6, 7.6, 8.7, 10.0, 11.6, 14.0, 17.0]
	for part: Dictionary in open_parts:
		var side: float = part["side"]
		var verts: PackedVector3Array = []
		var idx: PackedInt32Array = []
		var n: int = ROWS.size()
		for i in range(int(part["a"]), int(part["b"]) + 1):
			var w: float = half_w[i] + SHOULDER
			var open: float = open_at(i, side)
			for u: float in ROWS:
				var p: Vector3 = points[i] + normals[i] * side * (w + u)
				var flat_y: float = p.y + 0.02 + verge(u)
				var near: float = clampf(RUN_OFF * open + 1.6 - u, 0.0, 1.0)
				p.y = lerpf(terrain_height(p.x, p.z), flat_y, near) if near < 1.0 else flat_y
				if u >= ROWS[-1]:
					p.y -= 1.2
				verts.append(p)
		var rows: int = verts.size() / n
		for a in range(rows - 1):
			for b in range(n - 1):
				var q: int = a * n + b
				if side > 0.0:
					idx.append_array([q, q + n, q + n + 1, q, q + n + 1, q + 1])
				else:
					idx.append_array([q, q + n + 1, q + n, q, q + 1, q + n + 1])
		var nor: PackedVector3Array = []
		for a in range(rows):
			for b in range(n):
				var across: Vector3 = verts[a * n + mini(b + 1, n - 1)] - verts[a * n + maxi(b - 1, 0)]
				var ahead: Vector3 = verts[mini(a + 1, rows - 1) * n + b] - verts[maxi(a - 1, 0) * n + b]
				var v: Vector3 = across.cross(ahead).normalized()
				nor.append(v if v.y > 0.0 else -v)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = nor
		arrays[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _build_gravel_shoulder() -> void:
	# Airtight left & right shoulder ribbons starting AT THE ROAD EDGE (never under the asphalt!)
	# -> Mathematically IMPOSSIBLE for grey gravel / yellow sand spikes to poke through the road!
	var sh_y: float = 0.045 - (JOKER_ROAD_DROP if _main != null else 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_n: int = (sample_n - 1) if is_rally_stage else sample_n

	for side: float in [-1.0, 1.0]:
		var init_c: float = curvatures[0]
		var in0: float = half_w[0] - 0.02
		var init_ow: float = maxf(in0 + 0.25, minf(in0 + shoulder_w[0] + 0.2, 0.88 / maxf(absf(init_c), 0.001))) if (side * init_c > 0.005) else in0 + shoulder_w[0] + 0.2
		var last_out: Vector3 = points[0] + normals[0] * (side * init_ow) + Vector3(0, sh_y + banks[0] * side * init_ow, 0)
		for i in range(seg_n):
			var j: int = mini(i + 1, sample_n - 1) if is_rally_stage else ((i + 1) % sample_n)
			var in_i: float = half_w[i] - 0.02
			var in_j: float = half_w[j] - 0.02
			var c0: Vector3 = points[i] + normals[i] * (side * in_i) + Vector3(0, sh_y + banks[i] * side * in_i, 0)
			var c1: Vector3 = points[j] + normals[j] * (side * in_j) + Vector3(0, sh_y + banks[j] * side * in_j, 0)
			var ci: float = curvatures[i]
			var cj: float = curvatures[j]
			var wi: float = maxf(in_i + 0.25, minf(in_i + shoulder_w[i] + 0.2, 0.88 / maxf(absf(ci), 0.001))) if (side * ci > 0.005) else in_i + shoulder_w[i] + 0.2
			var wj: float = maxf(in_j + 0.25, minf(in_j + shoulder_w[j] + 0.2, 0.88 / maxf(absf(cj), 0.001))) if (side * cj > 0.005) else in_j + shoulder_w[j] + 0.2
			var raw_o0: Vector3 = points[i] + normals[i] * (side * wi) + Vector3(0, sh_y + banks[i] * side * wi, 0)
			var raw_o1: Vector3 = points[j] + normals[j] * (side * wj) + Vector3(0, sh_y + banks[j] * side * wj, 0)
			var o0: Vector3 = last_out if i > 0 else raw_o0
			var o1: Vector3 = raw_o1
			# On tight inner apexes, clamp forward XZ cleanly while preserving true 3D elevation!
			if (o1 - o0).dot(tangents[i]) < 0.02:
				o1 = Vector3(o0.x, c1.y, o0.z)
			last_out = o1
			if _blocked_by_other_road((c0 + o1) * 0.5, ROAD_HALF_WIDTH + 0.4):
				continue

			var v0: float = cum_len[i] / 20.0
			var v1: float = cum_len[i] / 20.0 + total_length / float(sample_n) / 20.0
			var ux_c := ROAD_HALF_WIDTH - 0.02 # metres from the center, as if the road had its normal width
			var ux_o := ROAD_HALF_WIDTH + 4.38
			var seg_t: Vector3 = (c1 - c0).normalized()
			var sn: Vector3 = (normals[i] * side).cross(seg_t).normalized()
			if sn.y < 0.0:
				sn = -sn
			if side > 0.0:
				st.set_normal(sn); st.set_uv(Vector2(ux_c, v0)); st.add_vertex(c0)
				st.set_normal(sn); st.set_uv(Vector2(ux_c, v1)); st.add_vertex(c1)
				st.set_normal(sn); st.set_uv(Vector2(ux_o, v1)); st.add_vertex(o1)
				st.set_normal(sn); st.set_uv(Vector2(ux_c, v0)); st.add_vertex(c0)
				st.set_normal(sn); st.set_uv(Vector2(ux_o, v1)); st.add_vertex(o1)
				st.set_normal(sn); st.set_uv(Vector2(ux_o, v0)); st.add_vertex(o0)
			else:
				st.set_normal(sn); st.set_uv(Vector2(ux_o, v0)); st.add_vertex(o0)
				st.set_normal(sn); st.set_uv(Vector2(ux_o, v1)); st.add_vertex(o1)
				st.set_normal(sn); st.set_uv(Vector2(ux_c, v1)); st.add_vertex(c1)
				st.set_normal(sn); st.set_uv(Vector2(ux_o, v0)); st.add_vertex(o0)
				st.set_normal(sn); st.set_uv(Vector2(ux_c, v1)); st.add_vertex(c1)
				st.set_normal(sn); st.set_uv(Vector2(ux_c, v0)); st.add_vertex(c0)

	var gsh := _shared_shader("""
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec3 zone_lo[3] : source_color; // ground tones of the biome, see BIOME_GROUND
uniform vec3 zone_hi[3] : source_color;

uniform float night = 0.0;
uniform vec3 night_tint = vec3(0.050, 0.062, 0.080);
// Moonlight swallows mud, earth and tarmac: dark ground gets a cool shimmer, light ground stays as it is
vec3 by_night(vec3 c) {
	float dark = 1.0 - smoothstep(0.10, 0.42, dot(c, vec3(0.30, 0.59, 0.11)));
	return c + night * dark * (c * 0.9 + night_tint);
}

varying vec3 wpos;

// Integer noise: a sine based one rounds differently in neighbouring cells, which shows as hard edges on the ground
float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dist_m = UV.x;
	vec2 wp = wpos.xz;
	float n_fine  = vnoise(wp * 1.45);
	float n_med   = vnoise(wp * 0.42);
	float n_clump = vnoise(wp * 0.16);
	float pebble  = step(0.66, vnoise(wp * 2.9));
	float ripple  = sin(wp.x * 2.4 + wp.y * 1.9 + n_clump * 5.0) * 0.5 + 0.5;

	vec3 col_a = mix(zone_lo[0], zone_hi[0], n_med * 0.6 + n_fine * 0.4);
	col_a = mix(col_a, zone_hi[0] * 1.15, pebble * 0.48);
	vec3 col_b = mix(zone_lo[1], zone_hi[1], ripple * 0.45 + n_fine * 0.55);
	vec3 col_c = mix(zone_lo[2], zone_hi[2], n_clump * 0.62 + n_fine * 0.38);

	// World-space asymmetrical flow EXACTLY matching query_surface_at()!
	float zone_val = sin(wp.x * 0.048 + wp.y * 0.036) * 0.65 + cos(wp.x * 0.082 - wp.y * 0.071) * 0.45;
	float bias = clamp((dist_m - 6.6) / 4.2, 0.0, 1.0) * 0.35;
	float v = zone_val + bias + (n_clump - 0.5) * 0.22;

	float to_b  = smoothstep(-0.28, -0.06, v);
	float to_c = smoothstep( 0.28,  0.54, v);

	vec3 c = mix(col_a, col_b, to_b);
	c = mix(c, col_c, to_c);

	// Gentle shadow directly along the base of the retaining wall
	c *= mix(1.0, 0.78, smoothstep(10.1, 10.95, dist_m));

	ALBEDO = by_night(c);
	ROUGHNESS = mix(0.90, 0.98, to_c);
	SPECULAR = 0.06;
}
""")
	var gmat := ShaderMaterial.new()
	gmat.shader = gsh
	var zone_lo: PackedColorArray = []
	var zone_hi: PackedColorArray = []
	for id: int in BIOME_GROUND[spec["biome"]]["shoulder"]:
		zone_lo.append(SURFACE_TONES[id][0])
		zone_hi.append(SURFACE_TONES[id][1])
	gmat.set_shader_parameter("zone_lo", zone_lo)
	gmat.set_shader_parameter("zone_hi", zone_hi)
	_ground_mats.append(gmat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = gmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

const ROAD_UV_LENGTH := 600.0 # metres per 1.0 of UV.y
const MAX_SURF := 12

const ROAD_STRIPS: Array[float] = [-1.0, -0.88, 0.0, 0.88, 1.0]

## Point of the road surface across from sample i; e: -1 left edge, 1 right edge.
func _road_corner(i: int, e: float) -> Vector3:
	return points[i] + (normals[i] + Vector3(0, banks[i], 0)) * (half_w[i] * e)

func _build_road_mesh() -> void:
	var road_y: float = ROAD_Y + 0.02 - (JOKER_ROAD_DROP if _main != null else 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_n: int = (sample_n - 1) if is_rally_stage else sample_n
	for i in range(seg_n):
		var j: int = mini(i + 1, sample_n - 1) if is_rally_stage else ((i + 1) % sample_n)
		var p0: Vector3 = points[i]
		var p1: Vector3 = points[j]
		var n0: Vector3 = normals[i]
		var v0: float = cum_len[i] / ROAD_UV_LENGTH
		var v1: float = (cum_len[i] + total_length / float(seg_n)) / ROAD_UV_LENGTH

		# CW front-face winding visible from +Y + TRUE 3D slope normal so climbs & drops pop visually!
		var road_t3: Vector3 = (p1 - p0).normalized()
		var road_n3: Vector3 = n0.cross(road_t3).normalized()
		if road_n3.y < 0.0:
			road_n3 = -road_n3
		# Several strips side by side, so that the painted lines stay straight where the road gets wider or narrower
		for k in range(ROAD_STRIPS.size() - 1):
			var e0: float = ROAD_STRIPS[k]
			var e1: float = ROAD_STRIPS[k + 1]
			var l0: Vector3 = _road_corner(i, e0) + Vector3(0, road_y, 0)
			var r0: Vector3 = _road_corner(i, e1) + Vector3(0, road_y, 0)
			var l1: Vector3 = _road_corner(j, e0) + Vector3(0, road_y, 0)
			var r1: Vector3 = _road_corner(j, e1) + Vector3(0, road_y, 0)
			var u0: float = 0.5 + 0.5 * e0
			var u1: float = 0.5 + 0.5 * e1
			st.set_normal(road_n3); st.set_uv(Vector2(u0, v0)); st.add_vertex(l0)
			st.set_normal(road_n3); st.set_uv(Vector2(u0, v1)); st.add_vertex(l1)
			st.set_normal(road_n3); st.set_uv(Vector2(u1, v1)); st.add_vertex(r1)
			st.set_normal(road_n3); st.set_uv(Vector2(u0, v0)); st.add_vertex(l0)
			st.set_normal(road_n3); st.set_uv(Vector2(u1, v1)); st.add_vertex(r1)
			st.set_normal(road_n3); st.set_uv(Vector2(u1, v0)); st.add_vertex(r0)

	# Procedural high-contrast tarmac shader (AND multi-surface Rallye transitions along UV.y!)
	var rsh := _shared_shader("""
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform int sec_count = 1;
uniform float dash_from = 0.0; // m, no line in the middle before this: a single short stroke at the start looks like a mistake
uniform int sec_id[12];   // surface of each road section
uniform float sec_at[12]; // where it begins (m)

uniform float night = 0.0;
uniform vec3 night_tint = vec3(0.050, 0.062, 0.080);
// Moonlight swallows mud, earth and tarmac: dark ground gets a cool shimmer, light ground stays as it is
vec3 by_night(vec3 c) {
	float dark = 1.0 - smoothstep(0.10, 0.42, dot(c, vec3(0.30, 0.59, 0.11)));
	return c + night * dark * (c * 0.9 + night_tint);
}

// Integer noise: a sine based one rounds differently in neighbouring cells, which shows as hard edges on the ground
float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}

// rgb = color, a = roughness
vec4 ground(int id, vec2 uv, float grain, float patch_n, float clump_n, float pebble, float ripple, float groove, float edge) {
	if (id == 1) { // KIES
		vec3 c = mix(vec3(0.46, 0.44, 0.41), vec3(0.66, 0.63, 0.58), clump_n * 0.6 + grain * 0.4);
		c = mix(c, vec3(0.78, 0.76, 0.71), pebble * 0.45);
		return vec4(mix(c, c * 0.84, groove * 0.35), 0.9);
	}
	if (id == 2) { // SAND: driven firm, so darker than the loose sand beside the road
		vec3 c = mix(vec3(0.58, 0.42, 0.22), vec3(0.76, 0.59, 0.34), ripple * 0.5 + grain * 0.5);
		return vec4(mix(c, c * 0.86, groove * 0.35), 0.95);
	}
	if (id == 3) { // ERDE
		vec3 c = mix(vec3(0.20, 0.12, 0.07), vec3(0.36, 0.22, 0.13), clump_n * 0.65 + grain * 0.35);
		return vec4(mix(c, vec3(0.14, 0.08, 0.045), groove * 0.45), 0.72);
	}
	if (id == 6) { // MATSCH: wet ruts, water standing in the hollows
		vec3 c = mix(vec3(0.15, 0.10, 0.062), vec3(0.29, 0.20, 0.125), clump_n * 0.7 + grain * 0.3);
		float wet = clamp(groove * 0.8 + smoothstep(0.55, 0.8, patch_n) * 0.7, 0.0, 1.0);
		c = mix(c, vec3(0.20, 0.19, 0.18), wet * 0.45);
		return vec4(c, mix(0.8, 0.16, wet));
	}
	if (id == 7) { // SCHNEE: packed and bluish, darker than the loose snow beside the road
		vec3 c = mix(vec3(0.42, 0.53, 0.68), vec3(0.57, 0.68, 0.81), clump_n * 0.5 + grain * 0.5);
		c = mix(c, vec3(0.34, 0.43, 0.57), groove * 0.55);
		return vec4(c, 0.85);
	}
	if (id == 8) { // EIS: glossy with white cracks
		vec3 c = mix(vec3(0.36, 0.62, 0.78), vec3(0.62, 0.84, 0.94), patch_n * 0.7 + grain * 0.15);
		float crack = 1.0 - smoothstep(0.0, 0.035, abs(vnoise(vec2(uv.x * 9.0, uv.y * 210.0)) - 0.5));
		crack = max(crack, 1.0 - smoothstep(0.0, 0.025, abs(clump_n - 0.45)));
		c = mix(c, vec3(0.93, 0.98, 1.0), crack * 0.75);
		return vec4(c, 0.08);
	}
	// ASPHALT, dry (0) or wet (9)
	vec3 tarmac_base = vec3(0.190, 0.202, 0.226);
	vec3 tarmac_worn = vec3(0.138, 0.146, 0.166);
	vec3 paint_cream = vec3(0.96, 0.94, 0.88);
	vec3 c = mix(tarmac_base, tarmac_worn, patch_n * 0.42);
	c *= 0.90 + grain * 0.20;
	c = mix(c, tarmac_worn * 0.82, groove * 0.46);
	float rough = mix(0.76, 0.62, groove * 0.4);
	if (id == 9) {
		float wet = smoothstep(0.35, 0.75, patch_n * 0.7 + groove * 0.35);
		c = mix(c * 0.72, vec3(0.16, 0.20, 0.25), wet * 0.5);
		rough = mix(0.45, 0.10, wet);
	} else {
		float dust_mask = smoothstep(0.89, 1.0, edge + (patch_n - 0.5) * 0.08);
		c = mix(c, vec3(0.62, 0.52, 0.36), dust_mask * 0.26);
		rough += dust_mask * 0.16;
	}
	float edge_line = smoothstep(0.845, 0.858, edge) * (1.0 - smoothstep(0.905, 0.918, edge));
	c = mix(c, paint_cream, edge_line * 0.98);
	float dash_v = step(0.42, fract(uv.y * 44.0)) * step(dash_from, uv.y * 600.0);
	float center_line = (1.0 - smoothstep(0.015, 0.026, abs(uv.x - 0.5))) * dash_v;
	return vec4(mix(c, paint_cream, center_line * 0.88), rough);
}

void fragment() {
	vec2 uv = UV;
	float edge = abs(uv.x - 0.5) * 2.0; // 0 center -> 1 outer edge
	float grain = vnoise(vec2(uv.x * 38.0, uv.y * 420.0));
	float patch_n = vnoise(vec2(uv.x * 7.0, uv.y * 85.0));
	float clump_n = vnoise(vec2(uv.x * 14.0, uv.y * 120.0));
	float pebble = step(0.68, vnoise(vec2(uv.x * 64.0, uv.y * 360.0)));
	float ripple = sin(uv.y * 900.0 + clump_n * 4.0) * 0.5 + 0.5;

	float groove = exp(-pow((uv.x - 0.34) * 9.5, 2.0)) + exp(-pow((uv.x - 0.66) * 9.5, 2.0));
	float at = uv.y * 600.0 + (patch_n - 0.5) * 11.0;
	vec4 g = vec4(0.0);
	for (int i = 0; i < sec_count; i++) { // ground() in one place only: browsers need long to build every copy of it
		float m = i == 0 ? 1.0 : smoothstep(sec_at[i] - 11.0, sec_at[i] + 11.0, at);
		if (m > 0.0) {
			g = mix(g, ground(sec_id[i], uv, grain, patch_n, clump_n, pebble, ripple, groove, edge), m);
		}
	}
	ALBEDO = by_night(g.rgb);
	ROUGHNESS = g.a;
	SPECULAR = 0.22;
}
""")
	var rmat := ShaderMaterial.new()
	rmat.shader = rsh
	var ids := _surf_id.duplicate()
	var starts := _surf_s.duplicate()
	rmat.set_shader_parameter("sec_count", ids.size())
	rmat.set_shader_parameter("dash_from", 1e6 if is_stage_end else (16.0 if is_rally_stage and _main == null else 0.0))
	ids.resize(MAX_SURF)
	starts.resize(MAX_SURF)
	rmat.set_shader_parameter("sec_id", ids)
	rmat.set_shader_parameter("sec_at", starts)
	_ground_mats.append(rmat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = rmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Curbs belong to asphalt and gravel. On mud, snow and ice they would look out of place.
func _has_curb(surface: int) -> bool:
	return surface == 0 or surface == 1 or surface == 9 or surface == 2 or surface == 3

func _build_smooth_curbs() -> void:
	# Smooth continuous extruded corner rumble strips (ZERO boxy stair-stepping!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_n: int = (sample_n - 1) if is_rally_stage else sample_n
	for side: float in [-1.0, 1.0]:
		for i in range(seg_n):
			if not _has_curb(road_surface_at(cum_len[i])):
				continue
			var j: int = mini(i + 1, sample_n - 1) if is_rally_stage else ((i + 1) % sample_n)
			var c_val: float = maxf(absf(curvatures[i]), absf(curvatures[j]))
			if c_val < 0.014:
				continue
			var p0: Vector3 = points[i]
			var p1: Vector3 = points[j]
			var n0: Vector3 = normals[i]
			var n1: Vector3 = normals[j]
			var stripe_col: Color = Color("#D93D26") if (i % 2 == 0) else Color("#F5EFE0")

			var a: Vector3 = p0 + n0 * side * (half_w[i] - 0.08) + Vector3(0, ROAD_Y + 0.045 + banks[i] * side * (half_w[i] - 0.08), 0)
			var b: Vector3 = p0 + n0 * side * (half_w[i] + CURB_WIDTH) + Vector3(0, ROAD_Y + 0.19 + banks[i] * side * (half_w[i] + CURB_WIDTH), 0)
			var c: Vector3 = p1 + n1 * side * (half_w[j] + CURB_WIDTH) + Vector3(0, ROAD_Y + 0.19 + banks[j] * side * (half_w[j] + CURB_WIDTH), 0)
			var d: Vector3 = p1 + n1 * side * (half_w[j] - 0.08) + Vector3(0, ROAD_Y + 0.045 + banks[j] * side * (half_w[j] - 0.08), 0)
			# Skip cramped folded inner-apex curb segments
			if (d - a).dot(tangents[i]) <= 0.08 or (c - b).dot(tangents[i]) <= 0.08:
				continue
			# Never let raised red/white curb blocks float above a river crossing!
			var mid_curb: Vector3 = (a + b + c + d) * 0.25
			var in_river := false
			for rd: Dictionary in _river_defs:
				if absf(mid_curb.z - _river_center_z(rd, mid_curb.x)) < float(rd["half_w"]) + 0.65:
					in_river = true
					break
			if in_river or _blocked_by_other_road(mid_curb, WALL_HALF_WIDTH):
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

const OPEN_FROM := 0.97 # from here on the guard rail is gone

func _wall_depth(s: float) -> float:
	for p: Dictionary in passages:
		var d: float = absf(float(p["s"]) - s) - float(p["half"])
		if p["kind"] == "bridge" and d < 32.0:
			return 0.9 if d <= 0.0 else 4.6
	return 2.6

## Abutments, a pillar and, below, a lane with a van if there is no river.
func _build_bridges() -> void:
	for rd: Dictionary in _river_defs:
		if not rd.has("bridge"):
			continue
		var s: float = rd["s"]
		var half: float = 0.0
		for p: Dictionary in passages:
			if p["kind"] == "bridge" and float(p["s"]) == s:
				half = p["half"]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for off: float in [-half - 0.8, half + 0.8] + ([0.0] if rd["bridge"] == "river" else []):
			var q := sample_at_s(s + off)
			var t: Vector3 = q["tan"]
			var wide: float = 2.0 * (float(q["hw"]) + 1.9) + (0.5 if off != 0.0 else -1.4)
			SceneryKit._box(st, Transform3D(Basis(q["normal"], Vector3.UP, t), (q["pos"] as Vector3) + Vector3(0, -2.55, 0)), Vector3(wide, 4.7, 1.7 if off != 0.0 else 1.1), Color("#8E877B") if off != 0.0 else Color("#A39B8D"))
		if rd["bridge"] == "lane":
			const PROFILE: Array = [[-4.6, -1.5], [-2.4, 0.0], [2.4, 0.0], [4.6, -1.5]]
			var x: float = (rd["pos"] as Vector3).x - 190.0
			while x < (rd["pos"] as Vector3).x + 190.0:
				for k in range(3):
					var c: Array[Vector3] = []
					for e: Array in [[x, PROFILE[k]], [x, PROFILE[k + 1]], [x + 5.0, PROFILE[k + 1]], [x + 5.0, PROFILE[k]]]:
						c.append(Vector3(e[0], _river_level(rd, e[0]) + e[1][1], _river_center_z(rd, e[0]) + e[1][0]))
					SceneryKit._quad(st, c[0], c[1], c[2], c[3], Color("#6B675F") if k == 1 else Color("#8A7556"), Vector3.UP)
				x += 5.0
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = SceneryKit.paint_material()
		add_child(mi)

func _build_rally_guardrails() -> void:
	# Continuous solid Alpine concrete/stone retaining walls matching WALL_HALF_WIDTH exactly!
	# Zero invisible boundaries: the visible wall IS the physical barrier.
	var wall_thick := 0.65
	var wall_h := 1.05
	var deep: PackedFloat32Array = [] # how far the wall reaches down; bridges have a thin deck
	for s: float in cum_len:
		deep.append(_wall_depth(s))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var seg_n: int = (sample_n - 1) if is_rally_stage else sample_n
	for side: float in [-1.0, 1.0]:
		var inner_off: float = side * barrier_at(0, side)
		var outer_off: float = inner_off + side * wall_thick
		var last_i_b: Vector3 = points[0] + normals[0] * inner_off + Vector3(0, -deep[0] + banks[0] * inner_off, 0)
		var last_o_b: Vector3 = points[0] + normals[0] * outer_off + Vector3(0, -deep[0] + banks[0] * outer_off, 0)
		for i in range(seg_n):
			var j: int = mini(i + 1, sample_n - 1) if is_rally_stage else ((i + 1) % sample_n)
			var p0: Vector3 = points[i]
			var p1: Vector3 = points[j]
			var n0: Vector3 = normals[i]
			var n1: Vector3 = normals[j]
			var open_i: float = open_at(i, side)
			var open_j: float = open_at(j, side)
			inner_off = side * barrier_at(i, side)
			outer_off = inner_off + side * wall_thick
			var inner_j: float = side * barrier_at(j, side)
			var outer_j: float = inner_j + side * wall_thick

			var sharp: bool = maxf(absf(curvatures[i]), absf(curvatures[j])) > 0.028 or absf(half_w[j] - half_w[i]) > 0.04 * (cum_len[1] - cum_len[0]) or open_i + open_j > 0.0
			var wall_col: Color
			if sharp:
				wall_col = BauhausPalette.RED if (i % 2 == 0) else BauhausPalette.CREAM
			else:
				wall_col = Color("#C9C0B0") if (i % 4 < 2) else Color("#B3AA9B")

			var i0_b: Vector3 = last_i_b if i > 0 else (p0 + n0 * inner_off + Vector3(0, -deep[i] + banks[i] * inner_off, 0))
			var o0_b: Vector3 = last_o_b if i > 0 else (p0 + n0 * outer_off + Vector3(0, -deep[i] + banks[i] * outer_off, 0))
			var i1_b: Vector3 = p1 + n1 * inner_j + Vector3(0, -deep[j] + banks[j] * inner_j, 0)
			var o1_b: Vector3 = p1 + n1 * outer_j + Vector3(0, -deep[j] + banks[j] * outer_j, 0)

			# Seamlessly chain vertices on tight inner bends while keeping smooth elevation!
			if (i1_b - i0_b).dot(tangents[i]) < 0.04:
				i1_b = Vector3(i0_b.x, p1.y - deep[j] + banks[j] * inner_j, i0_b.z)
			if (o1_b - o0_b).dot(tangents[i]) < 0.04:
				o1_b = Vector3(o0_b.x, p1.y - deep[j] + banks[j] * outer_j, o0_b.z)
			last_i_b = i1_b
			last_o_b = o1_b
			if _blocked_by_other_road((i0_b + i1_b) * 0.5, WALL_HALF_WIDTH - 0.3) or (open_i >= OPEN_FROM and open_j >= OPEN_FROM):
				continue

			# Where the rail bends away from the road its end sinks into the ground
			var top_i := Vector3(0, deep[i] + wall_h - (wall_h + 0.5) * smoothstep(0.72, 1.0, open_i), 0)
			var top_j := Vector3(0, deep[j] + wall_h - (wall_h + 0.5) * smoothstep(0.72, 1.0, open_j), 0)
			var i0_t: Vector3 = i0_b + top_i
			var i1_t: Vector3 = i1_b + top_j
			var o0_t: Vector3 = o0_b + top_i
			var o1_t: Vector3 = o1_b + top_j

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

	for i in range(0, sample_n, 5):
		var yaw: float = atan2(tangents[i].x, tangents[i].z)
		var c: float = curvatures[i]
		for side: float in [-1.0, 1.0]:
			# Skip cramped inner apex posts so they never overlap & flicker
			if side * c > 0.032 or open_at(i, side) > 0.6:
				continue
			var rail: float = barrier_at(i, side)
			var p_pos: Vector3 = points[i] + normals[i] * (side * (rail + wall_thick * 0.5))
			if _blocked_by_other_road(p_pos, WALL_HALF_WIDTH + 0.4):
				continue
			p_pos.y += banks[i] * side * rail
			posts.append(Transform3D(Basis(Vector3.UP, yaw), p_pos + Vector3(0, 0.66, 0)))
		if absf(c) > 0.028:
			var outer_side: float = -1.0 if c > 0.0 else 1.0
			var b_off: float = half_w[i] + SHOULDER + wall_thick + 0.35 + (RUN_OFF + 3.4) * smoothstep(0.0, 0.3, open_at(i, outer_side)) # behind the ditch
			var b_pos: Vector3 = points[i] + normals[i] * (outer_side * b_off)
			if _blocked_by_other_road(b_pos, WALL_HALF_WIDTH + 1.4):
				continue
			b_pos.y += banks[i] * outer_side * b_off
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
	# On stages the arch stands in front of the waiting car, above it the beam would hide the car
	var sf := sample_at_s(13.0 if is_rally_stage else 0.0)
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

static func _shared_shader(code: String) -> Shader:
	if not _shader_cache.has(code):
		var sh := Shader.new()
		sh.code = code
		_shader_cache[code] = sh
	return _shader_cache[code]

func _create_water_shader() -> void:
	_water_shader = _shared_shader("""
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 deep_col    : source_color = vec3(0.055, 0.255, 0.345);
uniform vec3 shallow_col : source_color = vec3(0.20, 0.56, 0.62);
uniform vec3 sky_refl    : source_color = vec3(0.84, 0.78, 0.68);
uniform vec3 bed_stone   : source_color = vec3(0.32, 0.29, 0.25);

// Integer noise: a sine based one rounds differently in neighbouring cells, which shows as hard edges on the ground
float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }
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
	{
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
	}
}
""")

## Rainwater puddle: soft merged blobs that mirror sky and clouds, a wet dark rim on the ground and a bright
## water edge. The mirrored colors are unlit, otherwise warm sunlight turns the blue into muddy grey.
func _create_puddle_shader() -> void:
	_puddle_shader = _shared_shader("""
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, shadows_disabled;

uniform vec3 blobs[4]; // xy = center, z = radius, in plane space -1..1
uniform vec2 half_size = vec2(3.0);
uniform vec3 sky_top     : source_color = vec3(0.35, 0.50, 0.65);
uniform vec3 sky_horizon : source_color = vec3(0.91, 0.77, 0.62);
uniform float rain = 0.0;

varying vec3 wpos;

// Integer noise: a sine based one rounds differently in neighbouring cells, which shows as hard edges on the ground
float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}
// Expanding ring of one drop per grid cell
float drop_ring(vec2 p, float cell, float speed, float seed) {
	vec2 id = floor(p / cell);
	float h = hash(id + seed);
	float t = TIME * speed + h * 7.0;
	float life = fract(t);
	vec2 c = (id + 0.3 + 0.4 * vec2(hash(id + floor(t) + seed), hash(id.yx - floor(t) + seed))) * cell;
	float r = length(p - c);
	return (1.0 - smoothstep(0.03, 0.10, abs(r - life * cell * 0.30))) * (1.0 - life);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float edge = 10.0;
	for (int i = 0; i < 4; i++) {
		edge = smin(edge, length(d - blobs[i].xy) - blobs[i].z, 0.16);
	}
	// Signed distance to the water line in meters (negative = water)
	float m = edge * min(half_size.x, half_size.y) + (vnoise(wpos.xz * 1.6) - 0.5) * 0.22;
	float aa = max(fwidth(m), 0.02);
	float water = 1.0 - smoothstep(-aa, aa, m);
	float damp = 1.0 - smoothstep(0.0, 0.75, m);

	// Mirrored sky with slowly drifting clouds
	vec2 cp = wpos.xz * 0.33 + vec2(TIME * 0.045, TIME * 0.02);
	float cloud = smoothstep(0.50, 0.72, vnoise(cp) * 0.7 + vnoise(cp * 2.3) * 0.3);
	float depth = smoothstep(0.0, 1.5, -m);
	vec3 water_blue = mix(sky_top, vec3(0.10, 0.34, 0.46) * (0.25 + sky_top.b * 1.6), 0.45);
	water_blue = max(water_blue, vec3(0.030, 0.095, 0.180));
	vec3 col = mix(water_blue * 1.25, water_blue * 0.72, depth);
	col = mix(col, mix(sky_horizon, vec3(sky_horizon.b), 0.35), cloud * 0.55);

	float rings = drop_ring(wpos.xz, 1.9, 0.35, 3.0) * 0.35;
	rings += (drop_ring(wpos.xz, 0.9, 1.3, 11.0) + drop_ring(wpos.xz + 0.45, 1.1, 1.1, 29.0)) * rain;
	// Moonlight floor: at night the water line must still show on dark asphalt
	vec3 shine = max(mix(sky_horizon, vec3(1.0), 0.45) * (0.35 + 0.65 * sky_horizon.b), vec3(0.38, 0.54, 0.76));
	col = mix(col, shine, clamp(rings * 0.55, 0.0, 0.7));

	// Thin bright water line
	float line = water * smoothstep(-0.17 - aa, -0.05, m);
	col = mix(col, shine, line * 0.75);

	ALBEDO = vec3(0.015);
	EMISSION = col * water;
	ALPHA = max(water * 0.95, damp * 0.55) * COLOR.a;
	ROUGHNESS = mix(0.85, 0.12, water);
	SPECULAR = 0.35 * water;
}
""")

## Deterministic blob layout: one main pool, two lobes and a small separate splash.
func _make_puddle_blobs(seed_v: float) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_v * 1000.0)
	var a: float = rng.randf() * TAU
	var b: float = a + PI + rng.randf_range(-0.9, 0.9)
	var c: float = a + rng.randf_range(1.2, 1.9)
	return PackedVector3Array([
		Vector3(0.0, 0.0, 0.44),
		Vector3(cos(a) * 0.40, sin(a) * 0.40, rng.randf_range(0.24, 0.32)),
		Vector3(cos(b) * 0.44, sin(b) * 0.44, rng.randf_range(0.18, 0.28)),
		Vector3(cos(c) * 0.80, sin(c) * 0.80, rng.randf_range(0.07, 0.10)),
	])

## True inside the visible water of a puddle (same blobs as the shader), optionally grown by `margin` meters.
func _is_in_puddle(pd: Dictionary, world_pos: Vector3, margin: float = 0.0) -> bool:
	var off: Vector3 = world_pos - (pd["pos"] as Vector3)
	var reach: float = float(pd["radius"]) + margin
	if off.x * off.x + off.z * off.z > reach * reach:
		return false
	var half: Vector2 = pd["half"]
	var ax: Vector3 = pd["ax"]
	var az: Vector3 = pd["az"]
	var p := Vector2((off.x * ax.x + off.z * ax.z) / half.x, (off.x * az.x + off.z * az.z) / half.y)
	var grow: float = margin / minf(half.x, half.y)
	for bl: Vector3 in pd["blobs"]:
		if p.distance_squared_to(Vector2(bl.x, bl.y)) < (bl.z + grow) * (bl.z + grow):
			return true
	return false

func _is_near_puddle(world_pos: Vector3, margin: float) -> bool:
	for pd: Dictionary in puddles:
		if _is_in_puddle(pd, world_pos, margin):
			return true
	return false

## Puddles mirror the current sky, so they fit every biome, time of day and weather.
func set_sky_look(sky_top: Color, sky_horizon: Color, rain: float) -> void:
	for pm: ShaderMaterial in _puddle_mats:
		pm.set_shader_parameter("sky_top", sky_top)
		pm.set_shader_parameter("sky_horizon", sky_horizon)
		pm.set_shader_parameter("rain", rain)

## The road has to stay readable at night, see by_night() in the shaders of road and shoulder.
func set_night(on: bool) -> void:
	for mat: ShaderMaterial in _ground_mats:
		mat.set_shader_parameter("night", 1.0 if on else 0.0)
	if joker != null:
		joker.set_night(on)
	for e: StageEnd in ends.filter(func(o: StageEnd) -> bool: return o.line != null): # the road goes on there and must not get darker at the seam
		for mat: ShaderMaterial in e.line._ground_mats:
			mat.set_shader_parameter("night", 1.0 if on else 0.0)

const SLOW_GROUND := { 6: 1.2, 7: 1.11, 8: 1.2 } # mud, snow & ice take longer than the ground the formula was fitted to

## Seconds granted for every section: [0] = start until checkpoint 1, [i] = bonus at checkpoint i, which has to last
## until the next one (or the finish). Based on how fast this car can take the corners & hills of exactly this section.
func compute_endurance_times(car: CarTuning) -> Array[float]:
	var cfg: Dictionary = ENDURANCE_DIFFICULTIES[endurance_difficulty]
	var n: int = curvatures.size()
	var ds: float = total_length / float(n - 1)
	# Speed profile: corner limit, then accelerating out of & braking into corners.
	# The constants are fitted to simulated runs of all five cars on six random tracks.
	var v: PackedFloat32Array = []
	v.resize(n)
	for i in range(n):
		v[i] = minf(car.max_speed * 0.75 * CarController.grade_speed_factor(slopes[i], car.accel), sqrt(16.0 / maxf(absf(curvatures[i]), 0.0001)))
	v[0] = 0.0
	for i in range(1, n):
		var push: float = maxf(1.0 - v[i - 1] / (car.max_speed * 1.02), 0.03)
		v[i] = minf(v[i], sqrt(v[i - 1] * v[i - 1] + 2.0 * maxf(car.accel * push - slopes[i] * CarController.SLOPE_PULL, 1.0) * ds))
	for i in range(n - 2, 0, -1):
		v[i] = minf(v[i], sqrt(v[i + 1] * v[i + 1] + 1.2 * maxf(car.brake + slopes[i] * CarController.SLOPE_PULL, 8.0) * ds))

	var out: Array[float] = []
	var sections: int = checkpoints.size() + 1
	var t := 0.0
	var i := 1
	for k in range(sections):
		var end_s: float = float(checkpoints[k]["s"]) if k < checkpoints.size() else total_length
		while i < n and float(i) * ds <= end_s:
			t += 2.0 * ds / maxf(v[i] + v[i - 1], 0.5) * float(SLOW_GROUND.get(road_surface_at(float(i) * ds), 1.0))
			i += 1
		var pace: float = lerpf(float(cfg["pace_start"]), float(cfg["pace_end"]), float(k) / float(maxi(sections - 1, 1)))
		if car.pony != "":
			pace *= 1.6 # for small children
		if car.two_wheels:
			pace *= 0.88 # reaches its low top speed nearly everywhere, unlike the cars the constants are made for
		out.append(snappedf(t * pace + (float(cfg["start_pad"]) if k == 0 else 0.0), 0.1))
		t = 0.0
	return out

func _build_rally_checkpoints() -> void:
	checkpoints.clear()
	var cp_fracs := _checkpoint_fracs()
	var pillar_off: float = WALL_HALF_WIDTH - 0.55 # flush with outer retaining wall, inner face at 9.70m
	var pillar_w := 1.10
	var pillar_h := 5.20
	var pillar_d := 1.10
	var mat_pillar := BauhausPalette.make_matte(BauhausPalette.CREAM, 0.5, 0.1)
	var mat_plinth := BauhausPalette.make_matte(Color("#3D3B37"), 0.78, 0.12)

	for idx in range(cp_fracs.size()):
		var s: float = cp_fracs[idx] * total_length
		# Keep checkpoint gantries cleanly out of river fords!
		for rd: Dictionary in _river_defs:
			var rs: float = float(rd["s"])
			if absf(s - rs) < 18.0:
				s = clampf(rs + (22.0 if s >= rs else -22.0), 25.0, total_length - 25.0)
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
		var flat_y: float = ROAD_Y + 0.13 # road triangles of a climbing bend are not perfectly even
		var curb_y: float = ROAD_Y + 0.22 if has_curb else flat_y
		var xs: Array[float] = [-WALL_HALF_WIDTH, -curb_out_x, -curb_in_x, -curb_in_x * 0.5, 0.0, curb_in_x * 0.5, curb_in_x, curb_out_x, WALL_HALF_WIDTH]
		var ys: Array[float] = [flat_y, curb_y, flat_y, flat_y, flat_y, flat_y, flat_y, curb_y, flat_y]
		var hd := 0.62
		# In a climbing bend the inside is steeper than the outside, so every corner takes the real road height
		var lift := func(x: float, z: float) -> float:
			return (query_closest(gate.position + Basis(Vector3.UP, yaw) * Vector3(x, 0.0, z))["pos"] as Vector3).y - gate.position.y
		for bi in range(xs.size() - 1):
			var xa: float = xs[bi]
			var xb: float = xs[bi + 1]
			var ya: float = ys[bi]
			var yb: float = ys[bi + 1]
			_add_quad_up(
				strip_st,
				Vector3(xa, ya + lift.call(xa, -hd), -hd),
				Vector3(xa, ya + lift.call(xa, hd), hd),
				Vector3(xb, yb + lift.call(xb, hd), hd),
				Vector3(xb, yb + lift.call(xb, -hd), -hd)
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
	_puddle_mats.clear()

	var stream_mat := ShaderMaterial.new()
	stream_mat.shader = _water_shader

	var post_mat := BauhausPalette.make_matte(Color("#5C4128"), 0.88, 0.0)
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.14
	post_m.bottom_radius = 0.18
	post_m.height = 1.65

	for rd: Dictionary in _river_defs:
		if rd.get("bridge", "") == "lane":
			continue
		var s: float = float(rd["s"])
		var pos: Vector3 = rd["pos"]
		var tang: Vector3 = rd["tan"]
		var nor: Vector3 = rd["normal"]
		var flow: float = rd["flow"]
		var r_hw: float = float(rd["half_w"])

		# Build continuous 560m-wide horizontal river sheet spanning horizon to horizon!
		var rst := SurfaceTool.new()
		rst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 140
		var x_start: float = pos.x - 280.0
		var x_end: float = pos.x + 280.0
		for si in range(segs):
			var u0: float = float(si) / float(segs)
			var u1: float = float(si + 1) / float(segs)
			var x0: float = lerpf(x_start, x_end, u0)
			var x1: float = lerpf(x_start, x_end, u1)
			var z0: float = _river_center_z(rd, x0)
			var z1: float = _river_center_z(rd, x1)
			var y0: float = _river_level(rd, x0)
			# Beside the road the sheet reaches into its banks
			var w0: float = r_hw + 2.6 * smoothstep(13.0, 22.0, absf(x0 - pos.x))
			var w1: float = r_hw + 2.6 * smoothstep(13.0, 22.0, absf(x1 - pos.x))
			var p00 := Vector3(x0, y0, z0 - w0)
			var p01 := Vector3(x0, y0, z0 + w0)
			var y1: float = _river_level(rd, x1)
			var p10 := Vector3(x1, y1, z1 - w1)
			var p11 := Vector3(x1, y1, z1 + w1)
			rst.set_normal(Vector3.UP); rst.set_uv(Vector2(0.0, u0 * 24.0 * flow)); rst.add_vertex(p00)
			rst.set_normal(Vector3.UP); rst.set_uv(Vector2(1.0, u0 * 24.0 * flow)); rst.add_vertex(p01)
			rst.set_normal(Vector3.UP); rst.set_uv(Vector2(1.0, u1 * 24.0 * flow)); rst.add_vertex(p11)
			rst.set_normal(Vector3.UP); rst.set_uv(Vector2(0.0, u0 * 24.0 * flow)); rst.add_vertex(p00)
			rst.set_normal(Vector3.UP); rst.set_uv(Vector2(1.0, u1 * 24.0 * flow)); rst.add_vertex(p11)
			rst.set_normal(Vector3.UP); rst.set_uv(Vector2(0.0, u1 * 24.0 * flow)); rst.add_vertex(p10)
		var rmi := MeshInstance3D.new()
		rmi.mesh = rst.commit()
		rmi.material_override = stream_mat
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rmi)
		if rd.has("bridge"):
			continue

		# Scenic wooden ford depth marker posts anchored to the ACTUAL visible riverbanks!
		var tz_safe: float = tang.z if absf(tang.z) >= 0.35 else (0.35 if tang.z >= 0.0 else -0.35)
		for side: float in [-1.0, 1.0]:
			var bank_base: Vector3 = pos + nor * (side * (ROAD_HALF_WIDTH + 1.15))
			var bank_rcz: float = _river_center_z(rd, bank_base.x)
			for z_sign: float in [-1.0, 1.0]:
				var target_z: float = bank_rcz + z_sign * (r_hw + 0.25)
				var t_shift: float = clampf((target_z - bank_base.z) / tz_safe, -16.0, 16.0)
				var post_p: Vector3 = bank_base + tang * t_shift
				var pm := MeshInstance3D.new()
				pm.mesh = post_m
				pm.material_override = post_mat
				pm.position = Vector3(post_p.x, pos.y + 0.82, post_p.z)
				add_child(pm)
			if _rock_scene:
				for rk_off: float in [16.0, 24.0, 34.0]:
					var rkp: Vector3 = pos + nor * (side * rk_off)
					var rk_rcz: float = _river_center_z(rd, rkp.x)
					var bank_side_z: float = 1.0 if randf() < 0.5 else -1.0
					var rk_z: float = rk_rcz + bank_side_z * (r_hw + randf_range(1.6, 4.2))
					var rk := _rock_scene.instantiate() as Node3D
					rk.position = Vector3(rkp.x, terrain_height(rkp.x, rk_z) - 0.35, rk_z)
					rk.rotation.y = randf() * TAU
					var sc: float = randf_range(0.95, 1.85)
					rk.scale = Vector3(sc, sc * 0.72, sc)
					add_child(rk)

		streams.append({ "pos": pos, "tan": tang, "normal": nor, "half_len": 3.55, "s": s })

	# Stage-specific rainwater puddles in VARIED shapes & sizes (narrow streaks, wide pools, irregular spots!)
	var all_puddles: Array[Dictionary] = [
		{ "f": 0.14, "lat": -2.4, "r": 2.1, "sx": 1.65, "sz": 0.85, "rot":  0.18, "seed": 1.3 },
		{ "f": 0.22, "lat":  1.8, "r": 3.4, "sx": 1.15, "sz": 1.25, "rot": -0.35, "seed": 3.7 },
		{ "f": 0.35, "lat": -1.5, "r": 4.2, "sx": 1.45, "sz": 0.90, "rot":  0.42, "seed": 6.1 },
		{ "f": 0.41, "lat":  2.2, "r": 2.3, "sx": 0.85, "sz": 1.50, "rot": -0.15, "seed": 8.4 },
		{ "f": 0.54, "lat": -1.2, "r": 3.8, "sx": 1.30, "sz": 1.05, "rot":  0.25, "seed": 11.2 },
		{ "f": 0.63, "lat": -2.1, "r": 2.8, "sx": 1.55, "sz": 0.78, "rot": -0.50, "seed": 14.6 },
		{ "f": 0.81, "lat":  1.5, "r": 3.5, "sx": 0.95, "sz": 1.40, "rot":  0.30, "seed": 17.9 },
		{ "f": 0.89, "lat": -1.8, "r": 2.0, "sx": 1.20, "sz": 1.10, "rot": -0.22, "seed": 21.3 },
	]
	var p_count: int = mini(int(spec["puddles"]), all_puddles.size())
	var puddle_specs: Array[Dictionary] = []
	for pi in range(p_count):
		puddle_specs.append(all_puddles[pi])
	if spec.has("puddle_at"):
		puddle_specs.clear()
		for e: Array in spec["puddle_at"]:
			puddle_specs.append(all_puddles[puddle_specs.size()].merged({ "f": e[0], "lat": e[1] }, true))

	for ps: Dictionary in puddle_specs:
		var ps_s: float = float(ps["f"]) * total_length
		var sp := sample_at_s(ps_s)
		var ppos: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * float(ps["lat"])
		# Never place puddles overlapping or right against any river ford!
		var near_river := false
		for rd: Dictionary in _river_defs:
			if absf(ps_s - float(rd["s"])) < 28.0 or absf(ppos.z - _river_center_z(rd, ppos.x)) < 20.0:
				near_river = true
				break
		if near_river or in_passage(ps_s, 8.0) or _near_split(ps_s) or ditches.any(func(d: float) -> bool: return _lap_dist(d, ps_s) < 16.0):
			continue
		var rad: float = float(ps["r"])
		var sx: float = float(ps.get("sx", 1.0))
		var sz: float = float(ps.get("sz", 1.0))
		var half := Vector2(rad * 1.25 * sx, rad * 1.25 * sz)
		var blobs := _make_puddle_blobs(float(ps["seed"]))
		var puddle_mat := ShaderMaterial.new()
		puddle_mat.shader = _puddle_shader
		puddle_mat.set_shader_parameter("blobs", blobs)
		puddle_mat.set_shader_parameter("half_size", half)
		_puddle_mats.append(puddle_mat)
		var pmi := MeshInstance3D.new()
		pmi.material_override = puddle_mat
		puddle_mat.render_priority = 1
		var pd_basis := _road_basis(sp).rotated(Vector3.UP, float(ps.get("rot", 0.0)))
		pmi.mesh = _drape(ppos, pd_basis, half, ps_s)
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pmi)
		puddles.append({ "pos": ppos, "radius": maxf(half.x, half.y), "half": half, "ax": pd_basis.x, "az": pd_basis.z, "blobs": blobs })

## Close to where the joker road leaves or joins: nothing may stand there.
func _near_split(s: float) -> bool:
	return joker != null and (_lap_dist(s, joker_from) < 30.0 or _lap_dist(s, joker_to) < 30.0)

## Tilts a flat decal so that it lies on the road.
func _road_basis(sp: Dictionary) -> Basis:
	var t: Vector3 = sp["tan"]
	var n: Vector3 = sp["normal"]
	var t3 := Vector3(t.x, float(sp["slope"]), t.z).normalized()
	var up := n.cross(t3).normalized()
	if up.y < 0.0:
		up = -up
	return Basis(t3, up, n)

## Height of the road mesh, distance from its center line (+ = side of the normal) and half road width close to s.
func _deck_at(x: float, z: float, s: float) -> Vector3:
	var ds: float = total_length / float(sample_n)
	var mid: int = int(s / ds)
	var best := INF
	var out := Vector3.ZERO
	for k in range(mid - int(14.0 / ds), mid + int(14.0 / ds) + 1):
		var i: int = clampi(k, 0, sample_n - 2) if is_rally_stage else posmod(k, sample_n)
		var j: int = (i + 1) % sample_n
		var a := Vector2(points[i].x, points[i].z)
		var ab := Vector2(points[j].x, points[j].z) - a
		var t: float = clampf((Vector2(x, z) - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var off: Vector2 = Vector2(x, z) - a - ab * t
		if off.length_squared() < best:
			best = off.length_squared()
			var lat: float = off.dot(Vector2(normals[i].x, normals[i].z))
			out = Vector3(lerpf(points[i].y, points[j].y, t) + lerpf(banks[i], banks[j], t) * lat, lat, lerpf(half_w[i], half_w[j], t))
	# In steep bends the two triangles of a road piece differ a little from that, so the real ones decide
	var top := -INF
	for k in range(mid - int(14.0 / ds), mid + int(14.0 / ds) + 1):
		var i: int = clampi(k, 0, sample_n - 2) if is_rally_stage else posmod(k, sample_n)
		if Vector2(points[i].x - x, points[i].z - z).length_squared() > 80.0:
			continue
		var j: int = (i + 1) % sample_n
		var here: float = (Vector3(x, 0, z) - points[i]).dot(normals[i]) / half_w[i]
		for m in range(ROAD_STRIPS.size() - 1):
			if here < ROAD_STRIPS[m] - 0.4 or here > ROAD_STRIPS[m + 1] + 0.4:
				continue
			var l0 := _road_corner(i, ROAD_STRIPS[m])
			var r0 := _road_corner(i, ROAD_STRIPS[m + 1])
			var l1 := _road_corner(j, ROAD_STRIPS[m])
			var r1 := _road_corner(j, ROAD_STRIPS[m + 1])
			for tri: Array in [[l0, l1, r1], [l0, r1, r0]]:
				var w: Vector3 = Geometry3D.get_triangle_barycentric_coords(Vector3(x, 0, z), _floor_of(tri[0]), _floor_of(tri[1]), _floor_of(tri[2]))
				if minf(w.x, minf(w.y, w.z)) >= -0.001:
					top = maxf(top, w.x * (tri[0] as Vector3).y + w.y * (tri[1] as Vector3).y + w.z * (tri[2] as Vector3).y)
	if top > -INF:
		out.x = top
	return out

func _floor_of(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)

## Flat thing on the road (puddle, mud, ice) as a fine net that follows every bump, so that the road never cuts
## through it. The vertex alpha fades out at the edge of the road, before curbs and shoulder.
func _drape(center: Vector3, axes: Basis, half: Vector2, s: float) -> ArrayMesh:
	var nx: int = ceili(half.x * 2.0 / 0.45)
	var nz: int = ceili(half.y * 2.0 / 0.45)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(nz + 1):
		for i in range(nx + 1):
			var uv := Vector2(float(i) / nx, float(j) / nz)
			var p: Vector3 = center + axes.x * ((uv.x * 2.0 - 1.0) * half.x) + axes.z * ((uv.y * 2.0 - 1.0) * half.y)
			var deck := _deck_at(p.x, p.z, s)
			st.set_uv(uv)
			st.set_color(Color(1, 1, 1, 1.0 - smoothstep(deck.z - 0.75, deck.z - 0.1, absf(deck.y))))
			st.add_vertex(Vector3(p.x, deck.x + ROAD_Y + 0.062, p.z))
	for j in range(nz):
		for i in range(nx):
			var k: int = j * (nx + 1) + i
			for q: int in [k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()

## Soft spots on the road: mud holes, sand drifts, ice plates and snow drifts cost grip and speed.
func _build_patches() -> void:
	patches.clear()
	var fixed: Array = spec.get("soft", []) # [share, surface, metres to the right]
	var count: int = int(spec["patches"]) if fixed.is_empty() else fixed.size()
	if count == 0:
		return
	var kinds: Array = BIOME_GROUND[spec["biome"]]["soft"]
	var sh := _shared_shader("""
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform vec3 blobs[4];
uniform vec2 half_size = vec2(3.0);
uniform vec3 lo : source_color;
uniform vec3 hi : source_color;
uniform float gloss = 0.0;
varying vec3 wpos;
// Integer noise: a sine based one rounds differently in neighbouring cells, which shows as hard edges on the ground
float hash(vec2 p) { uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777216.0; }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float edge = 10.0;
	for (int i = 0; i < 4; i++) { edge = smin(edge, length(d - blobs[i].xy) - blobs[i].z, 0.16); }
	float m = edge * min(half_size.x, half_size.y) + (vnoise(wpos.xz * 1.8) - 0.5) * 0.5;
	float body = 1.0 - smoothstep(-0.25, 0.12, m);
	float ripple = sin(wpos.x * 2.6 + wpos.z * 3.1 + vnoise(wpos.xz * 0.6) * 5.0) * 0.5 + 0.5;
	vec3 c = mix(lo, hi, clamp(ripple * 0.45 + vnoise(wpos.xz * 2.2) * 0.45 + smoothstep(0.0, 1.6, -m) * 0.25, 0.0, 1.0));
	float rim = smoothstep(-0.55, -0.1, m) * body;
	ALBEDO = mix(c, mix(hi * 1.1, lo * 0.55, step(0.5, gloss)), rim * 0.7);
	ALPHA = body * 0.97 * COLOR.a;
	ROUGHNESS = mix(0.95, 0.10, gloss);
}
""")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(spec["id"])) + 11
	for i in range(count):
		var s: float = lerpf(0.10, 0.90, (float(i) + rng.randf_range(0.3, 0.7)) / float(count)) * total_length
		if not fixed.is_empty():
			s = float(fixed[i][0]) * total_length
		if in_passage(s, 10.0) or _near_split(s) or _river_defs.any(func(rd: Dictionary) -> bool: return absf(float(rd["s"]) - s) < 30.0) or ditches.any(func(d: float) -> bool: return _lap_dist(d, s) < 18.0):
			continue
		var sp := sample_at_s(s)
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var pos: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * side * rng.randf_range(2.2, 3.4)
		if not fixed.is_empty():
			pos = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * float(fixed[i][2])
		if _is_near_puddle(pos, 2.0):
			continue
		var surface: int = int(kinds[i % kinds.size()]) if fixed.is_empty() else int(fixed[i][1])
		var half := Vector2(rng.randf_range(5.5, 7.5), rng.randf_range(3.6, 4.6)) # along x across
		var blobs := _make_puddle_blobs(rng.randf() * 50.0)
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("blobs", blobs)
		mat.set_shader_parameter("half_size", half)
		mat.set_shader_parameter("lo", SURFACE_TONES[surface][0])
		mat.set_shader_parameter("hi", SURFACE_TONES[surface][1])
		mat.set_shader_parameter("gloss", 1.0 if surface == 8 or surface == 6 else 0.0)
		var mi := MeshInstance3D.new()
		var flat := _road_basis(sp)
		mi.mesh = _drape(pos, flat, half, s)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		patches.append({ "pos": pos, "radius": half.x, "half": half, "ax": flat.x, "az": flat.z, "blobs": blobs, "surface": surface, "s": s, "side": side })

## Solid obstacles at the road edge (collision_posts) and things that fly away when hit (knockables), per biome.
func _build_rally_obstacles() -> void:
	var biome: String = spec["biome"]
	var boulder_n: int = int(spec["boulders"])
	var prop_n: int = int(spec["props"])
	var rng := RandomNumberGenerator.new()
	rng.seed = (4201 + endurance_seed * 37 + endurance_difficulty * 777) if is_endurance_stage else (4201 + int(spec["legacy"]) * 777 if spec.has("legacy") else hash(str(spec["id"])))

	var rock_parts := _get_mesh_parts("res://assets/models/prop_boulder.glb")
	var solid := "log" if biome == "sonnenwald" or biome == "regenwald" else ("ice" if biome == "schneenacht" else "rock")
	var mat_rock := HazardLook.make_material(HazardLook.LIGHT, HazardLook.SIGNAL_YELLOW, -0.30, 0.52, 0.13, 8)
	var mat_log := HazardLook.make_material(Color("#E2BE8C"), HazardLook.SIGNAL, -0.42, 0.42)
	var mat_ice := HazardLook.make_material(Color("#BFE8FF"), HazardLook.SIGNAL, -0.22, 0.20, 0.12)
	# 1. Static solid obstacles sitting along outer/shoulder hazards (registered in collision_posts!)
	for bi in range(boulder_n):
		var s: float = lerpf(0.14, 0.86, float(bi + 0.5) / float(maxi(boulder_n, 1))) * total_length
		# Avoid blocking stream crossings or checkpoints directly
		var too_close := false
		for st_d: Dictionary in streams:
			if absf(s - float(st_d["s"])) < 14.0:
				too_close = true
		for cp_d: Dictionary in checkpoints:
			if absf(s - float(cp_d["s"])) < 11.0:
				too_close = true
		for pt: Dictionary in patches:
			if absf(s - float(pt["s"])) < 16.0:
				too_close = true
		if too_close:
			continue
		var sp := sample_at_s(s)
		var pos: Vector3 = sp["pos"]
		var nor: Vector3 = sp["normal"]
		var side: float = 1.0 if (bi % 2 == 0) else -1.0
		var wider: float = float(sp["hw"]) - ROAD_HALF_WIDTH
		var lat: float = side * ((rng.randf_range(3.2, 5.2) if is_climb() else rng.randf_range(5.4, 7.6)) + wider) # rockfall on mountain roads, else right on road edge / shoulder!
		var bpos: Vector3 = pos + nor * lat
		if _is_near_puddle(bpos, 2.4) and not _is_near_puddle(pos - nor * lat, 2.4):
			side = -side # never half inside a puddle
			bpos = pos - nor * lat
		var scale_f: float = rng.randf_range(0.95, 1.40)
		var rot: float = rng.randf() * TAU
		if in_passage(s, 10.0):
			continue
		var info := { "pos": bpos, "radius": 1.05 * scale_f, "height": 1.9 * scale_f, "kind": "BOULDER", "side": 1 if side > 0.0 else -1, "s": s, "hit": "wood" if solid == "log" else solid }
		var rk := MeshInstance3D.new()
		if solid == "log":
			# Fallen trunk, slanted across the edge of the road: three round posts match its length
			bpos = pos + nor * side * ((5.4 if is_climb() else 7.3) + wider)
			var dir: Vector3 = nor.rotated(Vector3.UP, rng.randf_range(-0.45, 0.45))
			rk.mesh = SceneryKit.mesh("log")
			rk.material_override = mat_log
			rk.basis = Basis(Vector3.UP.cross(dir).normalized(), dir, Vector3.UP) * Basis.from_scale(Vector3(1.15, 1.0, 1.15))
			rk.position = bpos + Vector3(0, ROAD_Y + 0.46, 0)
			for k: float in [-1.15, 1.15]:
				collision_posts.append({ "pos": bpos + dir * k, "radius": 0.52, "height": 1.0, "hit": "wood" })
			info["pos"] = bpos
			info["radius"] = 0.55
			info["height"] = 1.0
		elif solid == "ice":
			rk.mesh = SceneryKit.mesh("ice")
			rk.material_override = mat_ice
			rk.rotation.y = rot
			rk.scale = Vector3(1.0, 1.05, 1.0) * scale_f
			rk.position = bpos + Vector3(0.0, ROAD_Y + 0.66 * scale_f, 0.0)
		elif not rock_parts.is_empty():
			# Main rock only, squeezed to a round shape so that it looks as wide as it collides
			rk.mesh = rock_parts[0]["mesh"] as Mesh
			rk.material_override = mat_rock
			rk.position = bpos + Vector3(0.0, ROAD_Y + 0.50 * scale_f, 0.0)
			rk.rotation.y = rot
			rk.scale = Vector3(0.52, 0.95, 0.80) * scale_f
		add_child(rk)
		collision_posts.append(info)

	# 2. Knockable things (scatter dramatically when hit!)
	var loose: Array = { "sonnenwald": ["hay", "tires"], "regenwald": ["crate", "tires"], "wueste": ["barrel", "barrel"], "schneenacht": ["cone", "barrel"], "lissabon": ["tires", "cone"] }[biome]
	if not is_rally_stage:
		loose = ["tires", "cone"]
	for pi in range(prop_n):
		var s: float = lerpf(0.10, 0.92, float(pi + 0.35) / float(maxi(prop_n, 1))) * total_length
		var near_step: bool = is_rally_stage == false and (spec["bumps"] as Array).any(func(b: Array) -> bool: return _lap_dist(float(b[0]) * total_length, s) < 16.0)
		var sp_p := sample_at_s(s)
		var side_p: float = -1.0 if (pi % 2 == 0) else 1.0
		# On circuits they line the track limits, rivals would clear them away otherwise
		var lat_p: float = side_p * ((rng.randf_range(4.2, 8.2) if is_rally_stage else rng.randf_range(7.9, 9.4)) + float(sp_p["hw"]) - ROAD_HALF_WIDTH)
		if _near_split(s) or near_step or in_passage(s, 6.0):
			continue
		_add_knockable(str(loose[pi % loose.size()]), (sp_p["pos"] as Vector3) + (sp_p["normal"] as Vector3) * lat_p, atan2((sp_p["tan"] as Vector3).x, (sp_p["tan"] as Vector3).z), pi)

	# 3. Markers where the guard rail is missing
	for part: Dictionary in open_parts:
		var s: float = cum_len[part["a"]] + 9.0
		while s < cum_len[part["b"]] - 5.0:
			var q := sample_at_s(s)
			var p: Vector3 = (q["pos"] as Vector3) + (q["normal"] as Vector3) * float(part["side"]) * (float(q["hw"]) + SHOULDER - 0.2)
			_add_knockable("pole_" + str(spec["biome"]), p, 0.0, 0)
			s += 11.0

var _loose_meshes: Dictionary = {}

func _add_knockable(kind: String, pos: Vector3, yaw: float, variant: int) -> void:
	if _loose_meshes.is_empty():
		var barrel := CylinderMesh.new()
		barrel.top_radius = 0.44
		barrel.bottom_radius = 0.44
		barrel.height = 1.12
		barrel.radial_segments = 14
		var tire := TorusMesh.new()
		tire.inner_radius = 0.26
		tire.outer_radius = 0.66
		tire.rings = 14
		tire.ring_segments = 8
		_loose_meshes = {
			"barrel": barrel, "tires": tire,
			"barrel_a": HazardLook.make_material(HazardLook.SIGNAL, HazardLook.LIGHT, -0.17, 0.17),
			"barrel_b": HazardLook.make_material(HazardLook.SIGNAL_YELLOW, HazardLook.LIGHT, -0.17, 0.17),
			"tire_low": HazardLook.make_material(HazardLook.SIGNAL, HazardLook.SIGNAL, 0.0, 0.0),
			"tire_top": HazardLook.make_material(HazardLook.LIGHT, HazardLook.LIGHT, 0.0, 0.0),
			"hay": HazardLook.make_material(Color("#F0C860"), HazardLook.SIGNAL, 0.66, 0.90, 0.09),
			"crate": HazardLook.make_material(Color("#E8C79A"), HazardLook.SIGNAL, -0.16, 0.16, 0.10),
			"cone": HazardLook.make_material(HazardLook.SIGNAL, HazardLook.LIGHT, -0.08, 0.14, 0.07),
		}
	var base_y: float = pos.y + ROAD_Y
	var root := Node3D.new()
	var lift := 0.56 # center above the road when standing
	var rest := 0.44 # center above the road when lying
	var radius := 0.62
	if kind == "tires":
		lift = 0.24
		rest = 0.24
		radius = 0.68
		for tk in range(3):
			var tm := MeshInstance3D.new()
			tm.mesh = _loose_meshes["tires"]
			tm.material_override = _loose_meshes["tire_top" if tk == 1 else "tire_low"]
			tm.position = Vector3(0.0, float(tk) * 0.30, 0.0)
			root.add_child(tm)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = _loose_meshes["barrel"] if kind == "barrel" else SceneryKit.mesh(kind)
		mi.material_override = _loose_meshes.get(("barrel_a" if variant % 4 == 0 else "barrel_b") if kind == "barrel" else kind)
		if kind == "hay":
			mi.position.y = -0.78 # the model stands on the ground, the node is its center
			lift = 0.78
			rest = 0.72
			radius = 0.85
		elif kind.begins_with("pole"):
			mi.material_override = SceneryKit.paint_material()
			rest = 0.12
			radius = 0.16
		elif kind == "cone":
			lift = 0.50
			rest = 0.30
			radius = 0.42
		root.add_child(mi)
	root.position = Vector3(pos.x, base_y + lift, pos.z)
	root.rotation.y = yaw + float(variant % 5) * 0.35
	add_child(root)
	knockables.append({
		"node": root, "home": root.transform, "pos": pos, "floor_y": base_y + rest, "radius": radius, "kind": "cone" if kind.begins_with("pole") else kind, "light": kind.begins_with("pole"),
		"hit": false, "settled": false, "vel": Vector3.ZERO, "ang_vel": Vector3.ZERO,
	})

## Painted jumps, water ditch, concrete chicanes and the joker sign of a circuit.
func _build_circuit_furniture() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in spec["bumps"]:
		var mid: float = float(b[0]) * total_length
		for row: Array in [[-float(b[2]), 1.3], [-0.6, 1.2]]: # foot of the jump and its edge
			for c in range(12):
				st.set_color(HazardLook.SIGNAL_YELLOW if c % 2 == 0 else HazardLook.BLACK)
				var lat0: float = (float(c) - 6.0) * 1.1
				_add_road_quad(st, mid + float(row[0]), mid + float(row[0]) + float(row[1]), lat0, lat0 + 1.1, ROAD_Y + 0.05)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.7
	if not (spec["bumps"] as Array).is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = paint
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	_build_ditch_water()

	var mat_block := HazardLook.make_material(HazardLook.LIGHT, HazardLook.SIGNAL, 0.30, 0.72, 0.09)
	for b: Dictionary in blocks:
		var sp := sample_at_s(float(b["s"]))
		for k in range(3):
			var pos: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * (float(b["side"]) * (4.4 + float(k) * 2.35))
			var bm := MeshInstance3D.new()
			bm.mesh = SceneryKit.mesh("block")
			bm.material_override = mat_block
			bm.position = pos + Vector3(0, ROAD_Y, 0)
			bm.rotation.y = atan2((sp["tan"] as Vector3).x, (sp["tan"] as Vector3).z)
			add_child(bm)
			for e: float in [-0.62, 0.62]:
				collision_posts.append({ "pos": pos + (sp["normal"] as Vector3) * e, "radius": 0.58, "height": 1.15, "hit": "rock" })

	if joker != null:
		# Sign in the wedge where both roads have separated
		var js := 10.0
		while js < joker.total_length * 0.5:
			var p: Vector3 = joker.sample_at_s(js)["pos"]
			if _line_closest(p.x, p.z).x > 26.0 * 26.0:
				break
			js += 1.0
		var jp: Vector3 = joker.sample_at_s(js)["pos"]
		var mq := _query_line(jp)
		var mid: Vector3 = (jp + (mq["pos"] as Vector3)) * 0.5
		var back: Vector3 = -(joker.sample_at_s(js)["tan"] as Vector3) - (mq["tan"] as Vector3)
		var sign_node := Node3D.new()
		sign_node.position = mid + Vector3(0, 0.0, 0)
		sign_node.rotation.y = atan2(back.x, back.z)
		add_child(sign_node)
		var board := BoxMesh.new()
		board.size = Vector3(6.2, 2.0, 0.25)
		var bi := MeshInstance3D.new()
		bi.mesh = board
		bi.material_override = BauhausPalette.make_emissive(HazardLook.SIGNAL_YELLOW, 0.5, 0.6)
		bi.position = Vector3(0, 3.6, 0)
		sign_node.add_child(bi)
		for x: float in [-2.5, 2.5]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.25, 4.6, 0.25)
			leg.mesh = lm
			leg.material_override = BauhausPalette.make_matte(HazardLook.BLACK, 0.8, 0.0)
			leg.position = Vector3(x, 1.0, 0)
			sign_node.add_child(leg)
		var txt := Label3D.new()
		txt.text = "JOKER"
		txt.font_size = 240
		txt.pixel_size = 0.0072
		txt.modulate = HazardLook.BLACK
		txt.outline_size = 0
		txt.position = Vector3(0, 3.6, 0.16)
		sign_node.add_child(txt)

## Level water across the lowered road.
func _build_ditch_water() -> void:
	for d: float in ditches:
		var sp := sample_at_s(d)
		var y: float = (sp["pos"] as Vector3).y + ROAD_Y + 0.13
		var t: Vector3 = sp["tan"]
		var n: Vector3 = sp["normal"]
		var o := Vector3((sp["pos"] as Vector3).x, y, (sp["pos"] as Vector3).z)
		var w := SurfaceTool.new()
		w.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v: Array in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			w.set_normal(Vector3.UP)
			w.set_uv(Vector2(0.5 + 0.5 * v[0], 0.5 + 0.5 * v[1]))
			w.add_vertex(o + t * (float(v[0]) * DITCH_HALF * 1.1) + n * (float(v[1]) * WALL_HALF_WIDTH))
		var wm := ShaderMaterial.new()
		wm.shader = _water_shader
		var wi := MeshInstance3D.new()
		wi.mesh = w.commit()
		wi.material_override = wm
		wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wi)

## Flat piece of paint following the road surface (height, slope and banking).
func _add_road_quad(st: SurfaceTool, s0: float, s1: float, lat0: float, lat1: float, y: float) -> void:
	var ds: float = total_length / float(sample_n - 1 if is_rally_stage else sample_n) # cut where the road bends, or a crest would cover it
	var from: float = s0
	while from < s1 - 0.01:
		var to: float = minf((floorf(from / ds + 0.001) + 1.0) * ds, s1)
		var c: Array[Vector3] = []
		for e: Array in [[from, lat0], [from, lat1], [to, lat1], [to, lat0]]:
			var sp := sample_at_s(float(e[0]))
			c.append((sp["pos"] as Vector3) + (sp["normal"] as Vector3) * float(e[1]) + Vector3(0, y, 0))
		_add_quad_up(st, c[0], c[1], c[2], c[3])
		from = to

func _build_fixed_pacenotes() -> void:
	# Precompute FIXED, IMMUTABLE co-driver notes directly from track geometry ONCE!
	# Labels NEVER flicker or change depending on car speed or lateral position.
	pacenotes.clear()
	if not is_rally_stage:
		return

	# 1. Fixed corner segments grouped by contiguous turn sign
	var i := 4
	while i < sample_n - 4:
		var c: float = curvatures[i]
		if absf(c) < 0.020:
			i += 1
			continue
		var dir_sign: int = 1 if c > 0.0 else -1
		var start_i: int = i
		var peak_abs: float = absf(c)
		while i < sample_n - 4 and signf(curvatures[i]) == float(dir_sign) and absf(curvatures[i]) >= 0.016:
			peak_abs = maxf(peak_abs, absf(curvatures[i]))
			i += 1
		var end_i: int = i
		if end_i - start_i < 3:
			continue

		var grade := 5
		var label_prefix := "LEICHTE"
		if peak_abs >= 0.064:
			grade = 1
			label_prefix = "HAARNADEL"
		elif peak_abs >= 0.045:
			grade = 2
			label_prefix = "SCHARFE"
		elif peak_abs >= 0.030:
			grade = 3
			label_prefix = "MITTEL"

		var side_word := "RECHTS" if dir_sign > 0 else "LINKS"
		var fixed_txt: String = "%s %s" % [label_prefix, side_word] if grade != 3 else "%s %s" % [side_word, label_prefix]
		pacenotes.append({
			"kind": "TURN",
			"dir": dir_sign,
			"grade": grade,
			"label": fixed_txt,
			"s": cum_len[start_i],
			"s_end": cum_len[mini(end_i, sample_n - 1)],
		})

	# 2. Fixed stream ford warnings
	for st_d: Dictionary in streams:
		var s_st: float = float(st_d["s"])
		pacenotes.append({
			"kind": "WATER", "dir": 0, "grade": 0, "label": "BACH",
			"s": s_st, "s_end": s_st + 8.0,
		})

	# 3. Fixed static obstacle hazard warnings (explicitly LEFT or RIGHT side of the lane!)
	for post_d: Dictionary in collision_posts:
		if str(post_d.get("kind", "")) == "BOULDER":
			var sb: float = float(post_d.get("s", 0.0))
			var obs_side: int = int(post_d.get("side", 1))
			var obs_txt: String = "HINDERNIS RECHTS" if obs_side > 0 else "HINDERNIS LINKS"
			pacenotes.append({
				"kind": "ROCK", "dir": obs_side, "grade": 0, "label": obs_txt,
				"s": sb, "s_end": sb + 5.0,
			})

	for pt: Dictionary in patches:
		var sp: float = float(pt["s"])
		pacenotes.append({ "kind": "ROCK", "dir": int(pt["side"]), "grade": 0, "label": SOFT_NAMES[pt["surface"]], "s": sp, "s_end": sp + 5.0 })

	for p: Dictionary in passages:
		var from: float = float(p["s"]) - float(p["half"])
		pacenotes.append({ "kind": "NARROW", "dir": 0, "grade": 0, "label": "BRÜCKE" if p["kind"] == "bridge" else "ORTSDURCHFAHRT", "s": from, "s_end": from + 5.0 })

	for nw: Vector2 in narrows:
		pacenotes.append({ "kind": "NARROW", "dir": 0, "grade": 0, "label": "ENGSTELLE", "s": nw.x, "s_end": nw.x + 5.0 })

	# 4. Crests & steep descents
	for cs: float in crests:
		pacenotes.append({ "kind": "CREST", "dir": 0, "grade": 0, "label": "SPRUNG", "s": cs - 8.0, "s_end": cs + 4.0 })
	var k := 4
	while k < sample_n - 4:
		var k0: int = k
		while k < sample_n - 4 and slopes[k] < -0.17:
			k += 1
		if k > k0 and cum_len[k] - cum_len[k0] > 28.0:
			pacenotes.append({ "kind": "DOWN", "dir": 0, "grade": 0, "label": "STEIL BERGAB", "s": cum_len[k0], "s_end": cum_len[k0] + 6.0 })
		k += 1
	k = 4
	while is_climb() and k < sample_n - 4:
		var k0: int = k
		var top_slope := 0.0
		while k < sample_n - 4 and slopes[k] > 0.20:
			top_slope = maxf(top_slope, slopes[k])
			k += 1
		if k > k0 and cum_len[k] - cum_len[k0] > 28.0:
			pacenotes.append({ "kind": "UP", "dir": 0, "grade": 0, "label": "STEILRAMPE %d%%" % int(roundf(top_slope * 100.0)), "s": cum_len[k0], "s_end": cum_len[k0] + 6.0 })
		k += 1

	pacenotes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["s"]) < float(b["s"])
	)

## Returns the FIXED immutable upcoming co-driver note (ONLY distance counts down; type/label NEVER changes!)
func query_upcoming_pacenote(s: float, _speed: float) -> Dictionary:
	if pacenotes.is_empty():
		return { "active": false }
	const LOOK_AHEAD := 110.0
	for pn: Dictionary in pacenotes:
		var s_start: float = float(pn["s"])
		var s_end: float = float(pn["s_end"])
		if s <= s_end and (s_start - s) <= LOOK_AHEAD:
			var dist_val: int = maxi(int(roundf(s_start - s)), 0)
			return {
				"active": true,
				"kind": str(pn["kind"]),
				"dir": int(pn["dir"]),
				"grade": int(pn["grade"]),
				"label": str(pn["label"]),
				"dist": dist_val,
			}
	return { "active": false }

func _place_scenic_props() -> void:
	var g_prof: Dictionary = GraphicsSettings.get_profile()
	var veg_shadow: bool = bool(g_prof.get("veg_shadow", false))
	var tree_scale: float = float(g_prof.get("tree_scale", 1.0))
	var biome: String = scenario.id # the menu shows its circuit in every biome
	var is_climb: bool = str(spec["kind"]) == "hill"
	var snow_from: float = float(spec.get("snow_line", -INF if biome == "schneenacht" else INF))
	var stands := _place_village()
	if is_climb:
		_build_height_boards()
		mountain_view = MountainView.new()
		add_child(mountain_view)
		mountain_view.setup(_bounds, points[-1].y, spec["biome"], float(spec["cliff"]), hash(str(spec["id"])))

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026 + hash(str(spec["id"])) % 10000
	var area := _bounds.grow_individual(68.0, 55.0, 68.0, 35.0)
	var size_f: float = clampf(area.get_area() / 105000.0, 0.8, 2.6)
	var sets: Dictionary = {} # kind -> Array[Transform3D]
	_keep_off.clear()
	fixed_crowds.clear()
	for e: StageEnd in ends:
		e.furnish(sets)
	for p: Dictionary in passages:
		if p["kind"] == "village":
			_line_with_houses(sets, p)
	for rd: Dictionary in _river_defs:
		if rd.get("bridge", "") == "lane":
			var x: float = (rd["pos"] as Vector3).x + 17.0
			_put(sets, "van", Vector3(x, _river_level(rd, x), _river_center_z(rd, x)), PI * 0.5, Vector3.ONE)

	# 1. Forest (or palms & rock towers in the desert)
	var birch_prob: float = scenario.birch_ratio
	var density: float = scenario.tree_density_mult if biome != "wueste" else 0.42
	var target: int = maxi(int(220.0 * tree_scale * density * size_f), 30)
	var placed := 0
	for _attempt in range(target * 6):
		if placed >= target:
			break
		var x: float = rng.randf_range(area.position.x, area.end.x)
		var z: float = rng.randf_range(area.position.y, area.end.y)
		var info := _closest_track_dist_y(x, z)
		var d: float = float(info["d"])
		if _in_river(x, z) or float(info["clear"]) < 15.5 or (sin(x * 0.075 + 0.5) * cos(z * 0.085 - 0.2) < -0.25 and d < 30.0):
			continue
		var y: float = _ground_height(x, z, info) - 0.12
		# The forest gets thinner towards the top of a mountain
		if is_climb and biome != "regenwald" and rng.randf() < smoothstep(points[-1].y * 0.35, points[-1].y * 0.95, y) * 0.85:
			continue
		var roll: float = rng.randf()
		var kind := "pine"
		var sc: float = rng.randf_range(0.80, 1.52)
		match biome:
			"wueste":
				kind = "palm" if roll < 0.85 else "argan"
				sc = rng.randf_range(0.8, 1.35)
			"lissabon":
				kind = "laranja" if roll < 0.7 else "pine"
			"regenwald":
				kind = "oak" if roll < 0.55 else "pine"
			_:
				kind = "birch" if roll < birch_prob else "pine"
		if y > snow_from:
			kind += "_snow"
		_put(sets, kind, Vector3(x, y, z), rng.randf() * TAU, Vector3(sc, sc * rng.randf_range(0.92, 1.18), sc))
		placed += 1

	# 2. Rocks
	var rocks: int = maxi(int(56.0 * float(g_prof.get("rock_scale", 1.0)) * scenario.rock_density_mult * size_f), 10)
	placed = 0
	for _attempt in range(rocks * 7):
		if placed >= rocks:
			break
		var x: float = rng.randf_range(area.position.x, area.end.x)
		var z: float = rng.randf_range(area.position.y, area.end.y)
		var info := _closest_track_dist_y(x, z)
		var d: float = float(info["d"])
		if _in_river(x, z) or float(info["clear"]) < 14.5 or d > 58.0:
			continue
		var sc: float = rng.randf_range(0.75, 1.75)
		var y: float = _ground_height(x, z, info) - 0.22
		_put(sets, "rock_snow" if y > snow_from else "rock", Vector3(x, y, z), rng.randf() * TAU, Vector3(sc, sc * rng.randf_range(0.75, 1.15), sc))
		placed += 1

	# 3. What makes the biome unmistakable
	var per_km: float = total_length / 1000.0
	match biome:
		"sonnenwald":
			_scatter(sets, rng, "farm", int(4.0 * per_km) + 1, 30.0, 46.0, 1.0, 1.25)
			_scatter(sets, rng, "stuga", int(7.0 * per_km) + 1, 21.0, 38.0, 1.0, 1.2)
			_scatter(sets, rng, "elk", int(5.0 * per_km) + 1, 18.0, 32.0, 0.9, 1.1)
			_scatter(sets, rng, "maypole", int(2.0 * per_km) + 1, 20.0, 30.0, 1.0, 1.15)
			_scatter(sets, rng, "logs", int(6.0 * per_km) + 1, 16.5, 26.0, 1.0, 1.2)
			_line_up(sets, "elk_sign", 260.0, 13.6)
			_scatter(sets, rng, "hay", int(34.0 * per_km), 17.0, 40.0, 0.95, 1.2)
			if not is_climb:
				_fences(sets, 0.5)
			else:
				_fences(sets, 0.25)
		"regenwald":
			_scatter(sets, rng, "fern", int(150.0 * per_km * tree_scale), 13.2, 24.0, 0.8, 1.7)
			_scatter(sets, rng, "gorse", int(70.0 * per_km * tree_scale), 14.5, 30.0, 0.8, 1.5)
			_scatter(sets, rng, "sheep", int(46.0 * per_km), 17.0, 34.0, 0.95, 1.2)
			_scatter(sets, rng, "cottage", int(5.0 * per_km) + 1, 24.0, 40.0, 1.0, 1.2)
			_scatter(sets, rng, "castle", 1 + int(0.8 * per_km), 34.0, 52.0, 1.0, 1.3)
			_scatter(sets, rng, "phonebox", int(2.0 * per_km) + 1, 15.0, 17.0, 1.0, 1.1)
			_fences(sets, 0.45, "stonewall")
			for rd: Dictionary in _river_defs:
				if rd.has("bridge"):
					continue
				var side: float = 1.0 if int(float(rd["s"])) % 2 == 0 else -1.0
				var p: Vector3 = (rd["pos"] as Vector3) + (rd["normal"] as Vector3) * (side * 19.0)
				var z_mid: float = _river_center_z(rd, p.x)
				if _min_dist_to_track(p.x, z_mid) > 13.5:
					_put(sets, "bridge", Vector3(p.x, _river_level(rd, p.x) - 0.1, z_mid), 0.0, Vector3.ONE)
		"wueste":
			_scatter(sets, rng, "kasbah", int(3.0 * per_km) + 1, 27.0, 44.0, 0.9, 1.2)
			_scatter(sets, rng, "mesa", int(12.0 * per_km), 30.0, 60.0, 0.8, 1.9)
			_scatter(sets, rng, "arch", int(2.0 * per_km) + 1, 21.0, 34.0, 0.9, 1.3)
			_scatter(sets, rng, "berber", int(5.0 * per_km) + 1, 19.0, 30.0, 1.0, 1.25)
			_scatter(sets, rng, "camel", int(9.0 * per_km) + 2, 17.0, 32.0, 0.9, 1.1)
			_scatter(sets, rng, "goat", int(14.0 * per_km), 16.0, 28.0, 0.9, 1.15)
		"lissabon": # only behind the menu, see CityTrack for the real town
			for kind: String in CityTrack.BACK:
				_scatter(sets, rng, kind, int(26.0 * per_km), 24.0, 52.0, 1.0, 1.15)
			_scatter(sets, rng, "igreja", 1, 30.0, 40.0, 1.0, 1.0)
		"schneenacht":
			_scatter(sets, rng, "hut", int(3.0 * per_km) + 1, 22.0, 40.0, 1.0, 1.25)
			_scatter(sets, rng, "rorbu", int(5.0 * per_km) + 1, 20.0, 36.0, 1.0, 1.2)
			_scatter(sets, rng, "stave", 1 + int(0.8 * per_km), 26.0, 40.0, 0.95, 1.15)
			_scatter(sets, rng, "reindeer", int(11.0 * per_km) + 2, 17.0, 32.0, 0.95, 1.15)
			_scatter(sets, rng, "cairn", int(7.0 * per_km), 15.5, 24.0, 0.9, 1.3)
			_line_up(sets, "lantern", 46.0, 13.0)
	if not is_rally_stage:
		_line_up(sets, "floodlight", 62.0 if biome == "schneenacht" else 125.0, 15.5)

	for kind: String in sets:
		_add_in_slices(_scenery_parts(kind), sets[kind], veg_shadow or kind in BUILDINGS)

	crowd = Crowd.new() # last, the spectators keep clear of everything that stands around
	add_child(crowd)
	crowd.setup(self, biome, stands, clampf(tree_scale, 0.6, 1.0), sets)

func _in_river(x: float, z: float) -> bool:
	return _river_defs.any(func(rd: Dictionary) -> bool: return absf(z - _river_center_z(rd, x)) < 8.5)

func _scenery_parts(kind: String) -> Array[Dictionary]:
	var files := { "pine": "prop_pine", "birch": "prop_birch", "rock": "prop_boulder" }
	var base: String = kind.trim_suffix("_snow")
	if not files.has(base):
		return SceneryKit.parts(kind)
	var parts := _get_mesh_parts("res://assets/models/%s.glb" % files[base])
	return SceneryKit.snowy(parts, kind) if kind != base else parts

## Houses on both sides of the road, close behind the wall, on terraces. The ground itself lies lower there.
func _line_with_houses(sets: Dictionary, p: Dictionary) -> void:
	var kinds: Array = StageEnd.VILLAGES[scenario.id]["row"]
	var s0: float = float(p["s"]) - float(p["half"])
	var placed: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var s: float = s0
		var k: int = 0 if side < 0.0 else 1
		while s < s0 + float(p["half"]) * 2.0 - 5.0:
			var people: bool = k == 2
			var kind: String = kinds[k % kinds.size()]
			k += 1
			var box := AABB(Vector3(-3.0, 0, -1.6), Vector3(6.0, 1.0, 3.2)) if people else SceneryKit.mesh(kind).get_aabb()
			var wide: float = box.size.x + 1.0
			var at: float = s + wide * 0.5
			var q := sample_at_s(at)
			s += wide + 0.8
			if s > s0 + float(p["half"]) * 2.0 + 4.0:
				break
			var nor: Vector3 = (q["normal"] as Vector3) * -side # towards the road
			var along: Vector3 = Vector3.UP.cross(nor)
			var lat: float = barrier_at(clampi(cum_len.bsearch(at), 0, sample_n - 1), side) + 1.0
			var yaw: float = atan2(nor.x, nor.z)
			var mid: Vector3 = (q["pos"] as Vector3) - nor * (lat + box.size.z * 0.5)
			_put(sets, "plinth", mid + Vector3(0, -1.75, 0), yaw, Vector3(wide, 3.6, box.size.z + 0.6))
			if people:
				var spots: Array[Vector3] = []
				for i in range(7):
					spots.append(mid + along * (float(i) * 0.85 - 2.55) + nor * (0.9 * sin(float(i) * 2.3)) + Vector3(0, 0.07, 0))
				fixed_crowds.append(spots)
			else:
				var c: Vector3 = box.get_center()
				_put(sets, kind, mid - along * c.x - nor * c.z + Vector3(0, 0.05, 0), yaw, Vector3.ONE)
			placed.append(Vector3(mid.x, mid.z, maxf(wide, box.size.z) * 0.5 + 1.5))
	for e: float in [s0 + 1.0, s0 + float(p["half"]) * 2.0 - 1.0]:
		var q := sample_at_s(e)
		var t: Vector3 = q["tan"]
		_put(sets, "bunting", q["pos"], atan2(t.x, t.z), Vector3((float(q["hw"]) + 2.1) / 6.0, 1.0, 1.0))
	_keep_off.append_array(placed)

func _put(sets: Dictionary, kind: String, pos: Vector3, yaw: float, size: Vector3) -> void:
	for o: Vector3 in _keep_off:
		if Vector2(pos.x - o.x, pos.z - o.y).length() < o.z + 2.0:
			return
	if not sets.has(kind):
		sets[kind] = [] as Array[Transform3D]
	(sets[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), pos))

const BUILDINGS: Array[String] = ["plinth", "service_a", "service_b", "service_c", "van", "farm", "stuga", "maypole", "logs", "cottage", "castle", "phonebox", "mesa", "arch", "kasbah", "berber", "hut", "rorbu", "stave", "bloco_a", "bloco_b", "bloco_c", "igreja"]

## Random spots beside the road, turned towards it.
func _scatter(sets: Dictionary, rng: RandomNumberGenerator, kind: String, count: int, near: float, far: float, sc_min: float, sc_max: float) -> void:
	for i in range(count):
		for _try in range(4):
			var sp := sample_at_s(total_length * (float(i) + rng.randf()) / float(count))
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var lat: float = rng.randf_range(near, far)
			var p: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * side * lat
			if (is_climb() or kind in ["stuga", "cottage", "kasbah", "berber", "rorbu", "stave", "maypole", "logs"]) and _is_steep(p.x, p.z):
				continue
			if _min_dist_to_track(p.x, p.z) < minf(near, 20.0) - 0.3 or _river_defs.any(func(rd: Dictionary) -> bool: return absf(p.z - _river_center_z(rd, p.x)) < 11.0):
				continue
			var nor: Vector3 = (sp["normal"] as Vector3) * -side
			var big: bool = kind in BUILDINGS
			var sink: float = 0.9 if kind == "mesa" or kind == "arch" else (0.35 if big else 0.1)
			_put(sets, kind, Vector3(p.x, terrain_height(p.x, p.z) - sink, p.z), atan2(nor.x, nor.z) + rng.randf_range(-0.5, 0.5) * (1.0 if big else 6.0), Vector3.ONE * rng.randf_range(sc_min, sc_max))
			break

## Evenly spaced along the road on alternating sides.
func _line_up(sets: Dictionary, kind: String, step: float, lat: float) -> void:
	var n: int = int(total_length / step)
	for i in range(n):
		var sp := sample_at_s((float(i) + 0.5) * total_length / float(n))
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var p: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * side * lat
		if _min_dist_to_track(p.x, p.z) < lat - 0.6:
			continue
		var nor: Vector3 = (sp["normal"] as Vector3) * -side
		_put(sets, kind, Vector3(p.x, maxf(terrain_height(p.x, p.z), (sp["pos"] as Vector3).y - 2.0) - 0.1, p.z), atan2(nor.x, nor.z), Vector3.ONE)

func _fences(sets: Dictionary, share: float, kind: String = "fence") -> void:
	for side: float in [-1.0, 1.0]:
		var s := 20.0
		while s < total_length - 20.0:
			s += 3.0
			if sin(s * 0.021 + side * 1.9) < 1.0 - share * 2.0:
				continue
			var sp := sample_at_s(s)
			var p: Vector3 = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * side * 15.0
			if _min_dist_to_track(p.x, p.z) < 14.6 or _river_defs.any(func(rd: Dictionary) -> bool: return absf(p.z - _river_center_z(rd, p.x)) < 9.0):
				continue
			var t: Vector3 = sp["tan"]
			_put(sets, kind, Vector3(p.x, terrain_height(p.x, p.z), p.z), atan2(-t.z, t.x), Vector3.ONE)

## Batches per 220 m of map, so that what is out of view is not drawn.
func _add_in_slices(parts: Array[Dictionary], all: Array[Transform3D], cast_shadow: bool) -> void:
	var slices: Dictionary = {}
	for xf: Transform3D in all:
		var k: int = int(floorf(xf.origin.z / 220.0))
		if not slices.has(k):
			slices[k] = [] as Array[Transform3D]
		(slices[k] as Array[Transform3D]).append(xf)
	for k: int in slices:
		_add_multimesh_batch(parts, slices[k], cast_shadow)

## Tents and grandstands at start and finish, always outside the road corridor.
func _place_village() -> Array[Transform3D]:
	var a := sample_at_s(0.0)
	var b := sample_at_s(total_length)
	var c := sample_at_s(total_length * 0.5)
	var spots: Array = [[a, -19.5, -2.0, 80.0], [a, 19.5, -4.0, -85.0], [a, 20.5, 8.0, -92.0], [b, -19.5, 2.0, 45.0], [b, 19.5, 3.0, -40.0], [c, 21.0, 0.0, -85.0]]
	var stands: Array = [[b, -21.0, 10.0]]
	var grandstands: Array[Transform3D] = []
	if not is_rally_stage:
		spots = [[a, -24.0, -34.0, 80.0], [a, -24.0, -44.0, 92.0], [a, -25.0, 34.0, 84.0], [c, 24.0, 0.0, -85.0], [c, -24.0, 12.0, 70.0]]
		stands = [[a, 23.0, 0.0], [a, 23.0, 24.0], [a, 23.0, -24.0]]
	for sp: Array in spots:
		var p := _beside(sp[0], sp[1], sp[2])
		if _tent_scene == null or _min_dist_to_track(p.x, p.z) < 15.0:
			continue
		var tent := _tent_scene.instantiate() as Node3D
		tent.position = Vector3(p.x, terrain_height(p.x, p.z) - 0.05, p.z)
		tent.rotation.y = deg_to_rad(float(sp[3]))
		add_child(tent)
	for sp: Array in stands:
		var p := _beside(sp[0], sp[1], sp[2])
		if _tribune_scene == null or _min_dist_to_track(p.x, p.z) < 15.0:
			continue
		var n: Vector3 = sp[0]["normal"]
		var facing: Vector3 = n if float(sp[1]) < 0.0 else -n
		var stand := _tribune_scene.instantiate() as Node3D
		stand.position = Vector3(p.x, terrain_height(p.x, p.z) - 0.15, p.z)
		stand.rotation.y = atan2(facing.x, facing.z)
		stand.scale = Vector3(1.1, 1.1, 1.1)
		add_child(stand)
		grandstands.append(stand.transform)
	return grandstands

func _beside(sp: Dictionary, lat: float, along: float) -> Vector3:
	return (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * lat + (sp["tan"] as Vector3) * along

func _add_multimesh_batch(parts: Array[Dictionary], transforms: Array[Transform3D], cast_shadow: bool) -> void:
	if parts.is_empty() or transforms.is_empty():
		return
	var n: int = transforms.size()
	for part: Dictionary in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part["mesh"] as Mesh
		mm.instance_count = n
		var local_xf: Transform3D = part["xf"] as Transform3D
		for i in range(n):
			mm.set_instance_transform(i, transforms[i] * local_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if part["mat"] != null:
			mmi.material_override = part["mat"] as Material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
