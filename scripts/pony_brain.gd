class_name PonyBrain
extends RefCounted

## Makes a pony easy enough for small children: it runs by itself, follows the road, slows down for bends and
## jumps over whatever lies in its way. Left and right only choose the side of the road, brake makes it stand.

const LANE_MAX := 4.6
const LANE_SPEED := 8.0 # m/s sideways
const BEND_GRIP := 46.0 # m/s² it can take in a bend
const SLOW_DOWN := 30.0 # m/s² towards the next bend
const JUMP_UP := 12.5 # m/s
const JUMP_REST := 0.35 # s on the ground between two jumps

var lane: float = 0.0 # m from the middle of the road, along its normal
var limit: float = 99.0 # speed that fits the road ahead
var lean: float = 0.0
var _rest: float = 0.0

func reset() -> void:
	lane = 0.0
	lean = 0.0

## steer: + = left. Turns the pony and sets limit; returns true when it should jump.
func think(c: CarController, steer: float, delta: float) -> bool:
	var track := c.track
	var joker: bool = c.on_joker
	var js: float = c.joker_s if c.joker_s >= 0.0 else maxf(c.current_s - track.joker_from, 0.0)
	if track.joker != null and not joker and not c.finished and c.joker_count == 0 and c.lap >= c.ai_joker_lap and c.current_s < track.joker_to:
		# the extra loop is taken without asking
		joker = c.current_s < track.joker_from or track.joker.sample_at_s(js)["pos"].distance_to(c.global_position) < 11.0
	var here := track.sample_path(c.current_s, 0.0, joker, js)
	var to_left: float = -signf((here["normal"] as Vector3).dot(c.get_right_vec()))
	lane = clampf(lane + steer * to_left * LANE_SPEED * delta, -LANE_MAX, LANE_MAX)

	# speed: every bend ahead allows so much, and until there it can still slow down
	limit = 99.0
	for i in range(9):
		var d: float = float(i) * 6.0
		var bend: float = absf(float(track.sample_path(c.current_s, d, joker, js)["curvature"]))
		var fits: float = sqrt(BEND_GRIP / maxf(bend, 0.004))
		limit = minf(limit, sqrt(fits * fits + 2.0 * SLOW_DOWN * maxf(d - 3.0, 0.0)))

	var aim: float = clampf(lane, 1.4 - float(here["hw"]), float(here["hw"]) - 1.4)
	if joker:
		aim = clampf(aim, -1.5, 1.5)
	elif track.joker != null:
		for junction: float in [track.joker_from, track.joker_to]: # away from the open side
			if c.current_s > junction - 45.0 and c.current_s < junction + 24.0:
				aim = -track.joker_side * 2.6
	for r: Dictionary in track.ramps: # onto the ramp or clearly past it, not against its side
		var rel: Vector3 = (r["pos"] as Vector3) - c.global_position
		var along: float = rel.dot(r["tan"])
		if along > -float(r["length"]) and along < 34.0 and absf(rel.y) < 8.0 and rel.length() < 40.0:
			var q := track.query_closest(r["pos"])
			var mid: float = q["lateral"]
			var half: float = float(r["width"]) * 0.5
			if absf(aim - mid) < half + 1.3:
				aim = clampf(aim, mid - half + 0.9, mid + half - 0.9)

	var look: float = 5.0 + c.speed * 0.20
	var to: Dictionary = track.sample_path(c.current_s, look, joker, js)
	var dir: Vector3 = to["tan"]
	if track.joker != null or c.current_s + look < track.total_length - 1.0: # a stage ends, there is nothing to run to
		dir = (to["pos"] as Vector3) + (to["normal"] as Vector3) * aim - c.global_position
	var err: float = wrapf(atan2(-dir.x, -dir.z) - c.heading, -PI, PI)
	var turn: float = clampf(err * 7.5, -4.2, 4.2)
	c.heading += turn * delta
	lean = lerpf(lean, clampf(turn * c.speed * 0.0045, -0.24, 0.24), 1.0 - exp(-7.0 * delta))

	_rest = maxf(_rest - delta, 0.0) if not c.airborne else JUMP_REST
	return _rest <= 0.0 and c.speed > 7.0 and _blocked(c)

func _blocked(c: CarController) -> bool:
	var fwd := c.get_forward_vec()
	var reach: float = 2.0 + c.speed * JUMP_UP / CarController.GRAVITY # highest point above the obstacle
	for p: Dictionary in c.track.collision_posts:
		var rel: Vector3 = (p["pos"] as Vector3) - c.global_position
		if absf(rel.x) > 40.0 or absf(rel.z) > 40.0 or float(p["height"]) > 4.0:
			continue
		var along: float = rel.dot(fwd)
		if along > 1.0 and along < reach:
			if not p.has("lat"): # in bends only the place across the road tells whether it is in the way
				p["lat"] = float(c.track.query_closest(p["pos"])["lateral"])
			if absf(float(p["lat"]) - c.lane_lat) < float(p["radius"]) + 0.7:
				return true
	return false
