class_name EngineSound
extends RefCounted

## Engine of a car from real recordings: five loops (idle, two under load, two on overrun)
## that are blended by revs and throttle. Made by tools/make_engine.mjs, sources in assets/sfx/QUELLEN.md.
## All loops of a car run at BASE_RPM at pitch 1.0, so one pitch fits all of them and they stay in step.

const BASE_RPM := 3600.0
const LAYERS := ["idle", "load_lo", "load_hi", "coast_lo", "coast_hi"]
const COAST_GAIN := 0.62 # overrun is quieter than full throttle

## turbo: blow-off strength (0 = no turbo), pitch: general revs, gears: gearbox, low: revs at idle (a diesel turns in a narrow range)
const PROFILES := {
	"firth_mk2": { "turbo": 0.0, "pitch": 1.08, "gears": 4 }, # old four cylinder with carburettor
	"valenza_hf": { "turbo": 0.045, "pitch": 1.02, "gears": 5 }, # two litre turbo four
	"alpen_4s": { "turbo": 0.03, "pitch": 1.12, "gears": 6 }, # flat six, smooth and high
	"sapporo_b22": { "turbo": 0.035, "pitch": 0.97, "gears": 5 }, # boxer four with its uneven burble
	"monza_b4": { "turbo": 0.06, "pitch": 1.04, "gears": 5 }, # five cylinder turbo
	"meteora_hf": { "turbo": 0.0, "pitch": 1.14, "gears": 5 }, # V6 right behind the seats
	"bavaro_m": { "turbo": 0.0, "pitch": 1.16, "gears": 5 }, # four cylinders without turbo, lives from its revs
	"hayate_evo": { "turbo": 0.06, "pitch": 1.00, "gears": 5 }, # turbo four
	"zuffen_rs": { "turbo": 0.0, "pitch": 1.13, "gears": 5 }, # air cooled flat six
	"firth_rs2": { "turbo": 0.07, "pitch": 0.96, "gears": 5 }, # deep turbo four
	"pixie_13": { "turbo": 0.0, "pitch": 1.17, "gears": 4 }, # tiny four cylinder, always busy
	"falke_gt": { "turbo": 0.0, "pitch": 1.10, "gears": 5 }, # eager four cylinder with injection
	"lyonne": { "turbo": 0.05, "pitch": 1.06, "gears": 6 }, # two litre turbo four, short gears
	"torino_37": { "turbo": 0.0, "pitch": 1.09, "gears": 5 }, # four cylinder with a supercharger
	"lyonne_t": { "turbo": 0.075, "pitch": 1.03, "gears": 5 }, # small engine, big turbo
	"sandfloh": { "turbo": 0.0, "pitch": 1.20, "gears": 4, "like": "zuffen_rs" }, # air cooled engine in the open
	"kolibri_450": { "turbo": 0.0, "pitch": 1.34, "gears": 6, "like": "firth_mk2" }, # one cylinder, screams
	"bison_1000": { "turbo": 0.0, "pitch": 0.90, "gears": 6 }, # big boxer twin, deep thump, see tools/make_heavy_engines.py
	"karawan_v8": { "turbo": 0.0, "pitch": 0.86, "gears": 5, "like": "sapporo_b22" }, # deep burble
	"koloss_4x4": { "turbo": 0.085, "pitch": 0.75, "gears": 8, "low": 0.34 }, # six cylinder diesel with a loud turbo, same tool
	"e_scooter": { "turbo": 0.0, "pitch": 0.95, "gears": 1 }, # electric, see tools/make_scooter_sound.py
	"pony_mucki": { "turbo": 0.0, "pitch": 1.0, "gears": 1, "silent": true }, # hooves instead, see SoundManager.play_hoof()
	"pony_macki": { "turbo": 0.0, "pitch": 1.0, "gears": 1, "silent": true },
}

static var _cache: Dictionary = {}

static func profile(car_id: String) -> Dictionary:
	return PROFILES.get(car_id, PROFILES["valenza_hf"])

static func loops_for(car_id: String) -> Array:
	car_id = str(profile(car_id).get("like", car_id)) # recordings of another car at other revs
	var id := car_id if PROFILES.has(car_id) and not profile(car_id).has("silent") else "valenza_hf"
	if not _cache.has(id):
		_cache[id] = LAYERS.map(func(layer: String) -> AudioStream: return load("res://assets/sfx/eng_%s_%s.wav" % [id, layer]))
	return _cache[id]

## Share of each loop (linear) at these revs; throttle 0..1; strain > 0 = labouring uphill (darker), < 0 = running free.
static func mix(rpm: float, throttle: float, strain: float = 0.0) -> PackedFloat32Array:
	var run := smoothstep(1200.0, 2300.0, rpm)
	var high := smoothstep(4200.0, 7600.0, rpm + strain * -2200.0)
	var on := sqrt(throttle) * sqrt(run)
	var off := sqrt(1.0 - throttle) * sqrt(run) * COAST_GAIN
	return PackedFloat32Array([sqrt(1.0 - run) * 0.8, on * sqrt(1.0 - high), on * sqrt(high), off * sqrt(1.0 - high), off * sqrt(high)])

## Gear for this speed share; some hysteresis, so it does not hunt between two gears.
static func next_gear(gear: int, s: float, gears: int) -> int:
	if gear < gears - 1 and s > gear_top(gear, gears):
		return gear + 1
	if gear > 0 and s < gear_top(gear - 1, gears) * 0.92:
		return gear - 1
	return gear

## Speed share (1.0 = top speed) at which a gear is fully revved out.
static func gear_top(gear: int, gears: int) -> float:
	return pow(float(gear + 1) / gears, 0.85)
