class_name ExhaustFx
extends MeshInstance3D

## Backfires: unburnt fuel goes off in the hot exhaust when the driver shifts up under load, lifts off at
## high revs or sits on the rev limiter. Every car bangs, the fast ones also spit a very short flame.

signal popped(strength: float)

## pops: how readily it bangs, flame: flame size (0 = none)
const SETUPS := {
	"firth_mk2": { "pops": 0.45, "flame": 0.0 }, "meteora_hf": { "pops": 0.6, "flame": 0.4 },
	"valenza_hf": { "pops": 0.6, "flame": 0.0 }, "bavaro_m": { "pops": 0.5, "flame": 0.0 },
	"sapporo_b22": { "pops": 0.7, "flame": 0.8 }, "hayate_evo": { "pops": 0.85, "flame": 0.9 },
	"alpen_4s": { "pops": 0.65, "flame": 0.85 }, "zuffen_rs": { "pops": 0.55, "flame": 0.5 },
	"monza_b4": { "pops": 0.8, "flame": 1.0 }, "firth_rs2": { "pops": 0.75, "flame": 1.0 },
	"pixie_13": { "pops": 0.5, "flame": 0.0 }, "falke_gt": { "pops": 0.55, "flame": 0.0 }, "lyonne": { "pops": 0.8, "flame": 0.8 },
	"torino_37": { "pops": 0.6, "flame": 0.6 }, "lyonne_t": { "pops": 0.85, "flame": 1.0 },
	"sandfloh": { "pops": 0.75, "flame": 0.0 }, "kolibri_450": { "pops": 0.7, "flame": 0.0 }, "bison_1000": { "pops": 0.65, "flame": 0.0 }, "karawan_v8": { "pops": 0.55, "flame": 0.0 }, "koloss_4x4": { "pops": 0.1, "flame": 0.0 },
	"e_scooter": { "pops": 0.0, "flame": 0.0 }, "pony_mucki": { "pops": 0.0, "flame": 0.0 }, "pony_macki": { "pops": 0.0, "flame": 0.0 },
}
const FLAME_TIME := 0.085 # s, about five frames

static var _shader: Shader

var _setup: Dictionary = {}
var _gears: int = 5
var _gear: int = 0
var _load_t: float = 0.0 # how long the engine has been pulling hard
var _rest: float = 0.0
var _queue: Array[float] = [] # waiting times until the next bangs
var _flame_t: float = 0.0
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new() # own generator: must not disturb seeded randomness elsewhere

## outlets: pipe ends from the workshop, empty for the stock exhaust
func setup(car_id: String, outlets: Array = []) -> void:
	_setup = (SETUPS.get(car_id, SETUPS["valenza_hf"]) as Dictionary).duplicate()
	if outlets.is_empty() and CarDims.ALL.has(car_id):
		var d: Dictionary = CarDims.ALL[car_id]
		outlets = (d["pipes"] as Array).map(func(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[1]), float(d["tail"]) + 0.07))
	_setup["outlets"] = outlets
	_gears = int(EngineSound.profile(car_id)["gears"])
	_rng.randomize()
	visible = false
	if float(_setup["flame"]) <= 0.0:
		return
	mesh = _build_mesh(_setup["outlets"])
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = 2 # in front of the dust
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func clear() -> void:
	_queue.clear()
	_load_t = 0.0
	_gear = 0
	_flame_t = 0.0
	visible = false

func update(delta: float, throttle: float, speed_share: float) -> void:
	if float(_setup["pops"]) <= 0.0:
		return
	var before := _gear
	_gear = EngineSound.next_gear(_gear, speed_share, _gears)
	var revs: float = speed_share / EngineSound.gear_top(_gear, _gears)
	var pops: float = _setup["pops"]
	if throttle > 0.6:
		_load_t = minf(_load_t + delta, 2.0)
		if _gear > before and _rng.randf() < pops * 0.8:
			_queue.append(0.05) # the ignition cut of the gearshift
	elif throttle < 0.2:
		if _load_t > 0.45 and revs > 0.55 and _rest <= 0.0 and _rng.randf() < 0.25 + pops * 0.7:
			_queue.append(0.05)
			while _queue.size() < 4 and _rng.randf() < pops * 0.55:
				_queue.append(_rng.randf_range(0.06, 0.17))
			_rest = 1.1
		_load_t = 0.0

