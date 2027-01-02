class_name Prewarm
extends Node3D

## The renderer builds a shader when something is drawn for the first time, which shows as a hitch (long ones in
## browsers on Windows). So before the start everything that can appear in a race is drawn once, tiny, in view:
## smoke, sparks, splashes, skidmarks, and scenery that comes into view later.

const FRAMES := 4
const SIZE := 0.004 # m

var _frames: int = 0
var _done: Dictionary = {}
var _one_by_one: bool = false # one thing per picture: many short hitches instead of a long one

## roots: what to look through, spots: points in view (one of them in the headlights, lit objects need their own shader)
static func run(parent: Node3D, roots: Array[Node], spots: Array[Vector3], one_by_one: bool = false) -> void:
	var p := Prewarm.new()
	p._one_by_one = one_by_one
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(p)
	for root: Node in roots:
		if root != null:
			p._collect(root, spots)
	if one_by_one:
		for c: Node in p.get_children():
			(c as Node3D).visible = false

func _collect(node: Node, spots: Array[Vector3]) -> void:
	if node is CPUParticles3D:
		_add_many(node, (node as CPUParticles3D).mesh, true, true, spots)
	elif node is GPUParticles3D:
		_add_many(node, (node as GPUParticles3D).draw_pass_1, true, true, spots)
	elif node is MultiMeshInstance3D:
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm != null:
			_add_many(node, mm.mesh, mm.use_colors, mm.use_custom_data, spots)
	elif node is MeshInstance3D:
		_add_single(node, spots)
	for c: Node in node.get_children():
		_collect(c, spots)

func _is_new(source: GeometryInstance3D, mesh: Mesh, many: bool) -> bool:
	var key: Array = [many, source.cast_shadow, source.material_overlay]
	if source.material_override != null:
		key.append(source.material_override)
	else:
		for i in range(mesh.get_surface_count()):
			var own: Material = (source as MeshInstance3D).get_surface_override_material(i) if source is MeshInstance3D else null
			key.append(own if own != null else mesh.surface_get_material(i))
	if _done.has(key):
		return false
	_done[key] = true
	return true

func _add_many(source: GeometryInstance3D, mesh: Mesh, colors: bool, custom: bool, spots: Array[Vector3]) -> void:
	if mesh == null or not _is_new(source, mesh, true):
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.instance_count = 1
	mm.mesh = mesh
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	if colors:
		mm.set_instance_color(0, Color.WHITE)
	for spot: Vector3 in spots:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		_place(mi, source, mesh, spot)

func _add_single(source: MeshInstance3D, spots: Array[Vector3]) -> void:
	if source.mesh == null or not _is_new(source, source.mesh, false):
		return
	for spot: Vector3 in spots:
		var mi := MeshInstance3D.new()
		mi.mesh = source.mesh
		for i in range(source.mesh.get_surface_count()):
			mi.set_surface_override_material(i, source.get_surface_override_material(i))
		_place(mi, source, source.mesh, spot)

func _place(copy: GeometryInstance3D, source: GeometryInstance3D, mesh: Mesh, spot: Vector3) -> void:
	copy.material_override = source.material_override
	copy.material_overlay = source.material_overlay
	copy.cast_shadow = source.cast_shadow
	var box := mesh.get_aabb()
	var k: float = SIZE / maxf(box.get_longest_axis_size(), 0.001)
	add_child(copy)
	copy.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), spot - box.get_center() * k)

func _process(_delta: float) -> void:
	if _one_by_one:
		if get_child_count() == 0:
			queue_free()
			return
		var c := get_child(0) as Node3D
		if c.visible: # has been drawn
			c.free()
		else:
			c.visible = true
		return
	_frames += 1
	if _frames > FRAMES:
		queue_free()
