class_name EngineSound
extends RefCounted

## One synthesised engine per car: exhaust pulses in the firing order of the engine,
## so cylinder count and uneven firing are audible. Loops are built once and cached.

const RATE := 22050
const CYCLE := 560 # samples of one full engine cycle at pitch 1.0 (= about 4700 rpm)
const CYCLES := 10

## at: firing points within the cycle, amp: strength per cylinder, res/damp: exhaust tone,
## rasp: noise per pulse, turbo: whistle (0 = no turbo), pitch: general revs, gears: gearbox
const PROFILES := {
	# 1.8 litre four cylinder, no turbo: bright and raspy
	"firth_mk2": { "at": [0.0, 0.25, 0.5, 0.75], "amp": [1.0, 0.86, 0.95, 0.82], "res": 330.0, "damp": 75.0, "rasp": 0.42, "turbo": 0.0, "pitch": 1.08, "gears": 4 },
	# two litre turbo four: compact and hard
	"valenza_hf": { "at": [0.0, 0.25, 0.5, 0.75], "amp": [1.0, 0.94, 0.98, 0.92], "res": 235.0, "damp": 60.0, "rasp": 0.24, "turbo": 0.045, "pitch": 1.02, "gears": 5 },
	# flat six: smooth, high howl
	"alpen_4s": { "at": [0.0, 0.1667, 0.3333, 0.5, 0.6667, 0.8333], "amp": [1.0, 0.9, 0.96, 0.9, 1.0, 0.88], "res": 420.0, "damp": 95.0, "rasp": 0.16, "turbo": 0.03, "pitch": 1.12, "gears": 6 },
	# boxer four with unequal exhaust headers: deep, uneven burble
	"sapporo_b22": { "at": [0.0, 0.19, 0.5, 0.69], "amp": [1.0, 0.5, 0.92, 0.46], "res": 165.0, "damp": 42.0, "rasp": 0.2, "turbo": 0.035, "pitch": 0.97, "gears": 5 },
	# five cylinder turbo: warbling, aggressive
	"monza_b4": { "at": [0.0, 0.2, 0.4, 0.6, 0.8], "amp": [1.0, 0.62, 0.9, 0.55, 0.8], "res": 275.0, "damp": 62.0, "rasp": 0.34, "turbo": 0.06, "pitch": 1.04, "gears": 5 },
}

static var _cache: Dictionary = {}

static func profile(car_id: String) -> Dictionary:
	return PROFILES.get(car_id, PROFILES["valenza_hf"])

static func loop_for(car_id: String) -> AudioStreamWAV:
	if not _cache.has(car_id):
		_cache[car_id] = _build(profile(car_id))
	return _cache[car_id]

static func _build(p: Dictionary) -> AudioStreamWAV:
	var n := CYCLE * CYCLES
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var tail := 600
	var pulse := PackedFloat32Array()
	pulse.resize(tail)
	for i in range(tail):
		var t := float(i) / RATE
		var env := exp(-float(p["damp"]) * t) * minf(i / 14.0, 1.0) * (1.0 - float(i) / tail)
		pulse[i] = (sin(TAU * float(p["res"]) * t) + 0.45 * sin(TAU * float(p["res"]) * 2.1 * t) * exp(-90.0 * t) + 0.8 * sin(TAU * 88.0 * t)) * env
	var at: Array = p["at"]
	var amp: Array = p["amp"]
	for c in range(CYCLES):
		for k in range(at.size()):
			var start := int((c + float(at[k])) * CYCLE)
			var g: float = float(amp[k]) * rng.randf_range(0.94, 1.06)
			var rasp: float = float(p["rasp"]) * g
			var lp := 0.0
			for i in range(tail):
				var v := pulse[i] * g
				if i < 260:
					lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.45
					v += lp * rasp * (1.0 - i / 260.0)
				s[(start + i) % n] += v
	var whistle := TAU * roundf(1750.0 * n / RATE) / n # whole number of waves, so the loop stays seamless
	var sum := 0.0
	var mean := 0.0
	for i in range(n):
		mean += s[i] / n
	for i in range(n):
		s[i] -= mean
		sum += s[i] * s[i]
	var norm := 0.175 / sqrt(sum / n)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		data.encode_s16(i * 2, int(tanh(s[i] * norm + float(p["turbo"]) * 0.5 * sin(whistle * i)) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav

## Gear for this speed share; some hysteresis, so it does not hunt between two gears.
static func next_gear(gear: int, s: float, gears: int) -> int:
	if gear < gears - 1 and s > gear_top(gear, gears):
		return gear + 1
	if gear > 0 and s < gear_top(gear - 1, gears) * 0.86:
		return gear - 1
	return gear

## Speed share (1.0 = top speed) at which a gear is fully revved out.
static func gear_top(gear: int, gears: int) -> float:
	return pow(float(gear + 1) / gears, 0.85)