## Waiting at the start line: bangs against the rev limiter.
func update_at_line(revs: float) -> void:
	if revs > 0.88 and _rest <= 0.0 and float(_setup["pops"]) > 0.0:
		_queue.append(0.0)
		_rest = _rng.randf_range(0.14, 0.4) / float(_setup["pops"])

func bang(strength: float) -> void:
	popped.emit(strength)
	if _mat == null:
		return
	_flame_t = FLAME_TIME
	visible = true
	_mat.set_shader_parameter("size", float(_setup["flame"]) * strength)
	_mat.set_shader_parameter("seed", _rng.randf() * 10.0)
	_mat.set_shader_parameter("age", 0.0)

func _process(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	if _flame_t > 0.0:
		_flame_t -= delta
		visible = _flame_t > 0.0
		_mat.set_shader_parameter("age", 1.0 - maxf(_flame_t, 0.0) / FLAME_TIME)
	if not _queue.is_empty():
		_queue[0] -= delta
		if _queue[0] <= 0.0:
			_queue.pop_front()
			bang(_rng.randf_range(0.65, 1.0))

## Per pipe a lying and a standing quad for the flame and a flat one for the glow; one draw call for all.
static func _build_mesh(outlets: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for o: Vector3 in outlets:
		var dir := Vector3(signf(o.x), 0, 0.36).normalized() if absf(o.x) > 0.75 else Vector3(0, 0, 1) # at the side or at the back
		var across := Vector3(dir.z, 0, -dir.x)
		_quad(st, o, across * 0.32, dir * 1.7, 0.0)
		_quad(st, o, Vector3(0, 0.32, 0), dir * 1.7, 0.0)
		_quad(st, o + Vector3(0, -0.04, 0) - dir * 0.55, across * 0.85, dir * 1.7, 1.0)
	return st.commit()

static func _quad(st: SurfaceTool, o: Vector3, side: Vector3, along: Vector3, kind: float) -> void:
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_color(Color(kind, 0, 0))
		st.set_uv(c)
		st.add_vertex(o + side * (c.x * 2.0 - 1.0) + along * c.y)

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float size = 1.0;
uniform float seed = 0.0;
uniform float age = 0.0;
void fragment() {
	float fade = 1.0 - age * age;
	float x = abs(UV.x * 2.0 - 1.0);
	if (COLOR.r > 0.5) {
		float d = length(vec2(x, UV.y * 2.0 - 1.0));
		ALBEDO = vec3(1.0, 0.42, 0.1);
		ALPHA = pow(max(1.0 - d, 0.0), 2.0) * 0.45 * fade * size;
	} else {
		// narrow at the pipe, widest after a third, ragged tip
		float reach = size * mix(0.7, 1.0, min(age * 3.0, 1.0)) * (0.9 + 0.1 * sin(seed * 7.0));
		float y = UV.y / max(reach, 0.05);
		float wob = 0.12 * sin(UV.y * 21.0 + seed * 5.0) * y;
		float half_w = (0.34 + 1.5 * y) * (1.0 - y) * 0.95;
		float body = y < 1.0 ? smoothstep(0.0, 0.3, half_w - abs(UV.x * 2.0 - 1.0 + wob)) : 0.0;
		vec3 col = mix(vec3(0.45, 0.6, 1.0), vec3(1.0, 0.8, 0.3), smoothstep(0.03, 0.25, y));
		col = mix(col, vec3(1.0, 0.33, 0.06), smoothstep(0.35, 0.9, y));
		ALBEDO = col * 1.25;
		ALPHA = body * fade;
	}
}
"""
