class_name Garage
extends ColorRect

## The own cars on one page. A tap makes a car the current one of its class: the menu only asks for the class and
## then drives this one. Locked cars are not listed, a button leads to the page where they are sold.

signal picked(car_idx: int)
signal workshop_wanted(car_idx: int)
signal unlocks_wanted
signal closed

const IDLE_COL := Color(0.155, 0.185, 0.235)

var _save: SaveGame
var _car: int = 1
var _make_btn: Callable
var _svc: SubViewportContainer
var _cam: Camera3D
var _holder: Node3D
var _shown: String = ""
var _yaw: float = 145.0
var _title: Label
var _name: Label
var _tag: Label
var _panel: VBoxContainer
var _panel_size := Vector2.ZERO
var _hint: Label
var _scroll: ScrollContainer
var _grid: GridContainer
var _cards: Array[Dictionary] = [] # btn, car
var _foot: HBoxContainer
var _shop_btn: Button
var _unlock_btn: Button
var _back_btn: Button
var _size: Dictionary = { "port": false, "mob": false, "unit": 1.0, "min": 0 }

func setup(make_button: Callable, make_label: Callable, stage: Callable) -> void:
	_make_btn = make_button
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
	_title = make_label.call("GARAGE", 30)
	add_child(_title)
	_name = make_label.call("", 24, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_name)
	_tag = make_label.call("", 14, Color(0.92, 0.88, 0.80, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
	_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_tag)

	_panel = VBoxContainer.new()
	add_child(_panel)
	_hint = make_label.call("Tippe ein Auto an, um es zu fahren. Jede Klasse merkt sich ihr aktuelles Auto.", 14, BauhausPalette.YELLOW)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_hint)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_panel.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	_unlock_btn = _make_btn.call("", IDLE_COL, BauhausPalette.YELLOW)
	_unlock_btn.pressed.connect(func(): unlocks_wanted.emit())
	_panel.add_child(_unlock_btn)
	_foot = HBoxContainer.new()
	_panel.add_child(_foot)
	_shop_btn = _make_btn.call("WERKSTATT", BauhausPalette.YELLOW, BauhausPalette.INK)
	_shop_btn.pressed.connect(func(): workshop_wanted.emit(_car))
	_back_btn = _make_btn.call("FERTIG", BauhausPalette.TEAL)
	_back_btn.pressed.connect(close)
	for b: Button in [_shop_btn, _back_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_foot.add_child(b)

func open(save: SaveGame, car_idx: int) -> void:
	_save = save
	visible = true
	refresh(car_idx)
	focus_car()

func close() -> void:
	if not visible:
		return
	visible = false
	_drop_car()
	closed.emit()

func focus_car() -> void:
	for c: Dictionary in _cards:
		if c["car"] == _car:
			(c["btn"] as Button).call_deferred("grab_focus")

static func owned(save: SaveGame) -> Array[int]:
	return CarCatalog.listed().filter(func(i: int) -> bool: return Career.is_open("car_" + CarCatalog.get_car_resource(i).id, save))

func refresh(car_idx: int) -> void:
	_car = car_idx
	var cars := owned(_save)
	if _cards.map(func(c: Dictionary) -> int: return c["car"]) != cars:
		_cards.clear()
		for ch: Node in _grid.get_children():
			_grid.remove_child(ch)
			ch.queue_free()
		for i: int in cars:
			var b: Button = _make_btn.call("", IDLE_COL)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.mouse_filter = Control.MOUSE_FILTER_PASS # a finger on a card can scroll too
			b.clip_text = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(func(): picked.emit(i))
			_grid.add_child(b)
			_cards.append({ "btn": b, "car": i })
		_apply_sizes()
	for c: Dictionary in _cards:
		_paint(c["btn"], c["car"])
	var locked: int = CarCatalog.rally_cars().size() - cars.filter(func(i: int) -> bool: return not CarCatalog.HIDDEN.has(i)).size()
	_unlock_btn.visible = locked > 0
	_unlock_btn.text = "NOCH %d GESPERRT · FREISCHALTEN" % locked
	var spec := CarCatalog.get_car(_car)
	_name.text = str(spec["name"]).to_upper()
	_tag.text = str(spec["tag"])
	_shop_btn.visible = CarParts.can_rebuild(str(spec["id"]))
	_show_car(spec)

func _paint(b: Button, idx: int) -> void:
	var spec := CarCatalog.get_car(idx)
	var cls := CarCatalog.class_of(idx)
	var is_fav: bool = Career.favourite(cls, _save) == idx
	b.text = "%s   %s\n%s" % [cls, spec["name"], "FÄHRST DU JETZT" if idx == _car else ("AKTUELLES AUTO" if is_fav else "WÄHLEN")]
	var col: Color = spec["tier_col"]
	var bg := IDLE_COL.lerp(col, 0.55 if idx == _car else (0.24 if is_fav else 0.06))
	for st: Array in [["normal", 0.0], ["hover", 0.10], ["pressed", -0.08], ["focus", 0.10]]:
		var c := bg.lightened(float(st[1])) if float(st[1]) >= 0.0 else bg.darkened(-float(st[1]))
		var focus: bool = st[0] == "focus"
		var sb := BauhausPalette.make_stylebox(c, BauhausPalette.YELLOW if focus else (BauhausPalette.CREAM if idx == _car else Color(col, 0.75)), 3 if focus else (2 if idx == _car else 1), Vector2.ZERO, 6)
		sb.content_margin_left = _px(14, 10)
		sb.content_margin_right = _px(6, 5)
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		b.add_theme_stylebox_override(st[0], sb)

func _drop_car() -> void:
	_shown = ""
	for ch: Node in _holder.get_children():
		_holder.remove_child(ch)
		ch.queue_free()

func _show_car(spec: Dictionary) -> void:
	var build := _save.build(str(spec["id"]))
	var key := "%s %s" % [spec["id"], build]
	if key == _shown:
		return
	_drop_car()
	_shown = key
	var car := CarModel.create_car(spec, build)
	if car != null:
		if bool(spec.get("two_wheels", false)):
			car.scale = Vector3.ONE * 0.58 # a standing rider is much taller than a car
		elif car is PonyRig:
			car.scale = Vector3.ONE * 0.72
		_holder.add_child(car)

func _on_drag(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw -= (ev as InputEventMouseMotion).relative.x / maxf(_svc.size.y, 1.0) * 260.0

func _process(delta: float) -> void:
	if not visible:
		return
	_yaw += delta * 14.0
	var yaw := deg_to_rad(_yaw)
	var far: float = 7.0 * clampf(1.45 * _svc.size.y / maxf(_svc.size.x, 1.0), 0.92, 2.0) # narrow pictures need more distance
	_cam.position = Vector3(sin(yaw) * 0.956, 0.292, cos(yaw) * 0.956) * far + Vector3(0, 0.5, 0)
	_cam.look_at(Vector3(0, 0.5, 0), Vector3.UP)

## --- Layout and navigation, like in the workshop ---

func layout(vp: Vector2, is_port: bool, is_mob: bool, unit: float, min_font: int, sa: Dictionary) -> void:
	_size = { "port": is_port, "mob": is_mob, "unit": unit if min_font > 0 else 1.0, "min": min_font }
	var l: float = float(sa["left"]) + _px(18, 10)
	var r: float = vp.x - float(sa["right"]) - _px(18, 10)
	var t: float = float(sa["top"]) + _px(14, 8)
	var b: float = vp.y - float(sa["bottom"]) - _px(18, 8)
	var head: float = _px(44, 30)
	var names: float = _px(72, 50)
	if is_port:
		var ph: float = maxf(_px(0, 400), (b - t) * 0.56)
		_svc.position = Vector2(0, t + head)
		_svc.size = Vector2(vp.x, b - ph - names - _svc.position.y)
		_panel.position = Vector2(l, b - ph)
		_panel_size = Vector2(r - l, ph)
		_name.position = Vector2(l, b - ph - names)
		_name.size.x = r - l
	else:
		var pw: float = clampf(vp.x * 0.48, 0.0, _px(620, 440))
		_svc.position = Vector2(0, t + head * 0.5)
		_svc.size = Vector2(r - pw - _px(12, 8), b - names - _svc.position.y)
		_panel.position = Vector2(r - pw, t)
		_panel_size = Vector2(pw, b - t)
		_name.position = Vector2(l, b - names)
		_name.size.x = _svc.size.x - l
	_tag.position = Vector2(_name.position.x, _name.position.y + _px(34, 23))
	_tag.size = Vector2(_name.size.x, 0)
	_title.position = Vector2(l, t)
	_hint.custom_minimum_size.x = _panel_size.x # without it the text wraps at zero width and blows up the panel
	_panel.set_deferred("size", _panel_size)
	_apply_sizes()
	if _save != null:
		for c: Dictionary in _cards:
			_paint(c["btn"], c["car"])

func _px(desktop: float, phone_css: float) -> float:
	return phone_css * float(_size["unit"]) if int(_size["min"]) > 0 else desktop

func _fs(c: Control, desktop: float, phone_css: float) -> void:
	c.add_theme_font_size_override("font_size", maxi(int(_px(desktop, phone_css)), int(_size["min"])))

func _apply_sizes() -> void:
	_fs(_title, 28, 17)
	_fs(_name, 24, 17)
	_fs(_tag, 14, 11.5)
	_fs(_hint, 14, 12)
	_panel.add_theme_constant_override("separation", int(_px(12, 6)))
	_foot.add_theme_constant_override("separation", int(_px(12, 8)))
	_grid.columns = 2
	for k: String in ["h_separation", "v_separation"]:
		_grid.add_theme_constant_override(k, int(_px(8, 6)))
	for c: Dictionary in _cards:
		_fs(c["btn"], 15, 12)
		(c["btn"] as Button).add_theme_constant_override("line_spacing", 0)
		(c["btn"] as Button).custom_minimum_size = Vector2(0, _px(68, 48))
	for b: Button in [_unlock_btn, _shop_btn, _back_btn]:
		_fs(b, 16, 13)
		b.custom_minimum_size = Vector2(0, _px(50, 44))

func nav_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for c: Dictionary in _cards:
		out.append(c["btn"])
	for b: Button in [_unlock_btn, _shop_btn, _back_btn]:
		if b.visible:
			out.append(b)
	return out
