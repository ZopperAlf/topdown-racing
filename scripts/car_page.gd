class_name CarPage
extends ColorRect

## One car in detail: turning 3D model, values, the real car behind it and how it drives. Here it is bought or chosen.

signal armed(item_id: String) # it can be bought and has been looked at for a moment: time to prepare its entrance
signal bought(item_id: String)
signal picked(car_idx: int)
signal closed

const STATS: Array[Array] = [["TEMPO", "speed"], ["BESCHLEUNIGUNG", "accel"], ["LENKUNG", "grip"], ["GELÄNDE", "offroad"], ["DRIFT", "drift"], ["BREMSEN", "brake"]]

var _save: SaveGame
var _car: int = 0
var _current: int = 0 # the one the player drives now
var _svc: SubViewportContainer
var _cam: Camera3D
var _holder: Node3D
var _shown: int = -1
var _yaw: float = 145.0
var _arm_t: float = -1.0
var _title: Label
var _panel: VBoxContainer
var _name: Label
var _tag: Label
var _stats: GridContainer
var _stat_views: Array[Dictionary] = [] # label, value, bar
var _scroll: ScrollContainer
var _texts: VBoxContainer
var _facts: Label
var _story: Label
var _feel: Label
var _main_btn: Button
var _prev_btn: Button
var _next_btn: Button
var _back_btn: Button
var _foot: HBoxContainer
var _size: Dictionary = { "port": false, "unit": 1.0, "min": 0 }

