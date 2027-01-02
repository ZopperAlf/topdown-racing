class_name FirstHints
extends Control

## Three short hints in the very first race: how to start, how to drift, how to get back on the road.
## Each one comes when it is needed and is shown only once; then never again.

const START := 0
const DRIFT := 1
const RESET := 2
const DONE := 3
const SHOW_TIME := 6.0
const DRIFT_FROM := 45.0 # m before the first bend
const RESET_AFTER := 14.0 # s after the drift hint, earlier if the car is stuck

var _box: PanelContainer
var _head: Label
var _text: Label
var _left: float = 0.0 # s
var _since: float = 0.0
var _stuck: float = 0.0
var _praised: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(Color(0.07, 0.085, 0.12, 0.92), BauhausPalette.YELLOW, 2, Vector2.ZERO, 8))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_head = Label.new()
	_head.add_theme_color_override("font_color", BauhausPalette.YELLOW)
	_text = Label.new()
	_text.add_theme_color_override("font_color", BauhausPalette.CREAM)
	for l: Label in [_head, _text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(col)
	_box.visible = false
	add_child(_box)

func clear() -> void:
	_left = 0.0
	_since = 0.0
	_stuck = 0.0
	_box.visible = false

## While the car waits at the line.
func at_line(save: SaveGame) -> void:
	if save.hints == START and _box.visible:
		_place()
	elif save.hints == START:
		_show("START", "%s, bis die Nadel im grünen Feld steht. Bei LOS kurz loslassen und gleich wieder Gas." % _gas("halten"), 60.0)

func step(save: SaveGame, car: CarController, track: TrackBuilder, delta: float) -> void:
	if save.hints >= DONE or car == null or car.pony != "":
		_fade(delta)
		return
	match save.hints:
		START: # seen at the line
			_left = minf(_left, 1.0)
			save.hints = DRIFT
			save.store()
		DRIFT:
			if car.speed > 11.0 and _left <= 0.0 and car.current_s > 40.0 and _bend_ahead(car, track):
				_show("DRIFT", "%s und wieder drücken, dabei lenken. Zum Beenden noch einmal genauso." % _gas("in der Kurve kurz loslassen"), SHOW_TIME + 1.5)
				_since = 0.0
				save.hints = RESET
				save.store()
		RESET:
			_since += delta
			_stuck = _stuck + delta if car.speed < 2.0 else 0.0
			if car.lift_drift and not _praised and _left > 0.0:
				_praised = true
				_show("SEHR GUT!", "Zum Beenden Gas noch einmal kurz loslassen und wieder drücken.", 3.5)
			elif _left <= 0.0 and (_since > RESET_AFTER or _stuck > 1.2):
				_show("FESTGEFAHREN?", "%s setzt dich zurück auf die Straße." % _reset_key(), SHOW_TIME)
				save.hints = DONE
				save.store()
	_fade(delta)

func _bend_ahead(car: CarController, track: TrackBuilder) -> bool:
	for far: float in [DRIFT_FROM * 0.5, DRIFT_FROM]:
		if absf(float(track.sample_at_s(car.current_s + far)["curvature"])) > 0.02:
			return true
	return false

func _gas(what: String) -> String:
	if Haptics.uses_touch():
		return "GAS " + what
	return ("A oder R2 " if Haptics.uses_pad() else "Pfeil hoch oder W ") + what

func _reset_key() -> String:
	if Haptics.uses_touch():
		return "Der runde Pfeil oben rechts"
	return "Y" if Haptics.uses_pad() else "Taste R"

func _show(head: String, text: String, time: float) -> void:
	var k: float = clampf(minf(size.x, size.y) / 760.0, 0.8, 1.6)
	var tall: bool = size.y > size.x
	_head.text = head
	_text.text = text
	_head.add_theme_font_size_override("font_size", int(17.0 * k))
	_text.add_theme_font_size_override("font_size", int((21.0 if tall else 19.0) * k))
	var w: float = minf(size.x * (0.88 if tall else 0.46), 560.0 * k)
	_text.custom_minimum_size = Vector2(w - 24.0, 0.0)
	_left = time
	_box.modulate.a = 1.0
	_box.visible = true
	_place()

func _place() -> void:
	var tall: bool = size.y > size.x
	_box.reset_size() # the height of wrapped text is known one frame later
	_box.position = Vector2((size.x - _box.size.x) * 0.5, size.y * (0.70 if tall else 0.93) - _box.size.y)

func _fade(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	_box.modulate.a = clampf(_left / 0.4, 0.0, 1.0)
	_place()
	if _left <= 0.0:
		_box.visible = false
