class_name CarModel
extends RefCounted

## Turns a car/wheel GLB (up to 100 separate mesh parts) into ONE mesh with ONE material = one draw call.
## The GLB files stay untouched and editable in Blender; merging happens once per model and is cached.
## Each vertex only stores which material it belongs to (UV.x), the colors come from uniforms, so
## all cars of a model share the same mesh whatever their paint is.

const FALLBACK_PATH := "res://assets/models/car_valenza_hf.glb"
const WHEEL_PATH := "res://assets/models/car_wheel.glb"
const SILVER := Color("#B9BDC4")
const MAX_MATERIALS := 16
const CACHE_MAX := 40

static var _cache: Dictionary = {} # path -> { "mesh": ArrayMesh, "mats": Array[BaseMaterial3D] }
static var _shader: Shader
static var _job: Dictionary = {} # body that prepare() is working on
static var _loaded: Resource # its file, kept until the body is done
static var _loaded_path: String = ""
static var _extras: Dictionary = {} # name -> material, see CarParts.material()

## Painted car body or wheel. Returns null only if the model file is missing.
## recipe: changes from the workshop, variant: name of the recipe in the cache
static func create(path: String, body_col: Color, accent_col: Color, recipe: Dictionary = {}, variant: String = "", livery: Texture2D = null) -> Node3D:
	var entry: Dictionary = _get_entry(path, recipe, variant)
	if entry.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = entry["mesh"]
	var mat := _make_material(entry["mats"], body_col, accent_col)
	if livery != null:
		mat.set_shader_parameter("livery", livery)
		mat.set_shader_parameter("livery_slot", _find_slot(entry["mats"], "Mat_Body"))
	mi.material_override = mat
	var root := Node3D.new()
	root.add_child(mi)
	return root

static func create_body(path: String, body_col: Color, accent_col: Color) -> Node3D:
	var n := create(path, body_col, accent_col)
	return n if n != null else create(FALLBACK_PATH, body_col, accent_col)

## Body as it was built in the workshop.
static func create_custom(spec: Dictionary, build: Dictionary) -> Node3D:
	var path := str(spec.get("model", FALLBACK_PATH))
	var col := CarParts.colors(spec, build)
	if build.is_empty():
		return create_body(path, col[0], col[1])
	var car := str(spec.get("id", ""))
	var n := create(path, col[0], col[1], CarParts.recipe(car, _sorted(build)), _variant(car, build), CarParts.livery(car, build))
	return n if n != null else create_body(path, col[0], col[1])

## Name of a rebuilt body in the cache.
static func _variant(car: String, build: Dictionary) -> String:
	var shapes := build.duplicate()
	shapes.erase("rims")
	shapes.erase("horn")
	if shapes.has("paint"):
		shapes["paint"] = "x" # all liveries share one mesh
	return "" if shapes.is_empty() else car + str(shapes)

## Puts the body together a little at a time, so that nothing stutters while other things move on the screen.
## Call it once per picture until it returns true, then create_car() is quick.
static func prepare(spec: Dictionary, build: Dictionary, budget_ms: float) -> bool:
	if str(spec.get("pony", "")) != "":
		return true
	var car := str(spec.get("id", ""))
	var path := str(spec.get("model", FALLBACK_PATH))
	var variant := _variant(car, build)
	var key := path + "|" + variant
	if _cache.has(key):
		_drop_job()
		return true
	if _job.get("key", "") != key:
		if _loaded_path != path: # reading the file is the longest piece, it gets a picture of its own
			_loaded_path = path
			_loaded = load(path) if ResourceLoader.exists(path) else null
			return false
		_drop_job()
		_job = _begin(path, {} if build.is_empty() else CarParts.recipe(car, _sorted(build)), variant)
		return _job.is_empty() # the model file is missing: create_car() knows what to do
	if not _advance(_job, Time.get_ticks_usec() + int(budget_ms * 1000.0)):
		return false
	_finish(_job)
	_job = {}
	_loaded = null
	_loaded_path = ""
	return true

static func _drop_job() -> void:
	if not _job.is_empty():
		(_job["root"] as Node).free()
		_job = {}

