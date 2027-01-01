class_name CarCatalog
extends RefCounted

## Loads CarTuning .tres resources once and provides live-tunable roster access (Tier C -> S).
## Values map directly onto CarController physics (km/h display ≈ max_speed * 4.9).

const PATHS: Array[String] = [
	"res://resources/cars/firth_mk2.tres",
	"res://resources/cars/valenza_hf.tres",
	"res://resources/cars/sapporo_b22.tres",
	"res://resources/cars/alpen_4s.tres",
	"res://resources/cars/monza_b4.tres",
	"res://resources/cars/e_scooter.tres", # from here on hidden, see Career.SECRETS
	"res://resources/cars/pony_mucki.tres",
	"res://resources/cars/pony_macki.tres",
]
const SECRET := 5 # the scooter; it and all after it are not listed before the player has found them
const RIVALS := 5 # rivals choose among the cars before it

static var found: Array[int] = [] # hidden ones that are open

static var _cache: Array[CarTuning] = []
static var _defaults: Array[Dictionary] = []

static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	for i in range(PATHS.size()):
		var res := load(PATHS[i]) as CarTuning
		if res == null:
			res = CarTuning.new()
		else:
			res = res.duplicate(true) as CarTuning
		_cache.append(res)
		_defaults.append({
			"max_speed": res.max_speed,
			"accel": res.accel,
			"brake": res.brake,
			"steer_rate": res.steer_rate,
			"drift_steer_mult": res.drift_steer_mult,
			"offroad_grip": res.offroad_grip,
			"boost_mult": res.boost_mult,
			"wheelspin": res.wheelspin,
		})

static func is_listed(idx: int) -> bool:
	return idx >= 0 and idx < PATHS.size() and (idx < SECRET or found.has(idx))

## Cars the player can see, in the order of the menu.
static func listed() -> Array[int]:
	var out: Array[int] = []
	for i in range(PATHS.size()):
		if is_listed(i):
			out.append(i)
	return out

## Next listed car in this direction, round and round.
static func step(idx: int, dir: int) -> int:
	var all := listed()
	return all[posmod(all.find(idx) + dir, all.size())]

static func is_pony(idx: int) -> bool:
	return get_car_resource(idx).pony != ""

static func index_of(id: String) -> int:
	_ensure_loaded()
	return _cache.find_custom(func(c: CarTuning) -> bool: return c.id == id)

static func get_car_resource(idx: int) -> CarTuning:
	_ensure_loaded()
	var n: int = _cache.size()
	return _cache[((idx % n) + n) % n]

static func get_car(idx: int) -> Dictionary:
	return get_car_resource(idx).to_dict()

## What decides how fast a car is; everything else in the spec is looks and measures.
const PACE_KEYS: Array[String] = ["max_speed", "accel", "brake", "steer_rate", "drift_steer_mult", "offroad_grip", "boost_mult", "wheelspin", "tier", "tier_col"]

## Any model with the class and pace of another car: rivals in Rallye-Cross always drive in the class of the player.
static func get_car_in_class_of(idx: int, class_idx: int) -> Dictionary:
	if class_idx == SECRET:
		return get_car(SECRET) # nobody brings a rally car to a scooter race
	var out := get_car(idx)
	var pace := get_car(1 if is_pony(class_idx) else class_idx) # a pony races against cars
	for k: String in PACE_KEYS:
		out[k] = pace[k]
	return out

static func stat_ratios(spec: Dictionary) -> Dictionary:
	var spd: float = clampf((float(spec["max_speed"]) - 28.0) / 15.0, 0.12, 1.0)
	var acc: float = clampf((float(spec["accel"]) - 16.0) / 17.5, 0.12, 1.0)
	var grp: float = clampf((float(spec["steer_rate"]) - 2.40) / 0.80, 0.12, 1.0)
	var off: float = clampf((float(spec["offroad_grip"]) - 0.72) / 0.60, 0.12, 1.0)
	return { "speed": spd, "accel": acc, "grip": grp, "offroad": off }

static func reset_all_to_defaults() -> void:
	_ensure_loaded()
	for i in range(_cache.size()):
		var d: Dictionary = _defaults[i]
		var r := _cache[i]
		r.max_speed = float(d["max_speed"])
		r.accel = float(d["accel"])
		r.brake = float(d["brake"])
		r.steer_rate = float(d["steer_rate"])
		r.drift_steer_mult = float(d["drift_steer_mult"])
		r.offroad_grip = float(d["offroad_grip"])
		r.boost_mult = float(d["boost_mult"])
		r.wheelspin = float(d["wheelspin"])

static func export_overrides() -> Dictionary:
	_ensure_loaded()
	var out: Dictionary = {}
	for i in range(_cache.size()):
		var r := _cache[i]
		out[r.id] = {
			"max_speed": r.max_speed,
			"accel": r.accel,
			"brake": r.brake,
			"steer_rate": r.steer_rate,
			"drift_steer_mult": r.drift_steer_mult,
			"offroad_grip": r.offroad_grip,
			"boost_mult": r.boost_mult,
			"wheelspin": r.wheelspin,
		}
	return out

static func apply_overrides(data: Dictionary) -> void:
	_ensure_loaded()
	for i in range(_cache.size()):
		var r := _cache[i]
		if not data.has(r.id):
			continue
		var d: Dictionary = data[r.id]
		if d.has("max_speed"): r.max_speed = float(d["max_speed"])
		if d.has("accel"): r.accel = float(d["accel"])
		if d.has("brake"): r.brake = float(d["brake"])
		if d.has("steer_rate"): r.steer_rate = float(d["steer_rate"])
		if d.has("drift_steer_mult"): r.drift_steer_mult = float(d["drift_steer_mult"])
		if d.has("offroad_grip"): r.offroad_grip = float(d["offroad_grip"])
		if d.has("boost_mult"): r.boost_mult = float(d["boost_mult"])
		if d.has("wheelspin"): r.wheelspin = float(d["wheelspin"])
