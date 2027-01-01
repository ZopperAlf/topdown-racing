class_name HazardLook
extends RefCounted

## One visual language for everything you can hit on the road: light body + signal-colored band + dark contour.
## The light body stands out on asphalt and mud, the contour on sand, gravel and snow, and a slight
## self-glow keeps the colors readable at night and in shadow.

const SIGNAL := Color("#FF7A14") # orange, so nothing is mistaken for the red/white curbs
const SIGNAL_YELLOW := Color("#FFC21A")
const LIGHT := Color("#FFF6E4")
const BLACK := Color("#15171C")

static var _paint_shader: Shader
static var _contour_shader: Shader

## Band = part of the mesh between band_lo and band_hi (local height) painted in `band` color.
## stripes > 0 adds that many slanted black warning stripes around the band.
static func make_material(base: Color, band: Color, band_lo: float, band_hi: float, contour_width: float = 0.10, stripes: int = 0) -> ShaderMaterial:
	_ensure_shaders()
	var contour := ShaderMaterial.new()
	contour.shader = _contour_shader
	contour.set_shader_parameter("width", contour_width)
	var m := ShaderMaterial.new()
	m.shader = _paint_shader
	m.set_shader_parameter("base_col", base)
	m.set_shader_parameter("band_col", band)
	m.set_shader_parameter("band_lo", band_lo)
	m.set_shader_parameter("band_hi", band_hi)
	m.set_shader_parameter("stripes", float(stripes))
	m.set_shader_parameter("stripe_col", BLACK)
	m.next_pass = contour
	return m

static func _ensure_shaders() -> void:
	if _paint_shader != null:
		return
	_paint_shader = Shader.new()
	_paint_shader.code = """shader_type spatial;
uniform vec3 base_col : source_color;
uniform vec3 band_col : source_color;
uniform float band_lo;
uniform float band_hi;
uniform float stripes = 0.0;
uniform vec3 stripe_col : source_color;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	float band = step(band_lo, local.y) * step(local.y, band_hi);
	float around = atan(local.z, local.x) / 6.2831853 * stripes + local.y * 1.1;
	vec3 paint = mix(band_col, stripe_col, step(0.5, fract(around)) * step(0.5, stripes));
	vec3 col = mix(base_col, paint, band);
	ALBEDO = col;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	EMISSION = col * 0.22;
}
"""
	_contour_shader = Shader.new()
	_contour_shader.code = """shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float width = 0.1;
void vertex() {
	// Grow away from the center: unlike growing along normals this leaves no gaps at hard edges
	VERTEX += normalize(VERTEX + vec3(0.0, 0.0001, 0.0)) * width;
}
void fragment() {
	ALBEDO = vec3(0.012, 0.014, 0.02);
}
"""
