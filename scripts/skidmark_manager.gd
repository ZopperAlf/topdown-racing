class_name SkidmarkManager
extends MultiMeshInstance3D

## Pooled persistent Bauhaus tire skidmarks rendered as a single ultra-fast MultiMesh.

const MAX_MARKS := 1400

var _next_idx := 0
var _active_count := 0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # marks are placed once, never moved
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.30, 1.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.065, 0.08, 0.58)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.92
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	quad.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MAX_MARKS
	mm.mesh = quad
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Hide all instances initially
	var hidden := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -100, 0))
	for i in range(MAX_MARKS):
		mm.set_instance_transform(i, hidden)
		mm.set_instance_color(i, Color(0.06, 0.065, 0.08, 0.0))

func add_mark(from_pos: Vector3, to_pos: Vector3, tint: Color = Color(0.05, 0.055, 0.07, 0.58), width: float = 0.30) -> void:
	var delta := to_pos - from_pos
	var length := delta.length()
	if length < 0.08 or length > 5.0:
		return
	var mid := (from_pos + to_pos) * 0.5
	mid.y += 0.024
	var fwd := delta / length
	var right := Vector3.UP.cross(fwd)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := fwd.cross(right).normalized()
	var b := Basis(right * (width / 0.30), up, fwd * (length + 0.12))
	var xf := Transform3D(b, mid)
	multimesh.set_instance_transform(_next_idx, xf)
	multimesh.set_instance_color(_next_idx, tint)
	_next_idx = (_next_idx + 1) % MAX_MARKS
	_active_count = mini(_active_count + 1, MAX_MARKS)

func clear_all() -> void:
	var hidden := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -100, 0))
	for i in range(MAX_MARKS):
		multimesh.set_instance_transform(i, hidden)
	_next_idx = 0
	_active_count = 0
