class_name CarWear
extends RefCounted

## Dirt and dents of one car, drawn by the shader of CarModel. Only for the eye: nothing here changes how it drives.
## A new car is clean; after a respawn the traces stay until the next start.

const MAX_DENTS := 6
const MIN_HIT := 0.38 # lighter touches leave no dent
const SMOKE_FROM := 1.7 # sum of all dents
const HALF_SIZE := Vector3(0.9, 0.55, 1.9)
## Dirt per second at normal speed by surface id, see SurfaceCatalog; the stream washes it off
const DIRT_RATE := { 1: 0.022, 2: 0.030, 3: 0.036, 4: 0.05, 5: -0.45, 6: 0.11, 7: 0.030, 9: 0.008, 10: 0.07, 11: 0.07, 12: 0.026, 13: 0.012, 14: 0.04 }
## Splashed up water is dirty, its spray is not
const WET_DIRT := { 4: Color(0.33, 0.24, 0.16), 9: Color(0.30, 0.27, 0.23) }

var dirt := 0.0
var damage := 0.0
var dents: Array[Vector4] = [] # place on the body, depth 0..1
var _mats: Array[ShaderMaterial] = []
var _body: ShaderMaterial
var _col := Color(0.4, 0.3, 0.2)
var _shown := 0.0

func add_part(part: Node3D, is_wheel: bool) -> void:
	var mat := (part.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
	mat.set_shader_parameter("dirt_all_over", 1.0 if is_wheel else 0.0)
	_mats.append(mat)
	if not is_wheel:
		_body = mat

func drive(delta: float, surface: int, speed: float, sliding: bool) -> void:
	var add: float = float(DIRT_RATE.get(surface, 0.0)) * clampf(speed / 25.0, 0.0, 1.3) * (1.6 if sliding else 1.0) * delta
	if add == 0.0:
		return
	if add > 0.0:
		var c: Color = WET_DIRT.get(surface, SurfaceCatalog.get_surface(surface).dust_color)
		_col = _col.lerp(c, clampf(add * 2.5 / maxf(dirt, 0.12), 0.0, 1.0))
	dirt = clampf(dirt + add, 0.0, 1.0)
	if absf(dirt - _shown) > 0.008 or (dirt == 0.0 and _shown > 0.0):
		_shown = dirt
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("dirt", dirt)
			m.set_shader_parameter("dirt_col", Color(_col, 1.0))

## from: direction to the obstacle as seen from the car (x right, z back), zero = roof after a tumble
func hit(from: Vector3, force: float) -> void:
	if force < MIN_HIT or _body == null:
		return
	var p := Vector3(0.0, 1.15, 0.2)
	from.y = 0.0
	if from.length() > 0.01:
		from = from.normalized()
		p = from * minf(HALF_SIZE.x / maxf(absf(from.x), 0.001), HALF_SIZE.z / maxf(absf(from.z), 0.001))
		p.y = HALF_SIZE.y
	var depth: float = clampf(force * 0.7, 0.25, 0.9)
	var at := -1
	var near := 0.7
	for i in range(dents.size()):
		var d: float = Vector3(dents[i].x, dents[i].y, dents[i].z).distance_to(p)
		if d < near or dents.size() == MAX_DENTS and (at < 0 or d < near):
			near = d
			at = i
	damage += depth
	if at < 0:
		dents.append(Vector4(p.x, p.y, p.z, depth))
	else:
		dents[at].w = minf(dents[at].w + depth * 0.5, 1.0)
	_show_dents()

## Dents from an earlier stage that nobody repaired.
func restore(old: Array[Vector4]) -> void:
	dents = old.duplicate()
	if _body != null and not dents.is_empty():
		_show_dents()

func _show_dents() -> void:
	var packed := PackedVector4Array(dents)
	packed.resize(MAX_DENTS)
	_body.set_shader_parameter("dents", packed)
	_body.set_shader_parameter("dent_count", dents.size())

func is_smoking() -> bool:
	return damage >= SMOKE_FROM
