class_name Horn
extends AudioStreamPlayer

## One horn. Held tones are loops that fade in and out, the others play to their end and start again while held.
## Sounds from tools/make_horns.py. Which horn a car has: its own, or the one from the workshop.

const CLIPS := {
	"stock": preload("res://assets/sfx/horn_stock.wav"), "fanfare": preload("res://assets/sfx/horn_fanfare.wav"),
	"truck": preload("res://assets/sfx/horn_truck.wav"), "tatue": preload("res://assets/sfx/horn_tatue.wav"),
	"melodie": preload("res://assets/sfx/horn_melodie.wav"), "ente": preload("res://assets/sfx/horn_ente.wav"),
	"klingel": preload("res://assets/sfx/horn_klingel.wav"),
	"pony_mucki": preload("res://assets/sfx/horn_mucki.wav"), "pony_macki": preload("res://assets/sfx/horn_macki.wav"),
}
const ONCE: Array[String] = ["melodie", "ente", "klingel", "pony_mucki", "pony_macki"]
## Every car sounds a little different ex works: the small ones higher, the big ones lower
const STOCK_PITCH := { "firth_mk2": 1.10, "valenza_hf": 1.20, "sapporo_b22": 0.96, "alpen_4s": 1.03, "monza_b4": 0.86,
	"meteora_hf": 1.15, "bavaro_m": 0.92, "hayate_evo": 1.06, "zuffen_rs": 1.00, "firth_rs2": 0.89,
	"pixie_13": 1.28, "falke_gt": 1.05, "lyonne": 1.13, "torino_37": 0.98, "lyonne_t": 1.17,
	"sandfloh": 1.22, "kolibri_450": 1.34, "bison_1000": 1.05, "karawan_v8": 0.90 }
const MIN_TIME := 0.13 # s, also a short tap is a proper honk
const FADE := 900.0 # dB per second
const SILENT := -60.0

var _held: bool = false
var _left: float = 0.0 # s until it stops by itself, for the horns of others and for trying out
var _age: float = 0.0
var _once: bool = false
var _loud: float = -8.0

static func clip_of(car: String, id: String) -> String:
	if car == "e_scooter":
		return "klingel"
	if car == "koloss_4x4" and not CLIPS.has(id):
		return "truck"
	if CLIPS.has(car):
		return car # neighs
	return id if CLIPS.has(id) else "stock"

func _ready() -> void:
	volume_db = SILENT

func press(car: String, id: String, db: float = -8.0) -> void:
	if _held:
		return
	var clip := clip_of(car, id)
	_held = true
	_left = 0.0
	_age = 0.0
	_loud = db
	_once = ONCE.has(clip)
	stream = CLIPS[clip]
	pitch_scale = float(STOCK_PITCH.get(car, 1.0)) if clip == "stock" else 1.0
	volume_db = db if _once else SILENT
	play()

func is_held() -> bool:
	return _held

func release() -> void:
	_held = false

func honk(car: String, id: String, secs: float, db: float = -8.0) -> void:
	_held = false
	press(car, id, db)
	_left = secs

func silence() -> void:
	_held = false
	stop()

func _process(delta: float) -> void:
	_age += delta
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_held = false
	if _once:
		if _held and _left <= 0.0 and not playing and _age > 0.25: # own horn still held down
			_age = 0.0
			play()
		return
	if not playing:
		return
	var on: bool = _held or _age < MIN_TIME
	volume_db = move_toward(volume_db, _loud if on else SILENT, FADE * delta)
	if not on and volume_db <= SILENT:
		stop()
