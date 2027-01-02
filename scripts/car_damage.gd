class_name CarDamage
extends RefCounted

## What hits do to the car of the player during a championship. It stays from stage to stage until the service repairs
## it, and every repair costs time. Light contacts and knocked over things are free. For dents and dirt see CarWear.

enum { ENGINE, STEERING, CHASSIS, TYRES }
const NAMES: Array[String] = ["MOTOR", "LENKUNG", "FAHRWERK", "REIFEN"]
const LETTERS: Array[String] = ["M", "L", "F", "R"]
const EFFECTS: Array[String] = ["Beschleunigt schlechter", "Lenkt träger, zieht zur Seite", "Rutscht leichter", "Weniger Halt, rollt schwerer"]
const MIN_HIT := 0.45
const MIN_LANDING := 0.70
const DUNE_LANDING := 0.3 # share of it in the open desert, where jumping is the whole point
const WORTH := 0.08 # less is put right for free between the stages
const STEPS: Array[float] = [0.25, 0.55] # a message when a part gets this bad
const ASSIST := 0.6 # share of the damage with the driving aid
const ROUGH: Array[String] = ["rock", "stone", "wood", "log"] # these go for the tyres

var parts: Array[float] = [0.0, 0.0, 0.0, 0.0] # 0 = like new, 1 = as bad as it gets
var pull: float = 1.0 # side the bent steering pulls to: 1 = right
var news: String = "" # for the race display, which clears it

## from: direction to the obstacle as seen from the car (x right, z back), zero = it tumbled
func hit(from: Vector3, force: float, kind: String) -> void:
	if force <= MIN_HIT:
		return
	var much: float = (force - MIN_HIT) * 0.16
	from.y = 0.0
	if from.length() < 0.01:
		for i in range(parts.size()):
			_add(i, much * 0.6)
		return
	from = from.normalized()
	var front: float = maxf(-from.z, 0.0)
	var side: float = absf(from.x)
	if side > 0.2:
		pull = signf(from.x)
	_add(ENGINE, much * 1.1 * front)
	_add(STEERING, much * (0.5 * front + 0.8 * side))
	_add(CHASSIS, much * (0.3 + 0.5 * side))
	_add(TYRES, much * (0.5 * side + (0.7 if ROUGH.has(kind) else 0.1)))

func land(strength: float, in_dunes: bool) -> void:
	if strength > MIN_LANDING:
		_add(CHASSIS, (strength - MIN_LANDING) * 0.4 * (DUNE_LANDING if in_dunes else 1.0))

func _add(i: int, much: float) -> void:
	var before: float = parts[i]
	parts[i] = minf(before + much * (ASSIST if DriveAssist.is_enabled() else 1.0), 1.0)
	for s in range(STEPS.size()):
		if before < STEPS[s] and parts[i] >= STEPS[s]:
			news = NAMES[i] + [" BESCHÄDIGT", " STARK BESCHÄDIGT"][s]

func accel() -> float:
	return 1.0 - 0.11 * parts[ENGINE]

func top_speed() -> float:
	return 1.0 - 0.04 * parts[ENGINE]

func steer() -> float:
	return 1.0 - 0.30 * parts[STEERING]

func drift_off() -> float:
	return -pull * 0.10 * parts[STEERING]

func grip() -> float:
	return (1.0 - 0.42 * parts[CHASSIS]) * (1.0 - 0.18 * parts[TYRES])

func drag() -> float:
	return 0.045 * parts[TYRES]

func is_worth(i: int) -> bool:
	return parts[i] >= WORTH

func needs_service() -> bool:
	return range(parts.size()).any(is_worth)

## Seconds on the account for repairing this part.
func cost(i: int) -> float:
	return roundf((0.5 + 4.5 * parts[i]) * 2.0) * 0.5 if is_worth(i) else 0.0

func repair(list: Array[int]) -> void:
	for i in range(parts.size()):
		if list.has(i) or not is_worth(i):
			parts[i] = 0.0

func copy() -> CarDamage:
	var c := CarDamage.new()
	c.parts = parts.duplicate()
	c.pull = pull
	return c

static func color_of(much: float) -> Color:
	return BauhausPalette.TEAL if much < WORTH else (BauhausPalette.YELLOW if much < STEPS[0] else (BauhausPalette.ORANGE if much < STEPS[1] else BauhausPalette.RED))
