class_name DriveAssist
extends RefCounted

## Driving aid: after a short tap on the steering the car lines itself up with the road, so nobody has to
## correct left and right on a straight. Real steering, drifts and sharp bends stay untouched.
## Until the player decides, it is on with touch controls and off with keyboard or gamepad.

const SAVE_PATH := "user://bauhaus_gp_assist.cfg"
const TAP := 0.22 # seconds; longer means the player really wants to turn
const WINDOW := 0.9 # how long it helps after a tap
const MAX_ANGLE := 0.40 # about 23 degrees off the road direction

static var _choice := -2 # -2 not loaded, -1 follows the touch controls, 0 off, 1 on
static var touch_on := false

var _held := 0.0
var _left := 0.0

static func is_enabled() -> bool:
	if _choice == -2:
		_choice = -1
		var cf := ConfigFile.new()
		if cf.load(SAVE_PATH) == OK:
			_choice = int(cf.get_value("assist", "enabled", -1))
	return touch_on if _choice == -1 else _choice == 1

static func set_enabled(on: bool) -> void:
	_choice = int(on)
	var cf := ConfigFile.new()
	cf.set_value("assist", "enabled", _choice)
	cf.save(SAVE_PATH)

## Turn in radians for this frame. steer: + left, off: angle still missing to the direction of the road (+ left)
func turn(steer: float, off: float, delta: float) -> float:
	var small: bool = absf(steer) > 0.05 and absf(steer) < 0.35
	var fits: bool = absf(off) < MAX_ANGLE and (absf(off) < 0.10 or signf(steer if absf(steer) > 0.05 else _dir) == signf(off))
	if absf(steer) > 0.05:
		_held += delta
		_dir = signf(steer)
		if small and fits:
			_left = WINDOW
		elif _held > TAP:
			_left = 0.0
	else:
		if _held > 0.0 and _held <= TAP and fits:
			_left = WINDOW
		_held = 0.0
	if _left <= 0.0 or absf(off) > MAX_ANGLE:
		return 0.0
	_left -= delta
	if absf(steer) >= 0.35:
		return 0.0
	return clampf(off * (1.0 - exp(-5.0 * delta)), -0.7 * delta, 0.7 * delta)

var _dir := 0.0
