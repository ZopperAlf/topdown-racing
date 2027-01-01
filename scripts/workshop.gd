class_name Workshop
extends ColorRect

## Page of the main menu where the player dresses up the cars he owns. The camera flies to the part that is being
## changed, "GANZES AUTO" shows the whole car. Parts can be tried on for free, only buying costs points.

signal event(kind: String) # click, fit, buy, poor: for the sounds
signal horn_tried(car: String, id: String)
signal closed(car_idx: int, changed: bool)

const FREE_COL := Color("#24594A")
const TRIAL_COL := Color("#9A6A14")
const IDLE_COL := Color("#2F4A66")
## title, slots
const TABS: Array = [
	["GANZES AUTO", []], ["LACK", ["paint"]], ["FRONT", ["front", "lamps"]], ["HAUBE, DACH", ["hood", "roof"]],
	["SEITE", ["wide", "skirt"]], ["HECK", ["rear", "exhaust"]], ["SPOILER", ["wing"]], ["FELGEN, HUPE", ["rims", "horn"]],
]
## Camera: degrees around the car (0 = from behind, 90 = from the right), degrees up, distance, where it looks
const VIEWS := {
	"": [145.0, 17.0, 7.0, Vector3(0, 0.55, 0)],
	"paint": [122.0, 30.0, 6.9, Vector3(0, 0.55, 0)],
	"front": [152.0, 11.0, 4.0, Vector3(0, 0.45, -1.45)],
	"lamps": [162.0, 14.0, 4.3, Vector3(0, 0.62, -1.3)],
	"lamps_roof": [158.0, 16.0, 4.4, Vector3(0, 1.10, -0.4)],
	"hood": [155.0, 33.0, 4.2, Vector3(0, 0.85, -0.95)],
	"roof": [140.0, 30.0, 4.4, Vector3(0, 1.30, 0.25)],
	"wide": [128.0, 15.0, 5.4, Vector3(0.3, 0.45, -0.1)],
	"skirt": [106.0, 9.0, 4.2, Vector3(0.7, 0.40, 0.05)],
	"rear": [28.0, 9.0, 4.0, Vector3(0, 0.42, 1.5)],
	"exhaust": [18.0, 7.0, 3.2, Vector3(0, 0.34, 1.7)],
	"exhaust_side": [66.0, 11.0, 3.5, Vector3(0.9, 0.32, 0.55)],
	"wing": [36.0, 19.0, 4.7, Vector3(0, 1.00, 1.45)],
	"horn": [156.0, 13.0, 4.6, Vector3(0, 0.50, -1.3)],
	"rims": [102.0, 7.0, 3.0, Vector3(0.9, 0.38, -1.15)],
}
const FLY_TIME := 0.16 # s, time constant of the camera

var _save: SaveGame
var _car: int = 0
var _spec: Dictionary = {}
var _tab: int = 0
var _trial_slot: String = "" # tried on, but not bought
var _trial_id: String = ""
var _changed: bool = false
var _start_car: int = 0
var _first_car: int = 0 # shown first

var _view := Vector3.ZERO # yaw, pitch, distance
var _at := Vector3.ZERO
var _goal_view := Vector3.ZERO
var _goal_at := Vector3.ZERO
var _spin: bool = false

