class_name ServicePage
extends ColorRect

## Service between two stages of a championship: what hits have done to the car, what a repair gives back and the
## time it costs. Every row switches one part, nothing is chosen at first.

signal done(chosen: Array[int])
signal toggled
signal closed

const INFO := "Jede Reparatur kostet Zeit auf deinem Konto. Was kaputt bleibt, fährt auf der nächsten Etappe mit."

var _damage: CarDamage
var _total: float = 0.0
var _goals: Array = []
var _left: int = 0
var _chosen: Array[int] = []
var _u: float = 1.0
var _box: VBoxContainer
var _title: Label
var _sub: Label
var _info: Label
var _sum: Label
var _rows: Array[Button] = []
var _all: Button
var _go: Button
var _format: Callable

func setup(make_button: Callable, make_label: Callable, format: Callable) -> void:
	_format = format
	color = Color(0.05, 0.06, 0.08, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	_box = VBoxContainer.new()
	cc.add_child(_box)
	_title = make_label.call("SERVICE", 30, BauhausPalette.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_sub = make_label.call("", 17, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_info = make_label.call(INFO, 14, Color(0.92, 0.88, 0.80, 0.82), HORIZONTAL_ALIGNMENT_CENTER)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l: Label in [_title, _sub, _info]:
		_box.add_child(l)
	for i in range(CarDamage.NAMES.size()):
		var b: Button = make_button.call("", Color(0.16, 0.19, 0.24, 0.95), BauhausPalette.CREAM, 17)
		b.pressed.connect(_toggle.bind(i))
		b.draw.connect(_draw_row.bind(i))
		_box.add_child(b)
		_rows.append(b)
	_sum = make_label.call("", 17, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_sum)
	var line := HBoxContainer.new()
	_box.add_child(line)
	_all = make_button.call("ALLES REPARIEREN", BauhausPalette.TEAL, BauhausPalette.CREAM, 17)
	_all.pressed.connect(_toggle_all)
	_go = make_button.call("WEITER", BauhausPalette.YELLOW, BauhausPalette.INK, 17)
	_go.pressed.connect(func():
		visible = false
		done.emit(_chosen.duplicate()))
	for b: Button in [_all, _go]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(b)
	get_viewport().size_changed.connect(_layout)

func nav_buttons() -> Array[Button]:
	var out: Array[Button] = _rows.filter(func(b: Button) -> bool: return not b.disabled)
	out.append_array([_all, _go])
	return out

## total: time so far, goals: medal times for the stages driven so far, left: stages still to come
func open(damage: CarDamage, total: float, goals: Array, next_stage: String, left: int) -> void:
	_damage = damage
	_total = total
	_goals = goals
	_left = left
	_chosen.clear()
	_sub.text = "NÄCHSTE ETAPPE: %s  ·  %s" % [next_stage.to_upper(), "DAS IST DIE LETZTE" if left == 1 else "NOCH %d ETAPPEN" % left]
	for i in range(_rows.size()):
		_rows[i].disabled = not damage.is_worth(i)
	visible = true
	_layout()
	_refresh()
	_go.call_deferred("grab_focus")

func close() -> void:
	visible = false
	closed.emit()

func _worth() -> Array[int]:
	var out: Array[int] = []
	for i in range(_rows.size()):
		if _damage.is_worth(i):
			out.append(i)
	return out

func _toggle(i: int) -> void:
	if _chosen.has(i):
		_chosen.erase(i)
	else:
		_chosen.append(i)
	toggled.emit()
	_refresh()

func _toggle_all() -> void:
	_chosen = [] as Array[int] if _chosen.size() == _worth().size() else _worth()
	toggled.emit()
	_refresh()

func _refresh() -> void:
	var extra: float = 0.0
	for i: int in _chosen:
		extra += _damage.cost(i)
	var after: float = _total + extra
	var medal: int = RallyProgress.medal_for(after, _goals)
	var course: String = "%s AUF KURS" % RallyProgress.MEDAL_NAMES[medal] if medal > RallyProgress.NONE else "NOCH OHNE MEDAILLE"
	_sum.text = "REPARATUR +%s s  ·  GESAMT %s  ·  %s" % [secs(extra), _format.call(after), course]
	_sum.add_theme_color_override("font_color", RallyProgress.MEDAL_COLORS[medal] if medal > RallyProgress.NONE else BauhausPalette.CREAM)
	_all.text = "NICHTS REPARIEREN" if _chosen.size() == _worth().size() else "ALLES REPARIEREN"
	_go.text = "OHNE REPARATUR WEITER" if _chosen.is_empty() else "REPARIEREN UND WEITER"
	for b: Button in _rows:
		b.queue_redraw()

static func secs(t: float) -> String:
	return ("%.1f" % t).replace(".", ",")

func _draw_row(i: int) -> void:
	if _damage == null:
		return
	var b := _rows[i]
	var font := b.get_theme_font("font")
	var s: Vector2 = b.size
	var on: bool = _chosen.has(i)
	var worth: bool = _damage.is_worth(i)
	var ink := BauhausPalette.CREAM if worth else Color(BauhausPalette.CREAM, 0.55)
	var pad: float = 12.0 * _u
	var tick: float = 20.0 * _u
	var box := Rect2(pad, (s.y - tick) * 0.5, tick, tick)
	if worth:
		b.draw_rect(box, BauhausPalette.TEAL if on else Color(0, 0, 0, 0.35))
		b.draw_rect(box, ink, false, 1.5 * _u)
		if on:
			b.draw_polyline(PackedVector2Array([box.position + Vector2(0.20, 0.52) * tick, box.position + Vector2(0.42, 0.75) * tick, box.position + Vector2(0.82, 0.26) * tick]), BauhausPalette.CREAM, 3.0 * _u)
	var x: float = pad * 2.0 + tick
	var big: int = int(15.0 * _u)
	var small: int = int(11.5 * _u)
	var right: float = s.x - pad
	var price: String = "+%s s" % secs(_damage.cost(i)) if worth else "IN ORDNUNG"
	var pw: float = font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	b.draw_string(font, Vector2(right - pw, s.y * 0.5 + big * 0.36), price, HORIZONTAL_ALIGNMENT_LEFT, -1, big, BauhausPalette.YELLOW if worth else ink)
	b.draw_string(font, Vector2(x, s.y * 0.5 - 3.0 * _u), CarDamage.NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
	b.draw_string(font, Vector2(x, s.y * 0.5 + small + 1.0 * _u), "Repariert" if on else (CarDamage.EFFECTS[i] if worth else "Kein Schaden"), HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(ink, ink.a * 0.85))
	# How much is left of the part, beside its name
	var left: float = x + 92.0 * _u
	var gap: float = font.get_string_size("IN ORDNUNG", HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 12.0 * _u
	var bar := Rect2(left, s.y * 0.5 - 12.0 * _u, maxf(right - gap - left, 10.0), 7.0 * _u)
	var bad: float = 0.0 if on else _damage.parts[i]
	b.draw_rect(bar, Color(0, 0, 0, 0.45))
	b.draw_rect(Rect2(bar.position, Vector2(bar.size.x * (1.0 - bad), bar.size.y)), CarDamage.color_of(bad))

func _layout() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var win: Vector2 = Vector2(get_window().size)
	var port: bool = vp.y > vp.x
	var short_css: float = minf(win.x, win.y) / (maxf(DisplayServer.screen_get_scale(), 1.0) if OS.has_feature("web") else 1.0)
	_u = clampf(minf(vp.x, vp.y) / clampf(short_css, 300.0, 620.0), 1.0, 4.0)
	var low: bool = not port and vp.y / _u < 420.0
	_box.custom_minimum_size.x = minf(vp.x - 32.0 * _u, 560.0 * _u)
	_box.add_theme_constant_override("separation", int((4.0 if low else 9.0) * _u))
	_title.add_theme_font_size_override("font_size", int((18.0 if low else 26.0) * _u))
	_sub.add_theme_font_size_override("font_size", int((11.5 if low or port else 15.0) * _u))
	_info.add_theme_font_size_override("font_size", int((11.0 if low else 12.5) * _u))
	_sum.add_theme_font_size_override("font_size", int((12.0 if low or port else 15.0) * _u))
	for b: Button in _rows:
		b.custom_minimum_size = Vector2(0.0, (40.0 if low else 52.0) * _u)
	for b: Button in [_all, _go]:
		b.add_theme_font_size_override("font_size", int((12.0 if port else 14.0) * _u))
		b.custom_minimum_size = Vector2(0.0, (40.0 if low else 48.0) * _u)
