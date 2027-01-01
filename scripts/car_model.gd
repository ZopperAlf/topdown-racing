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
varying flat int slot;
void vertex() {
	slot = int(UV.x + 0.5);
}
void fragment() {
	vec4 surf = surface_set[slot];
	ALBEDO = albedo_set[slot].rgb;
	METALLIC = surf.x;
	ROUGHNESS = surf.y;
	CLEARCOAT = surf.z;
	CLEARCOAT_ROUGHNESS = surf.w;
	EMISSION = emission_set[slot].rgb * glow_set[slot];
}
""" % [MAX_MATERIALS, MAX_MATERIALS, MAX_MATERIALS, MAX_MATERIALS]
	return _shader