var _svc: SubViewportContainer
var _cam: Camera3D
var _holder: Node3D
var _title: Label
var _car_row: HBoxContainer
var _prev_btn: Button
var _next_btn: Button
var _car_lbl: Label
var _panel: VBoxContainer
var _tabs: GridContainer
var _tab_btns: Array[Button] = []
var _scroll: ScrollContainer
var _body: VBoxContainer
var _info: Label
var _foot: HBoxContainer
var _buy_btn: Button
var _stock_btn: Button
var _back_btn: Button
var _opts: Array[Dictionary] = [] # btn, slot, id
var _heads: Array[Label] = []
var _grids: Array[GridContainer] = []
var _make_btn: Callable # the buttons look like everywhere in the menu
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

	_title = make_label.call("WERKSTATT", 30)
	add_child(_title)
	_car_row = HBoxContainer.new()
	_car_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_car_row.add_theme_constant_override("separation", 10)
	add_child(_car_row)
	_prev_btn = _button("<", IDLE_COL)
	_prev_btn.accessibility_name = "Voriges Auto"
	_prev_btn.pressed.connect(step_car.bind(-1))
	_car_lbl = make_label.call("", 20, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_next_btn = _button(">", IDLE_COL)
	_next_btn.accessibility_name = "Nächstes Auto"
	_next_btn.pressed.connect(step_car.bind(1))
	for c: Control in [_prev_btn, _car_lbl, _next_btn]:
		_car_row.add_child(c)

	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 12)
	add_child(_panel)
	_tabs = GridContainer.new()
	_panel.add_child(_tabs)
	for i in range(TABS.size()):
		var b := _button(str(TABS[i][0]), IDLE_COL)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): event.emit("click"); show_tab(i))
		_tabs.add_child(b)
		_tab_btns.append(b)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Only the middle scrolls: the buttons below it stay on the screen however much there is to choose from
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.add_child(_body)
	_panel.add_child(_scroll)
	_info = make_label.call("", 15, BauhausPalette.YELLOW)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_info)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 12)
	_panel.add_child(_foot)
	_buy_btn = _button("KAUFEN", BauhausPalette.RED)
	_buy_btn.pressed.connect(_on_buy)
	_stock_btn = _button("ALLES AUF SERIE", IDLE_COL)
	_stock_btn.pressed.connect(_on_stock)
	_back_btn = _button("FERTIG", BauhausPalette.TEAL)
	_back_btn.pressed.connect(close)
	for b: Button in [_buy_btn, _stock_btn, _back_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_foot.add_child(b)

func _button(text: String, col: Color) -> Button:
	var b: Button = _make_btn.call(text, col)
	_paint(b, col, false)
	return b

static func _paint(b: Button, col: Color, marked: bool) -> void:
	for st: Array in [["normal", 0.0], ["hover", 0.10], ["pressed", -0.08], ["focus", 0.10]]:
		var c := col.lightened(float(st[1])) if float(st[1]) >= 0.0 else col.darkened(-float(st[1]))
		var focus: bool = st[0] == "focus"
		var sb := BauhausPalette.make_stylebox(c, BauhausPalette.CREAM if focus else (BauhausPalette.YELLOW if marked else Color(1, 1, 1, 0.18)), 3 if focus or marked else 1, Vector2.ZERO, 6)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		b.add_theme_stylebox_override(st[0], sb)

## --- Opening, cars, tabs ---

func open(save: SaveGame, car_idx: int) -> void:
	_save = save
	_changed = false
	_start_car = car_idx
	_car = car_idx
	if not _is_owned_car(_car):
		_car = owned_cars()[0]
	_first_car = _car
	visible = true
	_load_car()
	show_tab(0)
	_view = _goal_view + Vector3(-50, 6, 2.0) # fly in
	_at = _goal_at
	_tab_btns[0].call_deferred("grab_focus")

func close() -> void:
	if not visible:
		return
	visible = false
	for ch: Node in _holder.get_children():
		ch.queue_free()
	if _car == _first_car and not _changed:
		_car = _start_car # came with a vehicle that cannot be rebuilt
	closed.emit(_car, _changed or _car != _start_car)

func owned_cars() -> Array[int]:
	var out: Array[int] = []
	for i in CarCatalog.listed():
		if _is_owned_car(i):
			out.append(i)
	return out

func _is_owned_car(idx: int) -> bool:
	var id := CarCatalog.get_car_resource(idx).id
	return CarParts.can_rebuild(id) and Career.is_open("car_" + id, _save)

func step_car(dir: int) -> void:
	var cars := owned_cars()
	if cars.size() < 2:
		return
	event.emit("click")
	_car = cars[posmod(cars.find(_car) + dir, cars.size())]
	_load_car()
	show_tab(_tab)

func _load_car() -> void:
	_spec = CarCatalog.get_car(_car)
	var cars := owned_cars()
	_car_lbl.text = "%s\nAuto %d von %d" % [_spec["name"], cars.find(_car) + 1, cars.size()]
	_prev_btn.visible = cars.size() > 1
	_next_btn.visible = cars.size() > 1

func car_id() -> String:
	return str(_spec["id"])

func show_tab(i: int) -> void:
	_tab = i
	_trial_slot = ""
	_trial_id = ""
	_info.text = ""
	var slots: Array = TABS[i][1]
	for ch: Node in _body.get_children():
		_body.remove_child(ch)
		ch.queue_free()
	_scroll.scroll_vertical = 0
	_opts.clear()
	_heads.clear()
	_grids.clear()
	if slots.is_empty():
		_add_summary()
	for slot: String in slots:
		var head := Label.new()
		head.text = CarParts.SLOT_TITLES[slot]
		head.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80, 0.80))
		_body.add_child(head)
		_heads.append(head)
		var grid := GridContainer.new()
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		_body.add_child(grid)
		_grids.append(grid)
		for o: Array in CarParts.options(car_id(), slot):
			var b := _button("", IDLE_COL)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.mouse_filter = Control.MOUSE_FILTER_PASS # a finger on a button can scroll too
			b.pressed.connect(_on_option.bind(slot, str(o[0])))
			grid.add_child(b)
			_opts.append({ "btn": b, "slot": slot, "id": str(o[0]), "title": str(o[1]) })
	fly_to("" if slots.is_empty() else str(slots[0]))
	_apply_sizes()
	_refresh()
	_rebuild_car()