static func create_wheel(body_col: Color, accent_col: Color, rim: String = "", path: String = WHEEL_PATH) -> Node3D:
	if rim == "" and path == WHEEL_PATH:
		accent_col = SILVER
	return create(path, body_col, accent_col, CarParts.rim_recipe(rim), rim)

## Body with four wheels, for the pictures in the menu.
static func create_car(spec: Dictionary, build: Dictionary) -> Node3D:
	if str(spec.get("pony", "")) != "":
		return PonyRig.create(str(spec["pony"]))
	var root := create_custom(spec, build)
	if root == null:
		return null
	var col := CarParts.colors(spec, build)
	var ws: float = float(spec.get("wheel_scale", 1.0))
	var wx: float = float(spec.get("wheel_x", 0.96)) + CarParts.wheel_out(str(spec.get("id", "")), build)
	for z: float in [float(spec.get("front_z", -1.15)), float(spec.get("rear_z", 1.10))]:
		for side: float in ([0.0] if bool(spec.get("two_wheels", false)) else [-wx, wx]):
			var wheel := create_wheel(col[0], col[1], str(build.get("rims", "")), str(spec.get("wheel_path", WHEEL_PATH)))
			if wheel != null:
				wheel.position = Vector3(side, 0.35 * ws, z)
				wheel.scale = Vector3.ONE * ws
				root.add_child(wheel)
	return root

## Tall ones are shown smaller, so that they fit into the pictures made for cars.
static func show_scale(spec: Dictionary) -> float:
	if str(spec.get("pony", "")) != "":
		return 0.72
	return float({ "e_scooter": 0.58, "kolibri_450": 0.60, "bison_1000": 0.52, "koloss_4x4": 0.58, "sandfloh": 0.84, "karawan_v8": 0.80 }.get(str(spec.get("id", "")), 1.0))

static func create_ghost(spec: Dictionary, build: Dictionary = {}) -> Node3D:
	var n := create_custom(spec, build)
	if n != null:
		BauhausPalette.apply_ghost_material(n)
	return n