func setup(make_button: Callable, make_label: Callable, stage: Callable) -> void:
	color = Color(0.075, 0.09, 0.115)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_svc = SubViewportContainer.new()
	_svc.stretch = true
	_svc.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_svc.gui_input.connect(_on_drag)
	add_child(_svc)
	var vp: SubViewport = stage.call(_svc)
	_cam = vp.get_node("Cam")
	_holder = Node3D.new()
	vp.add_child(_holder)
	_title = make_label.call("", 16, BauhausPalette.YELLOW)
	add_child(_title)
	_panel = VBoxContainer.new()
	add_child(_panel)
	_name = make_label.call("", 30)
	_panel.add_child(_name)
	_tag = make_label.call("", 15, Color(0.92, 0.88, 0.80, 0.78))
	_tag.clip_text = true
	_panel.add_child(_tag)
	_stats = GridContainer.new()
	_stats.columns = 2
	_panel.add_child(_stats)
	_stat_views = add_stats(_stats, make_label)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_texts = VBoxContainer.new()
	_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_texts)
	_facts = make_label.call("", 15, BauhausPalette.YELLOW)
	_story = make_label.call("", 15)
	_feel = make_label.call("", 15, Color("#9FD8C2"))
	for l: Label in [_facts, _story, _feel]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_texts.add_child(l)
	_main_btn = make_button.call("", BauhausPalette.YELLOW, BauhausPalette.INK)
	_main_btn.pressed.connect(_on_main)
	_panel.add_child(_main_btn)
	_foot = HBoxContainer.new()
	_panel.add_child(_foot)
	_prev_btn = make_button.call("VORIGES", Color(0.155, 0.185, 0.235))
	_prev_btn.pressed.connect(step.bind(-1))
	_next_btn = make_button.call("NÄCHSTES", Color(0.155, 0.185, 0.235))
	_next_btn.pressed.connect(step.bind(1))
	_back_btn = make_button.call("ZURÜCK", BauhausPalette.TEAL)
	_back_btn.pressed.connect(close)
	for b: Button in [_prev_btn, _next_btn, _back_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_foot.add_child(b)

## Name, number and bar for every value of a car. Also used in the workshop.
static func add_stats(into: GridContainer, make_label: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for st: Array in STATS:
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		var row := HBoxContainer.new()
		var l: Label = make_label.call(st[0], 13, Color(0.92, 0.88, 0.80, 0.78))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var v: Label = make_label.call("", 13)
		row.add_child(v)
		vb.add_child(row)
		var groove := ColorRect.new()
		groove.color = Color(1, 1, 1, 0.14)
		vb.add_child(groove)
		var bar := ColorRect.new()
		bar.anchor_bottom = 1.0
		groove.add_child(bar)
		into.add_child(vb)
		out.append({ "label": l, "value": v, "groove": groove, "bar": bar })
	return out

static func fill_stats(views: Array[Dictionary], spec: Dictionary) -> void:
	var ratios := CarCatalog.stat_ratios(spec)
	ratios["drift"] = clampf((float(spec["drift_steer_mult"]) - 1.28) / 0.56, 0.12, 1.0)
	ratios["brake"] = clampf((float(spec["brake"]) - 21.0) / 14.0, 0.12, 1.0)
	for i in range(STATS.size()):
		var u: float = ratios[STATS[i][1]]
		(views[i]["value"] as Label).text = "%d km/h" % roundi(float(spec["max_speed"]) * 4.9) if i == 0 else str(roundi(u * 10.0))
		(views[i]["bar"] as ColorRect).anchor_right = u
		(views[i]["bar"] as ColorRect).color = spec["tier_col"]

func open(save: SaveGame, car_idx: int, current: int) -> void:
	_save = save
	_current = current
	visible = true
	_show(car_idx)
	_main_btn.call_deferred("grab_focus")

func close() -> void:
	if not visible:
		return
	visible = false
	_drop_car()
	closed.emit()

## Through all cars from the slowest class to the fastest, own ones included.
func step(dir: int) -> void:
	var all := CarCatalog.rally_cars()
	_show(all[posmod(all.find(_car) + dir, all.size())])

func _item_id() -> String:
	return "car_" + str(CarCatalog.get_car(_car)["id"])

func _show(idx: int) -> void:
	_car = idx
	var spec := CarCatalog.get_car(idx)
	var info := CarStories.of(str(spec["id"]))
	_name.text = str(spec["name"]).to_upper()
	_tag.text = "Klasse %s  ·  %s" % [CarCatalog.class_of(idx), str(spec["tag"]).get_slice(" · ", 0)] # the rest is told below
	_facts.text = "Vorbild: %s  ·  %s  ·  %s" % [info["model"], info["land"], info["drive"]]
	_story.text = info["story"]
	_feel.text = "Fahrverhalten: " + str(info["feel"])
	_scroll.scroll_vertical = 0
	fill_stats(_stat_views, spec)
	refresh(_current)
	_show_car(spec)

func refresh(current: int) -> void:
	_current = current
	if _save == null:
		return
	var id := _item_id()
	_title.text = "FAHRZEUGE  ·  %d PUNKTE" % _save.points
	_arm_t = -1.0
	var col: Color = Color(0.155, 0.185, 0.235)
	var ink: Color = BauhausPalette.CREAM
	if Career.is_open(id, _save):
		_main_btn.text = "AKTUELLES AUTO" if _car == _current else "AUSWÄHLEN"
		if _car != _current:
			col = Color("#2F4A66")
	elif Career.can_buy(id, _save):
		_main_btn.text = "FREISCHALTEN  ·  %d PUNKTE" % Career.price(id)
		col = BauhausPalette.YELLOW
		ink = BauhausPalette.INK
		_arm_t = 0.35
	else:
		_main_btn.text = "%d PUNKTE  ·  DIR FEHLEN %d" % [Career.price(id), Career.price(id) - _save.points]
	for s: String in ["normal", "hover", "pressed", "focus"]:
		_main_btn.add_theme_stylebox_override(s, BauhausPalette.make_stylebox(col.lightened(0.0 if s in ["normal", "pressed"] else 0.10), BauhausPalette.CREAM if s == "focus" else Color(1, 1, 1, 0.2), 3 if s == "focus" else 1, Vector2.ZERO, 6))
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_main_btn.add_theme_color_override(s, ink)

func _on_main() -> void:
	var id := _item_id()
	if Career.is_open(id, _save):
		if _car != _current:
			picked.emit(_car)
			refresh(_car)
	elif Career.can_buy(id, _save):
		bought.emit(id)
		refresh(_car) # a new car is driven at once

func _drop_car() -> void:
	_shown = -1
	_arm_t = -1.0
	for ch: Node in _holder.get_children():
		_holder.remove_child(ch)
		ch.queue_free()

func _show_car(spec: Dictionary) -> void:
	if _shown == _car:
		return
	var arm := _arm_t
	_drop_car()
	_arm_t = arm
	_shown = _car
	_yaw = 145.0
	var car := CarModel.create_car(spec, _save.build(str(spec["id"])))
	if car != null:
		_holder.add_child(car)

func _on_drag(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw -= (ev as InputEventMouseMotion).relative.x / maxf(_svc.size.y, 1.0) * 260.0

func _process(delta: float) -> void:
	if not visible:
		return
	if _arm_t > 0.0:
		_arm_t -= delta
		if _arm_t <= 0.0:
			armed.emit(_item_id())
	_yaw += delta * 14.0
	var yaw := deg_to_rad(_yaw)
	var far: float = 7.0 * clampf(1.45 * _svc.size.y / maxf(_svc.size.x, 1.0), 0.92, 2.0) # narrow pictures need more distance
	_cam.position = Vector3(sin(yaw) * 0.956, 0.292, cos(yaw) * 0.956) * far + Vector3(0, 0.5, 0)
	_cam.look_at(Vector3(0, 0.5, 0), Vector3.UP)

## --- Layout and navigation, like in the garage ---

func layout(vp: Vector2, is_port: bool, unit: float, min_font: int, sa: Dictionary) -> void:
	_size = { "port": is_port, "unit": unit if min_font > 0 else 1.0, "min": min_font }
	var l: float = float(sa["left"]) + _px(22, 10)
	var r: float = vp.x - float(sa["right"]) - _px(22, 10)
	var t: float = float(sa["top"]) + _px(18, 8)
	var b: float = vp.y - float(sa["bottom"]) - _px(22, 8)
	_title.position = Vector2(l, t)
	var box: Vector2
	if is_port:
		var ph: float = clampf(_px(0, 440), (b - t) * 0.5, (b - t) * 0.74)
		_svc.position = Vector2(0, t + _px(30, 18))
		_svc.size = Vector2(vp.x, b - ph - _svc.position.y)
		_panel.position = Vector2(l, b - ph)
		box = Vector2(r - l, ph)
	else:
		var pw: float = clampf(vp.x * 0.52, 0.0, _px(700, 480))
		_svc.position = Vector2(0, t + _px(20, 10))
		_svc.size = Vector2(r - pw - _px(16, 8), b - _svc.position.y)
		_panel.position = Vector2(r - pw, t)
		box = Vector2(pw, b - t)
	# A phone on its side is low: everything in one row leaves room for the text
	var low: bool = not is_port and min_font > 0
	_prev_btn.text = "‹" if low else "VORIGES"
	_next_btn.text = "›" if low else "NÄCHSTES"
	if low != (_main_btn.get_parent() == _foot):
		_main_btn.reparent(_foot if low else _panel, false)
		if low:
			_foot.move_child(_main_btn, 0)
		else:
			_panel.move_child(_main_btn, _foot.get_index())
	_main_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_btn.size_flags_stretch_ratio = 2.6 if low else 1.0
	for c: Button in [_prev_btn, _next_btn]:
		c.size_flags_stretch_ratio = 0.5 if low else 1.0
	for c: Label in [_facts, _story, _feel]:
		c.custom_minimum_size.x = box.x - _px(14, 10) # without it the text wraps at zero width
	_panel.set_deferred("size", box)
	_fs(_title, 16, 12)
	_fs(_name, 30, 18)
	_fs(_tag, 15, 11.5)
	for c: Label in [_facts, _story, _feel]:
		_fs(c, 19, 12.5)
	for v: Dictionary in _stat_views:
		_fs(v["label"], 13, 10)
		_fs(v["value"], 13, 10)
		(v["groove"] as ColorRect).custom_minimum_size.y = _px(7, 4)
	_stats.columns = 2 if is_port else 3
	_stats.add_theme_constant_override("h_separation", int(_px(18, 12)))
	_stats.add_theme_constant_override("v_separation", int(_px(8, 3)))
	_panel.add_theme_constant_override("separation", int(_px(12, 5)))
	_texts.add_theme_constant_override("separation", int(_px(10, 5)))
	_foot.add_theme_constant_override("separation", int(_px(10, 6)))
	for c: Button in [_main_btn, _prev_btn, _next_btn, _back_btn]:
		_fs(c, 17, 13)
		c.custom_minimum_size = Vector2(0, _px(52, 40))

func _px(desktop: float, phone_css: float) -> float:
	return phone_css * float(_size["unit"]) if int(_size["min"]) > 0 else desktop

func _fs(c: Control, desktop: float, phone_css: float) -> void:
	c.add_theme_font_size_override("font_size", maxi(int(_px(desktop, phone_css)), int(_size["min"])))

func nav_buttons() -> Array[Button]:
	return [_main_btn, _prev_btn, _next_btn, _back_btn]