func _add_summary() -> void:
	var l := Label.new()
	var build := _save.build(car_id())
	var lines: PackedStringArray = []
	for slot: String in CarParts.SLOTS:
		if str(build.get(slot, "")) != "":
			lines.append("%s: %s" % [CarParts.SLOT_TITLES[slot].capitalize(), CarParts.title(car_id(), slot, build[slot]).capitalize()])
	l.text = "Alles im Serienzustand." if lines.is_empty() else ("  ·  " if _size["mob"] and not _size["port"] else "\n").join(lines)
	l.text += "\n\nWähle oben einen Bereich. Anprobieren kostet nichts."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", BauhausPalette.CREAM)
	_body.add_child(l)
	_heads.append(l)

## --- Trying on and buying ---

func _on_option(slot: String, id: String) -> void:
	var car := car_id()
	_trial_slot = ""
	_trial_id = ""
	if CarParts.is_owned(car, slot, id, _save):
		if str(_save.build(car).get(slot, "")) != id:
			CarParts.fit(car, slot, id, _save)
			_changed = true
		_info.text = ""
		if slot != "horn":
			event.emit("fit")
	else:
		_trial_slot = slot
		_trial_id = id
		var cost := CarParts.price(car, slot, id)
		var what := "%s, für alle Autos" % CarParts.title(car, slot, id) if slot == "rims" else CarParts.title(car, slot, id)
		_info.text = "Anprobe: %s." % what if _save.points >= cost else "Anprobe: %s. Dir fehlen noch %d Punkte." % [what, cost - _save.points]
		if slot != "horn":
			event.emit("click")
	if slot == "horn":
		horn_tried.emit(car, id)
	fly_to(slot + "_" + id if VIEWS.has(slot + "_" + id) else slot)
	_refresh()
	_rebuild_car()

func _on_buy() -> void:
	if _trial_slot == "":
		return
	if not CarParts.buy(car_id(), _trial_slot, _trial_id, _save):
		event.emit("poor")
		return
	_info.text = "%s ist montiert!" % CarParts.title(car_id(), _trial_slot, _trial_id)
	for o: Dictionary in _opts:
		if o["slot"] == _trial_slot and o["id"] == _trial_id:
			(o["btn"] as Button).call_deferred("grab_focus") # the buy button disappears
	_trial_slot = ""
	_trial_id = ""
	_changed = true
	event.emit("buy")
	_refresh()

