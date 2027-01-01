class_name PonyRig
extends Node3D

## Moving Shetland pony instead of a car body: legs, head and tail of the GLB from tools/make_pony.py
## are turned around their joints. Stands by itself until somebody calls animate().

signal stepped

const PATH := "res://assets/models/pony_%s.glb"
const FRONT := Vector3(0.33, 0.0, -0.62)
const HIND := Vector3(0.35, 0.0, 0.74)
## When each leg (front left, front right, hind left, hind right) lands within one stride
const TROT: Array[float] = [0.0, 0.5, 0.5, 0.0]
const GALLOP: Array[float] = [0.52, 0.64, 0.0, 0.12]

static var _coat: StandardMaterial3D
static var _glow: StandardMaterial3D

var _torso := Node3D.new()
var _head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _phase: float = 0.0
var _air: float = 0.0
var _idle_t: float = randf() * 10.0
var _driven: bool = false

static func create(look: String) -> PonyRig:
	var scene := load(PATH % look) as PackedScene
	if scene == null:
		return null
	if _coat == null:
		_coat = StandardMaterial3D.new()
		_coat.vertex_color_use_as_albedo = true
		_coat.roughness = 0.9
		_glow = BauhausPalette.make_emissive(Color("#FF2008"), 1.3, 0.2)
	var rig := PonyRig.new()
	var src := scene.instantiate()
	rig.add_child(rig._torso)
	for part: String in ["Body", "Head", "Tail"]:
		var n := _take(src, part)
		rig._torso.add_child(n)
		if part == "Head":
			rig._head = n
		elif part == "Tail":
			rig._tail = n
	var eyes := _take(src, "Head_Glow")
	if eyes != null:
		eyes.material_override = _glow
		eyes.position = Vector3.ZERO
		rig._head.add_child(eyes)
	for i in range(4):
		var k: String = "F" if i < 2 else "H"
		var leg := _take(src, "Leg" + k)
		var shin := _take(src, "Shin" + k)
		var at: Vector3 = FRONT if i < 2 else HIND
		shin.position = Vector3(0.0, shin.position.y - leg.position.y, 0.0)
		leg.position = Vector3(at.x * (-1.0 if i % 2 == 0 else 1.0), leg.position.y, at.z)
		leg.add_child(shin)
		rig._torso.add_child(leg)
		rig._legs.append(leg)
		rig._shins.append(shin)
	src.free()
	return rig

static func _take(src: Node, part: String) -> MeshInstance3D:
	var from := src.find_child(part, true, false) as MeshInstance3D
	if from == null:
		return null
	var out := MeshInstance3D.new()
	out.mesh = from.mesh
	out.position = from.position
	out.material_override = _coat
	return out

func _process(delta: float) -> void:
	if not _driven:
		_pose(delta, 0.0, false)

func animate(delta: float, speed: float, airborne: bool) -> void:
	_driven = true
	_pose(delta, speed, airborne)

func _pose(delta: float, speed: float, airborne: bool) -> void:
	_idle_t += delta
	var moving: float = smoothstep(0.3, 3.0, speed)
	var run: float = smoothstep(7.0, 15.0, speed)
	_air = move_toward(_air, 1.0 if airborne else 0.0, delta * 7.0)
	var ground: float = 1.0 - _air
	var before := _phase
	_phase += delta * moving * lerpf(1.6, 2.5, run) * clampf(0.75 + speed * 0.012, 0.75, 1.35)
	var swing: float = moving * lerpf(0.42, 0.88, run)
	for i in range(4):
		var off: float = lerpf(TROT[i], GALLOP[i], run)
		if moving > 0.1 and not airborne and floorf(before - off) != floorf(_phase - off):
			stepped.emit()
		var a: float = TAU * (_phase - off) # 0 = hoof lands in front
		var front: bool = i < 2
		# stretched out while jumping, like over a fence
		_legs[i].rotation.x = cos(a) * swing * ground + _air * (1.05 if front else -0.95)
		# the hoof comes up while the leg swings forward again
		var lift: float = maxf(-sin(a), 0.0) * moving * lerpf(0.8, 1.5, run)
		_shins[i].rotation.x = -lift * ground - _air * (1.25 if front else 0.35)
	var beat: float = TAU * _phase
	var rock: float = sin(beat) * 0.075 * run * ground
	_torso.position.y = (absf(sin(beat)) * 0.07 * (1.0 - run) + (0.5 + 0.5 * sin(beat + 0.9)) * 0.17 * run) * moving * ground
	_torso.rotation.x = rock + _air * 0.07
	var calm: float = 1.0 - moving
	_head.rotation.x = -0.20 * run + sin(beat + 2.2) * 0.11 * moving * ground + (sin(_idle_t * 1.3) * 0.05 + maxf(sin(_idle_t * 0.45), 0.0) * -0.12) * calm
	_head.rotation.y = sin(_idle_t * 0.7) * 0.16 * calm
	_tail.rotation.x = -0.85 * run - 0.15 * moving + sin(beat + 1.0) * 0.14 * run
	_tail.rotation.z = sin(_idle_t * 2.1) * 0.22 * calm + sin(beat * 0.5) * 0.18 * moving