static func _sorted(build: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in CarParts.SLOTS:
		if build.has(slot):
			out[slot] = build[slot]
	return out

static func _find_slot(mats: Array[BaseMaterial3D], mat_name: String) -> int:
	for i in range(mats.size()):
		if mats[i].resource_name.contains(mat_name):
			return i
	return -1

static func _get_entry(path: String, recipe: Dictionary = {}, variant: String = "") -> Dictionary:
	var key := path + "|" + variant
	if _cache.has(key):
		return _cache[key]
	var job := _begin(path, recipe, variant)
	if job.is_empty():
		return {}
	_advance(job, -1)
	return _finish(job)

static func _begin(path: String, recipe: Dictionary, variant: String) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	var scene := load(path) as PackedScene
	if scene == null:
		return {}
	var root := scene.instantiate()
	var buf := {
		"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
		"i": PackedInt32Array(), "mats": [] as Array[BaseMaterial3D], "slots": {}, "recipe": recipe,
	}
	return { "key": path + "|" + variant, "root": root, "buf": buf, "nodes": [[root, Transform3D.IDENTITY]], "shapes": recipe.get("add", []), "shape": 0 }

## Adds parts until the time is up (Time.get_ticks_usec(), < 0: no limit), true = all parts are in.
static func _advance(job: Dictionary, until: int) -> bool:
	var nodes: Array = job["nodes"]
	while not nodes.is_empty():
		var e: Array = nodes.pop_back()
		var xf := _collect(e[0], e[1], job["buf"])
		var kids: Array[Node] = (e[0] as Node).get_children()
		kids.reverse() # the first one is taken first
		for ch: Node in kids:
			nodes.append([ch, xf])
		if until >= 0 and Time.get_ticks_usec() > until:
			return false
	while job["shape"] < (job["shapes"] as Array).size():
		var shape: Dictionary = job["shapes"][job["shape"]]
		job["shape"] += 1
		_add_shape(shape, false, job["buf"])
		if bool(shape["mir"]):
			_add_shape(shape, true, job["buf"])
		if until >= 0 and Time.get_ticks_usec() > until:
			return false
	return true

static func _finish(job: Dictionary) -> Dictionary:
	(job["root"] as Node).free()
	var buf: Dictionary = job["buf"]
	var key: String = job["key"]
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
	if _cache.size() > CACHE_MAX: # somebody is trying out everything in the workshop
		for k: String in _cache.keys():
			if not k.ends_with("|"):
				_cache.erase(k)
	_cache[key] = entry
	return entry

## Takes the shapes of one node, returns where its children are.
static func _collect(node: Node, parent_xf: Transform3D, buf: Dictionary) -> Transform3D:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	var recipe: Dictionary = buf["recipe"]
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and not _matches(node.name, recipe.get("hide", [])) and (not str(node.name).begins_with("Alt_") or _matches(node.name, recipe.get("show", []))):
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
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			if _matches(node.name, recipe.get("carbon", [])):
				mat = _extra("Carbon")
			tags.fill(Vector2(float(_slot_for(mat, buf)), 0.0))
			var base: int = (buf["v"] as PackedVector3Array).size()
			if mirrored:
				idx.reverse() # mirrored parts need the opposite winding
			for i in range(idx.size()):
				idx[i] += base
			verts = xf * verts
			_reshape(node.name, verts, recipe)
			buf["v"].append_array(verts)
			buf["n"].append_array(Transform3D(nb, Vector3.ZERO) * norms)
			buf["uv"].append_array(tags)
			buf["i"].append_array(idx)
	return xf

static func _matches(part: String, patterns: Array) -> bool:
	for p: String in patterns:
		if part.match(p):
			return true
	return false

## Wide body: fenders grow outwards from their inner edge, what hangs next to them moves along.
static func _reshape(part: String, verts: PackedVector3Array, recipe: Dictionary) -> void:
	var out: float = float(recipe.get("out", 0.0))
	if out <= 0.0 or verts.is_empty():
		return
	var side: float = signf(verts[0].x)
	if _matches(part, recipe["move"]):
		for i in range(verts.size()):
			verts[i].x += side * out
	elif _matches(part, recipe["grow"]):
		var box := AABB(verts[0], Vector3.ZERO)
		for v: Vector3 in verts:
			box = box.expand(v)
		var inner: float = box.position.x if side > 0.0 else box.end.x
		var mid := box.get_center()
		for i in range(verts.size()):
			verts[i].x = inner + (verts[i].x - inner) * (1.0 + out / box.size.x)
			verts[i].y = mid.y + (verts[i].y - mid.y) * 1.06
			verts[i].z = mid.z + (verts[i].z - mid.z) * 1.05

static func _extra(m: String) -> BaseMaterial3D:
	if not _extras.has(m):
		_extras[m] = CarParts.material(m)
	return _extras[m]

static func _add_shape(shape: Dictionary, mirror: bool, buf: Dictionary) -> void:
	var m: String = shape["m"]
	var slot := _find_slot(buf["mats"], "Mat_" + m)
	if slot < 0:
		slot = _slot_for(_extra(m), buf)
	var rot: Vector3 = shape["rot"]
	var c: Vector3 = shape["c"]
	if mirror:
		c.x = -c.x
		rot = Vector3(rot.x, -rot.y, -rot.z)
	var xf := Transform3D(Basis.from_euler(rot * PI / 180.0), c)
	if shape.has("r"):
		_add_cylinder(xf, shape["r"], shape["l"], slot, buf)
	else:
		_add_box(xf, (shape["s"] as Vector3) * 0.5, slot, buf)

## Flat face, corners in any order around it: turned so that it looks away from the middle of the shape.
static func _face(xf: Transform3D, pts: Array[Vector3], slot: int, buf: Dictionary) -> void:
	var n := (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	var mid := Vector3.ZERO
	for p: Vector3 in pts:
		mid += p
	if n.dot(mid) > 0.0:
		pts.reverse() # clockwise from outside is the front
	else:
		n = -n
	var base: int = (buf["v"] as PackedVector3Array).size()
	for p: Vector3 in pts:
		buf["v"].append(xf * p)
		buf["n"].append(xf.basis * n)
		buf["uv"].append(Vector2(float(slot), 0.0))
	for i in range(1, pts.size() - 1):
		buf["i"].append_array(PackedInt32Array([base, base + i, base + i + 1]))

static func _add_box(xf: Transform3D, h: Vector3, slot: int, buf: Dictionary) -> void:
	var b: float = minf(0.02, minf(h.x, minf(h.y, h.z)) * 0.5)
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var side: Array[Vector3] = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				side.append(_corner(h, b, axis, s, u, k.x, v, k.y))
			_face(xf, side, slot, buf)
			for t: float in [-1.0, 1.0]: # edge between this face and the one along u
				var edge: Array[Vector3] = [_corner(h, b, axis, s, u, t, v, -1), _corner(h, b, axis, s, u, t, v, 1), _corner(h, b, u, t, axis, s, v, 1), _corner(h, b, u, t, axis, s, v, -1)]
				_face(xf, edge, slot, buf)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var tri: Array[Vector3] = [_corner(h, b, 0, sx, 1, sy, 2, sz), _corner(h, b, 1, sy, 0, sx, 2, sz), _corner(h, b, 2, sz, 0, sx, 1, sy)]
				_face(xf, tri, slot, buf)

static func _corner(h: Vector3, b: float, a0: int, s0: float, a1: int, s1: float, a2: int, s2: float) -> Vector3:
	var p := Vector3.ZERO
	p[a0] = s0 * h[a0]
	p[a1] = s1 * (h[a1] - b)
	p[a2] = s2 * (h[a2] - b)
	return p

static func _add_cylinder(xf: Transform3D, r: float, l: float, slot: int, buf: Dictionary) -> void:
	var n: int = 22 if r > 0.15 else (14 if r > 0.05 else 8)
	for s: float in [-1.0, 1.0]:
		var cap: Array[Vector3] = []
		for i in range(n):
			cap.append(Vector3(s * l * 0.5, cos(TAU * i / n) * r, sin(TAU * i / n) * r))
		_face(xf, cap, slot, buf)
	var base: int = (buf["v"] as PackedVector3Array).size()
	for i in range(n + 1):
		var d := Vector3(0, cos(TAU * i / n), sin(TAU * i / n))
		for s: float in [-0.5, 0.5]:
			buf["v"].append(xf * (d * r + Vector3(s * l, 0, 0)))
			buf["n"].append(xf.basis * d)
			buf["uv"].append(Vector2(float(slot), 0.0))
		if i < n:
			var k := base + i * 2
			buf["i"].append_array(PackedInt32Array([k, k + 1, k + 2, k + 2, k + 1, k + 3]))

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
// painting from the workshop: views from above, left and right in one picture, see tools/make_liveries.py
uniform sampler2D livery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int livery_slot = -1;
varying flat int slot;
varying vec3 place;
varying vec3 facing;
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
	facing = NORMAL;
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
	vec2 along = vec2(place.z / 4.4 + 0.5, 0.0); // derivatives outside of the branch, the views have hard borders
	vec2 dx = dFdx(place.zx) / 4.4;
	vec2 dy = dFdy(place.zx) / 4.4;
	float up_dx = dFdx(place.y) / 4.4;
	float up_dy = dFdy(place.y) / 4.4;
	if (slot == livery_slot) {
		if (abs(facing.x) > 0.62) {
			float down = clamp((1.2 - place.y) / 1.1, 0.01, 0.99) * 0.25;
			bool right = facing.x > 0.0;
			vec2 at = vec2(right ? 1.0 - along.x : along.x, (right ? 0.75 : 0.5) + down);
			paint = textureGrad(livery, at, vec2(dx.x, up_dx), vec2(dy.x, up_dy)).rgb;
		} else {
			vec2 at = vec2(along.x, clamp(place.x / 2.2 + 0.5, 0.01, 0.99) * 0.5);
			paint = textureGrad(livery, at, vec2(dx.x, dx.y), vec2(dy.x, dy.y)).rgb;
		}
	}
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