func _on_stock() -> void:
	_save.builds.erase(car_id())
	_save.store()
	_changed = true
	event.emit("fit")
	show_tab(0)
	_back_btn.call_deferred("grab_focus")

func shown_build() -> Dictionary:
	var b := _save.build(car_id())
	if _trial_slot != "":
		b[_trial_slot] = _trial_id
	return b

func _refresh() -> void:
	var build := _save.build(car_id())
	_title.text = "WERKSTATT  ·  %d PUNKTE" % _save.points
	for i in range(_tab_btns.size()):
		_paint(_tab_btns[i], BauhausPalette.RED if i == _tab else IDLE_COL, false)
	for o: Dictionary in _opts:
		var b: Button = o["btn"]
		var owned := CarParts.is_owned(car_id(), o["slot"], o["id"], _save)
		var fitted: bool = str(build.get(o["slot"], "")) == o["id"]
		var tried: bool = o["slot"] == _trial_slot and o["id"] == _trial_id
		var cost := CarParts.price(car_id(), o["slot"], o["id"])
		b.text = "%s\n%s" % [o["title"], "MONTIERT" if fitted else ("ANPROBE · %d P" % cost if tried else ("VORHANDEN" if owned else "%d P" % cost))]
		_paint(b, FREE_COL if fitted else (TRIAL_COL if tried else IDLE_COL), fitted or tried)
	_buy_btn.visible = _trial_slot != ""
	if _trial_slot != "":
		var cost := CarParts.price(car_id(), _trial_slot, _trial_id)
		_buy_btn.text = "KAUFEN · %d P" % cost
		_buy_btn.disabled = _save.points < cost
		_buy_btn.modulate.a = 0.5 if _buy_btn.disabled else 1.0
	_stock_btn.visible = _tab == 0 and not build.is_empty()

func _rebuild_car() -> void:
	for ch: Node in _holder.get_children():
		_holder.remove_child(ch)
		ch.queue_free()
	var car := CarModel.create_car(_spec, shown_build())
	if car != null:
		_holder.add_child(car)

## --- Camera ---

func fly_to(view: String) -> void:
	var v: Array = VIEWS[view]
	_spin = view == ""
	var yaw: float = float(v[0])
	_goal_view = Vector3(_view.x + wrapf(yaw - _view.x, -180.0, 180.0), float(v[1]), float(v[2])) # the short way round
	_goal_at = v[3]
	if view == "rims":
		_goal_at = Vector3(float(_spec["wheel_x"]), 0.37, float(_spec["front_z"]))

