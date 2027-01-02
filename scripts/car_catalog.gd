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
	"res://resources/cars/e_scooter.tres", # the next three are hidden, see Career.SECRETS
	"res://resources/cars/pony_mucki.tres",
	"res://resources/cars/pony_macki.tres",
	"res://resources/cars/meteora_hf.tres", # new cars go to the end: saved ghosts know their car by its place in this list
	"res://resources/cars/bavaro_m.tres",
	"res://resources/cars/hayate_evo.tres",
	"res://resources/cars/zuffen_rs.tres",
	"res://resources/cars/firth_rs2.tres",
	"res://resources/cars/pixie_13.tres",
	"res://resources/cars/falke_gt.tres",
	"res://resources/cars/lyonne.tres",
	"res://resources/cars/torino_37.tres",
	"res://resources/cars/lyonne_t.tres",
	"res://resources/cars/sandfloh.tres", # the next five only drive in the Wüstentour
	"res://resources/cars/kolibri_450.tres",
	"res://resources/cars/karawan_v8.tres",
	"res://resources/cars/koloss_4x4.tres",
	"res://resources/cars/bison_1000.tres",
]
const SECRET := 5 # the scooter
const HIDDEN: Array[int] = [5, 6, 7] # not listed before the player has found them
const CLASSES: Array[String] = ["C", "B", "B+", "A", "S"]
const FUN := "FUN" # class of the hidden ones
const DESERT := "W" # class of the vehicles that come with the Wüstentour
const DESERT_IDS: Array[String] = ["sandfloh", "kolibri_450", "karawan_v8", "koloss_4x4", "bison_1000"]
static var desert_open: bool = false # the Wüstentour is unlocked, so they stand in the garage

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
			"hop": res.hop,
		})

static func is_listed(idx: int) -> bool:
	return idx >= 0 and idx < PATHS.size() and (not HIDDEN.has(idx) or found.has(idx))

## Cars the player can see, from the slowest class to the fastest.
static func listed() -> Array[int]:
	var out := rally_cars()
	if desert_open:
		out.append_array(in_class(DESERT))
	out.append_array(found)
	return out

static func rally_cars() -> Array[int]:
	var out: Array[int] = []
	for c: String in CLASSES:
		out.append_array(in_class(c))
	return out

static func class_of(idx: int) -> String:
	return FUN if HIDDEN.has(idx) else get_car_resource(idx).tier

static func in_class(cls: String) -> Array[int]:
	var out: Array[int] = []
	for i in range(PATHS.size()):
		if is_listed(i) and class_of(i) == cls:
			out.append(i)
	return out

## The vehicles of the Wüstentour, also before it is open.
static func desert_cars() -> Array[int]:
	var out: Array[int] = []
	for id: String in DESERT_IDS:
		out.append(index_of(id))
	return out

## Cars the rivals in Rallye-Cross choose from when the player drives this one.
static func rival_pool(idx: int) -> Array[int]:
	if idx == SECRET:
		return [SECRET] # nobody brings a rally car to a scooter race
	return in_class("B" if is_pony(idx) else class_of(idx)) # a pony races against cars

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

## A rival's car with exactly the pace of the player's: nobody wins just because of the model.
static func get_car_in_class_of(idx: int, class_idx: int) -> Dictionary:
	if class_idx == SECRET:
		return get_car(SECRET)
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
