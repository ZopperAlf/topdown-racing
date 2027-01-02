class_name SharePage
extends ColorRect

## Asks whether run times may be sent, see RunShare. Yes and no are the same size, closing it decides nothing.

signal decided(yes: bool)
signal closed

const TEXT := "Hilf mit, die Medaillenzeiten fair einzustellen. Nach jeder Zieldurchfahrt wird dann gesendet:\n\nStrecke, Auto und Klasse, Zeit und Zwischenzeiten, wievielter Versuch, Etappe oder Platz, Fahrhilfe, Touch-Steuerung und Spielversion."
const PRIVACY := "Kein Name, keine Gerätekennung. Gespeichert wird nur der Tag. Empfänger ist ein Server bei Cloudflare, der deine IP-Adresse zur Übertragung und gegen Missbrauch verarbeitet, wir speichern sie nicht. Du kannst es in den Einstellungen jederzeit abschalten. Schon gesendete Zeiten lassen sich dir nicht zuordnen und darum nicht einzeln löschen."

var _box: VBoxContainer
var _title: Label
var _text: Label
var _privacy: Label
var _yes: Button
var _no: Button

func setup(make_button: Callable, make_label: Callable) -> void:
	color = Color(0.05, 0.06, 0.08, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	_box = VBoxContainer.new()
	cc.add_child(_box)
	_title = make_label.call("ZEITEN ANONYM TEILEN?", 30, BauhausPalette.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_text = make_label.call(TEXT, 17, BauhausPalette.CREAM)
	_privacy = make_label.call(PRIVACY, 14, Color(0.92, 0.88, 0.80, 0.82))
	for l: Label in [_title, _text, _privacy]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(l)
	var row := HBoxContainer.new()
	_box.add_child(row)
	_no = make_button.call("NEIN, DANKE", Color(0.20, 0.34, 0.46), BauhausPalette.CREAM, 17)
	_yes = make_button.call("JA, TEILEN", BauhausPalette.TEAL, BauhausPalette.CREAM, 17)
	_no.pressed.connect(_decide.bind(false))
	_yes.pressed.connect(_decide.bind(true))
	for b: Button in [_no, _yes]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	get_viewport().size_changed.connect(_layout)

func nav_buttons() -> Array[Button]:
	return [_no, _yes]

func open() -> void:
	visible = true
	_layout()
	_no.call_deferred("grab_focus")

func close() -> void:
	visible = false
	closed.emit()

func _decide(yes: bool) -> void:
	decided.emit(yes)
	close()

func _layout() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var win: Vector2 = Vector2(get_window().size)
	var port: bool = vp.y > vp.x
	var short_css: float = minf(win.x, win.y) / (maxf(DisplayServer.screen_get_scale(), 1.0) if OS.has_feature("web") else 1.0)
	var u: float = clampf(minf(vp.x, vp.y) / clampf(short_css, 300.0, 620.0), 1.0, 4.0)
	var low: bool = not port and vp.y / u < 420.0
	_box.custom_minimum_size.x = minf(vp.x - 32.0 * u, 620.0 * u)
	_box.add_theme_constant_override("separation", int((6.0 if low else 14.0) * u))
	_title.add_theme_font_size_override("font_size", int((19.0 if low or port else 26.0) * u))
	_text.add_theme_font_size_override("font_size", int((12.0 if low else 15.0) * u))
	_privacy.add_theme_font_size_override("font_size", int((11.0 if low else 12.5) * u))
	for b: Button in nav_buttons():
		b.add_theme_font_size_override("font_size", int(15.0 * u))
		b.custom_minimum_size = Vector2(0.0, (40.0 if low else 48.0) * u)