func _on_drag(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var d: Vector2 = (ev as InputEventMouseMotion).relative / maxf(_svc.size.y, 1.0)
		_spin = false
		_goal_view.x -= d.x * 260.0
		_goal_view.y = clampf(_goal_view.y + d.y * 120.0, 3.0, 70.0)

func _process(delta: float) -> void:
	if not visible:
		return
	if _spin:
		_goal_view.x += delta * 14.0
	var k := 1.0 - exp(-delta / FLY_TIME)
	_view = _view.lerp(_goal_view, k)
	_at = _at.lerp(_goal_at, k)
	var yaw := deg_to_rad(_view.x)
	var pitch := deg_to_rad(_view.y)
	var aspect: float = _svc.size.x / maxf(_svc.size.y, 1.0)
	var far: float = _view.z * clampf(1.45 / aspect, 0.92, 2.0) # narrow pictures need more distance
	_cam.position = _at + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * far
	_cam.position.y = maxf(_cam.position.y, 0.15)
	_cam.look_at(_at, Vector3.UP)

## --- Layout and navigation ---

## unit: canvas units per CSS pixel on phones, sa: safe margins
func layout(vp: Vector2, is_port: bool, is_mob: bool, unit: float, min_font: int, sa: Dictionary) -> void:
	_size = { "port": is_port, "mob": is_mob, "unit": unit if min_font > 0 else 1.0, "min": min_font }
	var l: float = float(sa["left"]) + _px(18, 10)
	var r: float = vp.x - float(sa["right"]) - _px(18, 10)
	var t: float = float(sa["top"]) + _px(14, 8)
	var b: float = vp.y - float(sa["bottom"]) - _px(18, 8)
	var head: float = _px(44, 30)
	var row: float = _px(56, 44)
	if is_port:
		var ph: float = maxf(_px(0, 418), (b - t) * 0.50)
		_svc.position = Vector2(0, t + head)
		_svc.size = Vector2(vp.x, b - ph - _svc.position.y)
		_panel.position = Vector2(l, b - ph)
		_panel.size = Vector2(r - l, ph)
		_car_row.position = Vector2(l, b - ph - row - _px(6, 6))
		_car_row.size = Vector2(r - l, row)
	else:
		var pw: float = clampf(vp.x * (0.48 if is_mob else 0.40), 0.0, _px(600, 440))
		_svc.position = Vector2(0, t + head * 0.5)
		_svc.size = Vector2(r - pw - _px(12, 8), b - row * (0.9 if is_mob else 0.6) - _svc.position.y)
		_panel.position = Vector2(r - pw, t)
		_panel.size = Vector2(pw, b - t)
		_car_row.position = Vector2(l, b - row)
		_car_row.size = Vector2(_svc.size.x - l, row)
	_title.position = Vector2(l, t)
	_apply_sizes()

func _px(desktop: float, phone_css: float) -> float:
	return phone_css * float(_size["unit"]) if int(_size["min"]) > 0 else desktop

func _fs(c: Control, desktop: float, phone_css: float) -> void:
	c.add_theme_font_size_override("font_size", maxi(int(_px(desktop, phone_css)), int(_size["min"])))

func _apply_sizes() -> void:
	var port: bool = _size["port"]
	var tap: float = _px(44, 44)
	_fs(_title, 28, 17)
	_fs(_car_lbl, 18, 13)
	_car_lbl.custom_minimum_size.x = _px(230, 150)
	for b: Button in [_prev_btn, _next_btn]:
		_fs(b, 22, 18)
		b.custom_minimum_size = Vector2(_px(56, 48), tap)
	_panel.add_theme_constant_override("separation", int(_px(14, 6)))
	_body.add_theme_constant_override("separation", int(_px(8, 3)))
	_tabs.columns = 4
	for g: GridContainer in [_tabs] + _grids:
		g.add_theme_constant_override("h_separation", int(_px(8, 5)))
		g.add_theme_constant_override("v_separation", int(_px(8, 5)))
	for b: Button in _tab_btns:
		_fs(b, 13, 11)
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, tap)
	for h: Label in _heads:
		_fs(h, 15 if _opts.is_empty() else 13, 13 if _opts.is_empty() else 11)
	for g: GridContainer in _grids:
		g.columns = 4 if g.get_child_count() == 4 and not port else 3
	for o: Dictionary in _opts:
		_fs(o["btn"], 14, 11.5)
		(o["btn"] as Button).add_theme_constant_override("line_spacing", 0)
		(o["btn"] as Button).custom_minimum_size = Vector2(0, _px(62, 48 if port else 44))
		(o["btn"] as Button).clip_text = true
	_fs(_info, 15, 12)
	for b: Button in [_buy_btn, _stock_btn, _back_btn]:
		_fs(b, 17, 14)
		b.custom_minimum_size = Vector2(0, _px(52, 46 if port else 44))

func nav_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for b: Button in [_prev_btn, _next_btn] + _tab_btns:
		out.append(b)
	for o: Dictionary in _opts:
		out.append(o["btn"])
	for b: Button in [_buy_btn, _stock_btn, _back_btn]:
		out.append(b)
	return out.filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled)
