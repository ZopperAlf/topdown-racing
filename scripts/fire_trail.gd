class_name FireTrail
extends MultiMeshInstance3D

## Burning hoof prints: upright flames that stay on the road for a moment, all in one draw call.

const COUNT := 220
const LIFE := 2.1 # s
const GAP := 0.42 # m between two flames

static var _shader: Shader

var _next: int = 0
var _last: Vector3 = Vector3.INF
var _time: float = 0.0
var _mat: ShaderMaterial

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 1000, 8000)) # the flames are spread along the road
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("life", LIFE)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.3)
	quad.center_offset = Vector3(0.0, 1.05, 0.0)
	quad.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = COUNT
	multimesh = mm
	for i in range(COUNT):
		mm.set_instance_custom_data(i, Color(-100.0, 0.0, 0.0, 0.0))

func _process(delta: float) -> void:
	_time += delta
	_mat.set_shader_parameter("now", _time)

## Call while running; at: point on the road between the hooves
func burn(at: Vector3, right: Vector3, size: float) -> void:
	if _last.is_finite() and _last.distance_to(at) < 12.0:
		var n: int = int(_last.distance_to(at) / GAP)
		if n == 0:
			return
		for k in range(n):
			_light(_last.lerp(at, float(k + 1) / n), right, size)
	_last = at

func lift() -> void:
	_last = Vector3.INF

func _light(at: Vector3, right: Vector3, size: float) -> void:
	var side: float = (0.42 if _next % 2 == 0 else -0.42) + randf_range(-0.3, 0.3)
	multimesh.set_instance_transform(_next, Transform3D(Basis.IDENTITY, at + right * side))
	multimesh.set_instance_custom_data(_next, Color(_time, randf(), size * randf_range(0.45, 1.2), 0.0))
	_next = (_next + 1) % COUNT

const CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform float now = 0.0;
uniform float life = 2.0;
varying float age;
varying float seed;
float hash2(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	age = (now - INSTANCE_CUSTOM.x) / life;
	seed = INSTANCE_CUSTOM.y * 40.0;
	float s = age > 1.0 || age < 0.0 ? 0.0 : INSTANCE_CUSTOM.z * smoothstep(0.0, 0.06, age + 0.02) * (1.0 - 0.6 * age);
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 r = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 u = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.55));
	VERTEX = (VIEW_MATRIX * vec4(mid + (r * VERTEX.x + u * VERTEX.y) * s, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}
void fragment() {
	float h = 1.0 - UV.y;
	float n = noise2(vec2(UV.x * 4.0 + seed, h * 3.2 - now * 4.2 + seed)) * 0.65 + noise2(vec2(UV.x * 9.0 - seed, h * 7.0 - now * 7.0)) * 0.35;
	float x = abs(UV.x - 0.5 + (n - 0.5) * 0.6 * h) * 2.0;
	float shape = (1.0 - x / max(0.9 * sqrt(max(1.0 - h, 0.0)) * (0.55 + 0.9 * n), 0.01)) * smoothstep(0.0, 0.14, h) * (1.0 - smoothstep(0.45, 0.92, h + (n - 0.5) * 0.5));
	float heat = clamp(shape * (1.05 + (n - 0.5) * 1.5) - h * 0.38, 0.0, 1.0);
	vec3 col = mix(vec3(0.75, 0.06, 0.01), vec3(1.0, 0.36, 0.03), smoothstep(0.08, 0.42, heat));
	col = mix(col, vec3(1.0, 0.88, 0.38), smoothstep(0.55, 1.0, heat));
	ALBEDO = col;
	ALPHA = smoothstep(0.03, 0.26, heat) * (1.0 - smoothstep(0.55, 1.0, age)) * 0.95;
}
"""
