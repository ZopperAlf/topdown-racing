class_name CarModel
extends RefCounted

## Turns a car/wheel GLB (up to 82 separate mesh parts) into ONE mesh with ONE material = one draw call.
## The GLB files stay untouched and editable in Blender; merging happens once per model and is cached.
## Each vertex only stores which material it belongs to (UV.x), the colors come from uniforms, so
## all cars of a model share the same mesh whatever their paint is.

const FALLBACK_PATH := "res://assets/models/car_body.glb"
const WHEEL_PATH := "res://assets/models/car_wheel.glb"
const MAX_MATERIALS := 16

static var _cache: Dictionary = {} # path -> { "mesh": ArrayMesh, "mats": Array[BaseMaterial3D] }
static var _shader: Shader

## Painted car body or wheel. Returns null only if the model file is missing.
static func create(path: String, body_col: Color, accent_col: Color) -> Node3D:
	var entry: Dictionary = _get_entry(path)
	if entry.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = entry["mesh"]
	mi.material_override = _make_material(entry["mats"], body_col, accent_col)
	var root := Node3D.new()
	root.add_child(mi)
	return root

static func create_body(path: String, body_col: Color, accent_col: Color) -> Node3D:
	var n := create(path, body_col, accent_col)
	return n if n != null else create(FALLBACK_PATH, body_col, accent_col)

static func create_ghost(path: String) -> Node3D:
	var n := create_body(path, Color.WHITE, Color.WHITE)
	if n != null:
		BauhausPalette.apply_ghost_material(n)
	return n

