class_name CoPilot
extends RefCounted

## Decides which pace note is spoken and when: early enough to react at the current speed, one at a time,
## and the harmless ones only if nothing more important follows. The clips are made by tools/make_copilot.py.

const SAVE_PATH := "user://bauhaus_gp_copilot.cfg"
const LEAD_TIME := 3.0 # seconds before the spot
const CHAIN_TIME := 2.0 # spots closer together than this are one call: "Scharf links, dann Sprung"
const CHAIN_MAX := 3
const PRE := 0.07 # s of radio noise before and after the words, see tools/make_copilot.py
const POST := 0.16
const TURNS := { 1: "haarnadel", 2: "scharf", 3: "mittel", 5: "leicht" }
const PLAIN := { "WATER": "bach", "CREST": "sprung", "DOWN": "steil_bergab" }
const SIDED: Array[String] = ["haarnadel", "scharf", "mittel", "leicht", "hindernis", "schlammloch", "eisplatte", "sandwehe", "schneewehe", "joker", "joker_letzte"]

static var _on := -1 # -1 not loaded

var _next := 0
var _last_key := ""
var _last_s := -INF
var _joker_lap := 0

static func is_enabled() -> bool:
	if _on == -1:
		var cf := ConfigFile.new()
		_on = int(cf.get_value("copilot", "enabled", 1)) if cf.load(SAVE_PATH) == OK else 1
	return _on == 1

static func set_enabled(on: bool) -> void:
	_on = int(on)
	var cf := ConfigFile.new()
	cf.set_value("copilot", "enabled", _on)
	cf.save(SAVE_PATH)

## Names of all clips
static func clips() -> PackedStringArray:
	var out: PackedStringArray = ["letzte_runde"]
	out.append_array(PackedStringArray(PLAIN.values()))
	for id: String in SIDED:
		out.append(id + "_links")
		out.append(id + "_rechts")
	for clip: String in out.duplicate():
		if not clip.begins_with("letzte") and not clip.begins_with("joker"):
			out.append("dann_" + clip)
	return out

static func clip_for(note: Dictionary) -> String:
	var kind: String = note["kind"]
	if PLAIN.has(kind):
		return PLAIN[kind]
	var id: String = TURNS[int(note["grade"])] if kind == "TURN" else str(note["label"]).get_slice(" ", 0).to_lower()
	return id + ("_rechts" if int(note["dir"]) > 0 else "_links")

## Steep ramps and narrow stretches come too often to be spoken, the sign on the screen is enough.
static func is_spoken(note: Dictionary) -> bool:
	return note["kind"] != "UP" and note["kind"] != "NARROW"

## Clips to play now as one call, or none. notes: sorted by "s", busy: he is still talking.
func next_call(notes: Array[Dictionary], s: float, speed: float, busy: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	while _next < notes.size():
		var note: Dictionary = notes[_next]
		if not is_spoken(note):
			_next += 1
			continue
		var gap: float = float(note["s"]) - s
		if gap > clampf(speed * LEAD_TIME, 35.0, 130.0):
			break
		var key: String = clip_for(note)
		var too_late: bool = gap < speed * 0.35
		var doubled: bool = key == _last_key and float(note["s"]) - _last_s < 25.0
		if too_late or doubled or _is_minor(notes, _next, speed):
			_next += 1
			continue
		if busy:
			break
		_take(note, key)
		out.append(key)
		while _next < notes.size() and out.size() < CHAIN_MAX:
			note = notes[_next]
			if not is_spoken(note):
				_next += 1
				continue
			if float(note["s"]) - _last_s > maxf(speed, 12.0) * CHAIN_TIME:
				break
			key = clip_for(note)
			if (key == _last_key and float(note["s"]) - _last_s < 25.0) or _is_minor(notes, _next, speed):
				_next += 1
				continue
			_take(note, key)
			out.append("dann_" + key)
		break
	return out

func _take(note: Dictionary, key: String) -> void:
	_next += 1
	_last_key = key
	_last_s = float(note["s"])

## A light bend right before something else would only delay the more important call.
func _is_minor(notes: Array[Dictionary], i: int, speed: float) -> bool:
	if notes[i]["kind"] != "TURN" or int(notes[i]["grade"]) < 5 or i + 1 >= notes.size():
		return false
	var k := i + 1
	while k < notes.size() - 1 and not is_spoken(notes[k]):
		k += 1
	return is_spoken(notes[k]) and float(notes[k]["s"]) - float(notes[i]["s"]) < maxf(speed * 1.1, 14.0)

## Junction of the joker lap, once per lap.
func joker_call(note: Dictionary, lap: int) -> PackedStringArray:
	if not bool(note["active"]) or _joker_lap == lap:
		return []
	_joker_lap = lap
	return [("joker_letzte" if int(note["grade"]) <= 1 else "joker") + ("_rechts" if int(note["dir"]) > 0 else "_links")]