static func _get_entry(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		return {}
	var scene := load(path) as PackedScene
	if scene == null:
		return {}
	var root := scene.instantiate()
	var buf := {
		"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
		"i": PackedInt32Array(), "mats": [] as Array[BaseMaterial3D], "slots": {},
	}
	_collect(root, Transform3D.IDENTITY, buf)
	root.free()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = buf["v"]
	arr[Mesh.ARRAY_NORMAL] = buf["n"]
	arr[Mesh.ARRAY_TEX_UV] = buf["uv"]
	arr[Mesh.ARRAY_INDEX] = buf["i"]
	var mesh := ArrayMesh.new()
	if not (buf["v"] as PackedVector3Array).is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var entry := { "mesh": mesh, "mats": buf["mats"] }
	_cache[path] = entry
	return entry

static func _collect(node: Node, parent_xf: Transform3D, buf: Dictionary) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh := (node as MeshInstance3D).mesh
		var nb := xf.basis.inverse().transposed()
		var mirrored: bool = xf.basis.determinant() < 0.0
		for s in range(mesh.get_surface_count()):
			var arr := mesh.surface_get_arrays(s)
			if arr.is_empty():
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var tags := PackedVector2Array()
			tags.resize(verts.size())
			tags.fill(Vector2(float(_slot_for(mesh.surface_get_material(s) as BaseMaterial3D, buf)), 0.0))
			var base: int = (buf["v"] as PackedVector3Array).size()
			if mirrored:
				idx.reverse() # mirrored parts need the opposite winding
			for i in range(idx.size()):
				idx[i] += base
			buf["v"].append_array(xf * verts)
			buf["n"].append_array(Transform3D(nb, Vector3.ZERO) * norms)
			buf["uv"].append_array(tags)
			buf["i"].append_array(idx)
	for ch in node.get_children():
		_collect(ch, xf, buf)

static func _slot_for(mat: BaseMaterial3D, buf: Dictionary) -> int:
	var slots: Dictionary = buf["slots"]
	if slots.has(mat):
		return slots[mat]
	var id: int = mini(slots.size(), MAX_MATERIALS - 1)
	slots[mat] = id
	if id == buf["mats"].size():
		buf["mats"].append(mat if mat != null else StandardMaterial3D.new())
	return id

static func _make_material(mats: Array[BaseMaterial3D], body_col: Color, accent_col: Color) -> ShaderMaterial:
	var albedo := PackedColorArray()
	var emission := PackedColorArray()
	var surface := PackedVector4Array()
	var glow := PackedFloat32Array()
	for src: BaseMaterial3D in mats:
		var m := BauhausPalette.tint_car_material(src, body_col, accent_col)
		albedo.append(m.albedo_color)
		emission.append(m.emission)
		glow.append(m.emission_energy_multiplier if m.emission_enabled else 0.0)
		surface.append(Vector4(m.metallic, m.roughness, m.clearcoat if m.clearcoat_enabled else 0.0, m.clearcoat_roughness))
	var out := ShaderMaterial.new()
	out.shader = _get_shader()
	out.set_shader_parameter("albedo_set", albedo)
	out.set_shader_parameter("emission_set", emission)
	out.set_shader_parameter("surface_set", surface)
	out.set_shader_parameter("glow_set", glow)
	return out

static func _get_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type spatial;
render_mode cull_disabled; // like the double-sided GLB materials
uniform vec4 albedo_set[%d] : source_color;
uniform vec4 emission_set[%d] : source_color;
uniform vec4 surface_set[%d]; // metallic, roughness, clearcoat, clearcoat roughness
uniform float glow_set[%d];
// traces of driving, see CarWear
uniform float dirt = 0.0;
uniform vec4 dirt_col : source_color = vec4(0.4, 0.3, 0.2, 1.0);
uniform float dirt_all_over = 0.0; // wheels
uniform vec4 dents[6]; // place, depth
uniform int dent_count = 0;
varying flat int slot;
varying vec3 place;
varying float hurt;
float hash3(ivec3 c) { // integers: sine hashes differ between graphics chips
	uint n = uint(c.x) * 73856093u ^ uint(c.y) * 19349663u ^ uint(c.z) * 83492791u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return float((n ^ (n >> 16u)) & 65535u) / 65535.0;
}
float blotches(vec3 p) {
	vec3 f = fract(p);
	ivec3 i = ivec3(floor(p));
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + ivec3(1, 0, 0)), f.x), mix(hash3(i + ivec3(0, 1, 0)), hash3(i + ivec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + ivec3(0, 0, 1)), hash3(i + ivec3(1, 0, 1)), f.x), mix(hash3(i + ivec3(0, 1, 1)), hash3(i + ivec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	slot = int(UV.x + 0.5);
	place = VERTEX;
	hurt = 0.0;
	for (int i = 0; i < dent_count; i++) {
		float f = (1.0 - smoothstep(0.10, 0.95, distance(place, dents[i].xyz))) * dents[i].w;
		vec3 inward = normalize(vec3(-dents[i].x, -0.25 * step(0.9, dents[i].y) - 0.05, -dents[i].z));
		VERTEX += inward * f * 0.60 * (0.45 + 1.1 * blotches(place * 5.0 + 20.0));
		hurt = max(hurt, f);
	}
}
void fragment() {
	vec4 surf = surface_set[slot];
	vec3 paint = albedo_set[slot].rgb;
	float mud = 0.0;
	if (hurt > 0.02) { // scratches down to the metal
		float scratch = smoothstep(0.52, 0.66, blotches(place * vec3(11.0, 24.0, 3.0) + 50.0) + hurt * 0.22 - 0.10);
		paint = mix(paint * (1.0 - 0.45 * hurt), vec3(0.20, 0.19, 0.18), scratch * min(hurt * 1.8, 0.9));
	}
	if (dirt > 0.0) { // from below and behind, the roof stays readable
		float spots = blotches(place * 3.0 + 30.0) * 0.40 + blotches(place * 9.0 + 70.0) * 0.32 + blotches(place * 24.0 + 90.0) * 0.28;
		float reach = mix(mix(1.02, 0.34, clamp((place.y - 0.30) / 0.75, 0.0, 1.0)) + 0.14 * smoothstep(0.6, 1.9, place.z), 0.80, dirt_all_over);
		mud = smoothstep(spots - 0.16, spots + 0.42, dirt * reach) * smoothstep(0.0, 0.10, dirt) * 0.88;
		paint = mix(paint, dirt_col.rgb * (0.78 + 0.3 * spots), mud);
	}
	ALBEDO = paint;
	METALLIC = surf.x * (1.0 - mud);
	ROUGHNESS = mix(surf.y, 0.95, max(mud, hurt * 0.6));
	CLEARCOAT = surf.z * (1.0 - max(mud, hurt));
	CLEARCOAT_ROUGHNESS = surf.w;
	EMISSION = emission_set[slot].rgb * glow_set[slot] * (1.0 - 0.6 * mud);
}
""" % [MAX_MATERIALS, MAX_MATERIALS, MAX_MATERIALS, MAX_MATERIALS]
	return _shader
