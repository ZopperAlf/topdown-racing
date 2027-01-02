class_name Workshop
extends ColorRect

## Page of the main menu: showroom with the chosen car big in front, its values and the next two cars on each side. Own cars
## can be dressed up: the camera flies to the part that is being changed, "ÜBERSICHT" shows the whole car. Parts can
## be tried on for free, only buying costs points. Every car, locked ones too, can be taken to the test track.

signal event(kind: String) # click, fit, buy, poor: for the sounds
signal horn_tried(car: String, id: String)
signal closed(car_idx: int, changed: bool)
signal test_wanted(car_idx: int)
signal unlock_wanted(item_id: String)
signal armed(item_id: String) # a car that can be bought has been looked at for a moment: time to prepare its entrance

const FREE_COL := Color("#24594A")
const TRIAL_COL := Color("#9A6A14")
const IDLE_COL := Color("#2F4A66")
## title, slots
const TABS: Array = [
	["ÜBERSICHT", []], ["LACK", ["paint"]], ["FRONT", ["front", "lamps"]], ["HAUBE, DACH", ["hood", "roof"]],
	["SEITE", ["wide", "skirt"]], ["HECK", ["rear", "exhaust"]], ["SPOILER", ["wing"]], ["FELGEN/HUPE", ["rims", "horn"]],
]
const BUILD_MS := 2.5 # per picture of the screen, for the small cars
## Camera: degrees around the car (0 = from behind, 90 = from the right), degrees up, distance, where it looks
const VIEWS := {
	"": [145.0, 17.0, 9.2, Vector3(0, 0.62, 0)], # the other cars stand beside it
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
var _arm_t: float = -1.0

var _view := Vector3.ZERO # yaw, pitch, distance
var _at := Vector3.ZERO
var _goal_view := Vector3.ZERO
var _goal_at := Vector3.ZERO
var _spin: bool = false
var _far: float = 0.0
var _glow: GradientTexture2D

var _svc: SubViewportContainer
var _cam: Camera3D
var _holder: Node3D
var _title: Label
var _classes: HBoxContainer
var _class_btns: Dictionary = {} # class -> button
var _plate: Button # name of the chosen car: left and right change it
var _arc: Control # the small cars on both sides; a finger or the mouse wheel on it changes the car
var _studio: Control # small pictures are taken here
var _cards: Array[Dictionary] = [] # car, box, vp, cam, holder, pic, name, shot (what the picture shows)
var _shooting: int = -1 # card in front of the camera
var _shoot_wait: int = 0
var _drag_from: float = 0.0
var _turning: bool = false # the finger began on the big car
var _slide: Tween
var _by_key: bool = true # the plate was pressed without the mouse
var _hand_t: float = 0.0 # s until the car turns by itself again
var _swiped: bool = false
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
var _stats: GridContainer
var _stat_views: Array[Dictionary] = []
var _test_btn: Button
var _make_label: Callable
var _make_stage: Callable
var _make_btn: Callable # the buttons look like everywhere in the menu
var _size: Dictionary = { "port": false, "mob": false, "unit": 1.0, "min": 0 }

func setup(make_button: Callable, make_label: Callable, stage: Callable) -> void:
	_make_btn = make_button
	_make_label = make_label
	_make_stage = stage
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
	_arc = Control.new()
	_arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arc.draw.connect(_draw_floor)
	add_child(_arc)
	move_child(_arc, 0) # the big car stands in front of it
	_classes = HBoxContainer.new()
	add_child(_classes)
	for cls: String in CarCatalog.CLASSES + [CarCatalog.DESERT, CarCatalog.FUN]:
		var b := _button(cls, IDLE_COL)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.accessibility_name = "Klasse " + cls
		b.custom_minimum_size = Vector2.ZERO
		b.pressed.connect(_choose_class.bind(cls))
		_classes.add_child(b)
		_class_btns[cls] = b
	_plate = _button("", IDLE_COL)
	_plate.pressed.connect(func():
		step_car(-1 if not _by_key and _plate.get_local_mouse_position().x < _plate.size.x * 0.5 else 1)
		_by_key = true
	)
	_plate.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton:
			_by_key = false
	)
	add_child(_plate)
	_studio = Control.new()
	_studio.visible = false
	add_child(_studio)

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
	_stock_btn = _button("AUF SERIE", IDLE_COL)
	_stock_btn.pressed.connect(_on_stock)
	_test_btn = _button("PROBEFAHRT", BauhausPalette.YELLOW)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_test_btn.add_theme_color_override(s, BauhausPalette.INK)
	_test_btn.pressed.connect(func(): test_wanted.emit(_car))
	_back_btn = _button("FERTIG", BauhausPalette.TEAL)
	_back_btn.pressed.connect(close)
	for b: Button in [_buy_btn, _stock_btn, _test_btn, _back_btn]:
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
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		b.add_theme_stylebox_override(st[0], sb)

## --- Opening, cars, tabs ---

func open(save: SaveGame, car_idx: int) -> void:
	_save = save
	_changed = false
	_start_car = car_idx
	_car = car_idx
	visible = true
	_fill_row()
	_load_car()
	show_tab(0)
	_view = _goal_view + Vector3(-50, 6, 2.0) # fly in
	_at = _goal_at
	_plate.call_deferred("grab_focus")

func close() -> void:
	if not visible:
		return
	leave()
	var chosen: int = _car if _is_open() else _start_car # a locked one was only looked at
	closed.emit(chosen, _changed or chosen != _start_car)

## Hides the page without choosing a car.
func leave() -> void:
	visible = false
	_arm_t = -1.0
	for ch: Node in _holder.get_children():
		ch.queue_free()

func _is_open() -> bool:
	return Career.is_open("car_" + car_id(), _save)

func _can_rebuild() -> bool:
	return _is_open() and CarParts.can_rebuild(car_id())

func step_car(dir: int) -> void:
	var cars := CarCatalog.listed()
	choose(cars[posmod(cars.find(_car) + dir, cars.size())])

func _choose_class(cls: String) -> void:
	if cls == CarCatalog.class_of(_car):
		return
	var fav: int = Career.favourite(cls, _save)
	choose(fav if fav >= 0 else CarCatalog.in_class(cls)[0])

func choose(idx: int) -> void:
	event.emit("click")
	_car = idx
	_load_car()
	show_tab(_tab if _can_rebuild() else 0)

## Left and right on the name plate change the car instead of moving on to another button.
func takes_side(focused: Control, dir: int) -> bool:
	if focused != _plate:
		return false
	step_car(dir)
	return true

func _load_car() -> void:
	_spec = CarCatalog.get_car(_car)
	_plate.text = "<   %s   >" % str(_spec["name"]).to_upper()
	for cls: String in _class_btns:
		(_class_btns[cls] as Button).visible = CarCatalog.desert_open if cls == CarCatalog.DESERT else not CarCatalog.in_class(cls).is_empty()
		_paint(_class_btns[cls], BauhausPalette.RED if cls == CarCatalog.class_of(_car) else IDLE_COL, false)
	_arm_t = 0.35 if not _is_open() and Career.can_buy("car_" + car_id(), _save) else -1.0
	_place_cards(0.28)

## --- Showroom: small pictures of all cars ---

func _card() -> Dictionary:
	for c: Dictionary in _cards:
		if c["car"] == _car:
			return c
	return _cards[0]

func _fill_row() -> void:
	var cars := CarCatalog.listed()
	if _cards.map(func(c: Dictionary) -> int: return c["car"]) == cars:
		return
	_shooting = -1
	_cards.clear()
	for box: Node in [_arc, _studio]:
		for ch: Node in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	for i: int in cars:
		var b := Control.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE # the big picture in front takes all clicks, see _on_arc_input()
		_arc.add_child(b)
		var vp: SubViewport = _make_stage.call(_studio)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.size = Vector2i(256, 128)
		var cam: Camera3D = vp.get_node("Cam")
		cam.position = Vector3(3.75, 2.15, -5.35) # the whole turntable is in the picture
		cam.look_at(Vector3(0, 0.50, 0), Vector3.UP)
		var holder := Node3D.new()
		vp.add_child(holder)
		var pic := TextureRect.new()
		pic.texture = vp.get_texture()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.modulate.a = 0.0
		b.add_child(pic)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var lbl: Label = _make_label.call("", 12, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(lbl)
		lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE) # above the car: the big one covers the ground beside it
		lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
		lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_cards.append({ "car": i, "box": b, "vp": vp, "holder": holder, "pic": pic, "name": lbl, "shot": "" })

func _paint_cards() -> void:
	for c: Dictionary in _cards:
		var spec := CarCatalog.get_car(c["car"])
		var item := "car_" + str(spec["id"])
		var open_car := Career.is_open(item, _save)
		(c["name"] as Label).text = str(spec["name"]) if open_car else "%s\n%d P" % [spec["name"], Career.price(item)]
		(c["name"] as Label).add_theme_color_override("font_color", BauhausPalette.CREAM if open_car else BauhausPalette.YELLOW)
		(c["pic"] as TextureRect).self_modulate = Color.WHITE if open_car else Color(0.62, 0.65, 0.72)

## Places beside the big car: share of the width from the middle, share of the height, size. Further out they get smaller.
const PLACES: Array = [[0.0, 0.66, 0.5], [0.302, 0.62, 0.80], [0.437, 0.54, 0.50], [0.47, 0.50, 0.30]]
## Upright phone: the big car above, the others in one row below it.
const PLACES_TALL: Array = [[0.0, 0.45, 0.5], [0.125, 0.82, 1.12], [0.375, 0.82, 1.12], [0.55, 0.82, 0.8]]

## A flat U with the chosen car at its bottom: the next ones to the right of the chosen one, the ones before to its left,
## the outer ones a little higher and smaller.
func _place_cards(time: float) -> void:
	if _arc.size.x <= 0.0 or _cards.is_empty():
		return
	if _slide != null:
		_slide.kill()
	_slide = create_tween().set_parallel()
	_slide.tween_interval(0.01)
	_paint_cards() # the places of the names depend on their length
	for i in range(_cards.size()):
		var box: Control = _cards[i]["box"]
		var k := _places_from(i)
		var wide: float = _card_width() * float(_places()[mini(absi(k), 3)][2])
		var at: Vector2 = _place(k)
		var shown: float = 1.0 if absi(k) in [1, 2] else 0.0 # the chosen one stands in front, more than two wait behind
		var rect := Rect2(at - Vector2(wide * 0.5, wide * 0.36), Vector2(wide, wide * 0.5))
		var lbl: Label = _cards[i]["name"] # stays on the screen although the car stands at its edge
		_fs(lbl, 15, 10)
		var half: float = lbl.get_theme_font("font").get_multiline_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")).x * 0.5 + _px(8, 6)
		var out: float = minf(at.x, _arc.size.x - at.x) # from the nearer edge, and not over the big turntable either
		var shift: float = (maxf(minf(out, _arc.size.x * (0.5 if _tall() else 0.5 - _disc() * 0.5) - half), half) - out) * (1.0 if at.x < _arc.size.x * 0.5 else -1.0)
		var below: bool = absi(k) == 1 or _tall() # else it would cover the car further out
		lbl.anchor_top = 1.0 if below else 0.0
		lbl.anchor_bottom = lbl.anchor_top
		lbl.grow_vertical = Control.GROW_DIRECTION_END if below else Control.GROW_DIRECTION_BEGIN
		lbl.offset_top = 0.0
		lbl.offset_bottom = 0.0
		lbl.offset_left = shift
		lbl.offset_right = shift
		if time <= 0.0 or not visible:
			box.position = rect.position
			box.size = rect.size
			box.modulate.a = shown
		else:
			_slide.tween_property(box, "position", rect.position, time).set_trans(Tween.TRANS_SINE)
			_slide.tween_property(box, "size", rect.size, time).set_trans(Tween.TRANS_SINE)
			_slide.tween_property(box, "modulate:a", shown, time)
	_arc.queue_redraw()

## Cars between this one and the chosen one, negative = to the left. The last car is followed by the first.
func _places_from(i: int) -> int:
	var n: int = _cards.size()
	var k: int = posmod(i - _cards.find(_card()), n)
	return k - n if k > n / 2 else k

func _card_width() -> float:
	return clampf(_arc.size.x * 0.30, _px(0, 90), _px(330, 190))

func _tall() -> bool:
	return bool(_size["port"])

func _places() -> Array:
	return PLACES_TALL if _tall() else PLACES

## Share of the width for the turntable of the big car.
func _disc() -> float:
	return 0.74 if _tall() else 0.47

func _place(k: int) -> Vector2:
	var p: Array = _places()[mini(absi(k), 3)]
	var y: float = maxf(_arc.size.y * float(p[1]), _px(124, 80) + _card_width() * float(p[2]) * 0.36) # below the class buttons
	return Vector2(_arc.size.x * (0.5 + signf(k) * float(p[0])), y)

func _draw_floor() -> void:
	if _glow == null: # soft light of the stage behind the big car
		var g := Gradient.new()
		g.set_color(0, Color(0.42, 0.52, 0.66, 0.42))
		g.set_color(1, Color(0.42, 0.52, 0.66, 0.0))
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 128
		_glow.height = 128
	_arc.draw_texture_rect(_glow, Rect2(_arc.size * Vector2(0.06, 0.16), _arc.size * Vector2(0.88, 0.88)), false)
	if _tall():
		return
	var line: PackedVector2Array = []
	var end := _place(2)
	for i in range(49):
		var u: float = float(i) / 24.0 - 1.0
		line.append(Vector2(lerpf(_arc.size.x * 0.5, end.x, u), lerpf(_arc.size.y * 0.67, end.y, u * u)))
	_arc.draw_polyline(line, Color(BauhausPalette.CREAM, 0.16), _px(3, 1.5), true)

## Chooses the small car under the finger.
func _tap(at: Vector2) -> void:
	var best := -1
	var best_d: float = _card_width() * 0.5
	for i in range(_cards.size()):
		var d: float = (_cards[i]["box"] as Control).get_rect().get_center().distance_to(at)
		if (_cards[i]["box"] as Control).modulate.a > 0.5 and _cards[i]["car"] != _car and d < best_d:
			best_d = d
			best = i
	if best >= 0:
		choose(_cards[best]["car"])

## Small cars, and everywhere around the big one: a swipe changes the car, a longer one goes past several.
func _on_arc_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_drag_from = mb.global_position.x
			_swiped = false
		elif mb.button_index == MOUSE_BUTTON_LEFT and not _swiped:
			_tap(mb.position)
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step_car(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var way: float = (ev as InputEventMouseMotion).global_position.x - _drag_from
		if absf(way) > _px(80, 46):
			_drag_from = (ev as InputEventMouseMotion).global_position.x
			_swiped = true
			step_car(-1 if way > 0.0 else 1)

## One picture after the other, the closest to the chosen car first; each car only stays for the moment of its picture.
func _take_pictures() -> void:
	if _shooting >= 0:
		_shoot_wait -= 1
		if _shoot_wait > 0:
			return
		for ch: Node in (_cards[_shooting]["holder"] as Node3D).get_children():
			ch.queue_free()
		_cards[_shooting]["pic"].modulate.a = 1.0
		_shooting = -1
		return
	var best := -1
	for i in range(_cards.size()):
		if _cards[i]["shot"] != _look_of(i) and absi(_places_from(i)) <= 3 and (best < 0 or absi(_places_from(i)) < absi(_places_from(best))):
			best = i
	if best < 0:
		return
	var spec := CarCatalog.get_car(_cards[best]["car"])
	var build := _save.build(str(spec["id"]))
	if not CarModel.prepare(spec, build, BUILD_MS):
		return
	_cards[best]["shot"] = _look_of(best)
	var car := _make_car(spec, build)
	if car == null:
		return
	_cards[best]["holder"].add_child(car)
	_cards[best]["vp"].render_target_update_mode = SubViewport.UPDATE_ONCE
	_shooting = best
	_shoot_wait = 3

func _look_of(i: int) -> String:
	var id := CarCatalog.get_car_resource(_cards[i]["car"]).id
	return "%s %s" % [id, _save.build(id)]

static func _make_car(spec: Dictionary, build: Dictionary) -> Node3D:
	var car := CarModel.create_car(spec, build)
	if car != null:
		car.scale = Vector3.ONE * CarModel.show_scale(spec)
	return car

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
	_stats = GridContainer.new()
	_stats.columns = 2
	_body.add_child(_stats)
	_stat_views = CarPage.add_stats(_stats, _make_label)
	CarPage.fill_stats(_stat_views, _spec)
	var l := Label.new()
	var build := _save.build(car_id())
	var lines: PackedStringArray = []
	for slot: String in CarParts.SLOTS:
		if str(build.get(slot, "")) != "":
			lines.append("%s: %s" % [CarParts.SLOT_TITLES[slot].capitalize(), CarParts.title(car_id(), slot, build[slot]).capitalize()])
	l.text = "Alles im Serienzustand." if lines.is_empty() else ("  ·  " if _size["mob"] and not _size["port"] else "\n").join(lines)
	l.text += "\nWähle oben einen Bereich. Anprobieren kostet nichts."
	if not _is_open():
		l.text = "Noch gesperrt. Auf der Teststrecke kannst du es trotzdem schon fahren."
	elif not CarParts.can_rebuild(car_id()):
		l.text = "Hier gibt es nichts umzubauen."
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
	if not _is_open():
		_changed = true
		unlock_wanted.emit("car_" + car_id())
		_load_car()
		show_tab(0)
		_plate.call_deferred("grab_focus")
		return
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
	_tabs.visible = _can_rebuild()
	_arc.visible = _tab == 0
	if not _is_open():
		var miss: int = Career.price("car_" + car_id()) - _save.points
		_buy_btn.visible = true
		_buy_btn.text = "KAUFEN · %d P" % Career.price("car_" + car_id()) if miss <= 0 else "ES FEHLEN %d P" % miss
		_buy_btn.disabled = miss > 0
		_buy_btn.modulate.a = 0.5 if _buy_btn.disabled else 1.0
	_paint_cards()

func _rebuild_car() -> void:
	for ch: Node in _holder.get_children():
		_holder.remove_child(ch)
		ch.queue_free()
	var car := _make_car(_spec, shown_build())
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

## On the big car: turn it. Beside it, while the others are shown: change the car.
func _on_drag(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var off: Vector2 = (ev as InputEventMouseButton).position - _svc.size * Vector2(0.5, 0.45 if _tall() else 0.62)
		_turning = _tab != 0 or (absf(off.x) < _svc.size.x * 0.27 and absf(off.y) < _svc.size.y * 0.27)
	if not _turning:
		_on_arc_input(ev)
		return
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var d: Vector2 = (ev as InputEventMouseMotion).relative / maxf(_svc.size.y, 1.0)
		_spin = false
		_hand_t = 2.5 if _tab == 0 else 0.0
		_goal_view.x -= d.x * 260.0
		_goal_view.y = clampf(_goal_view.y + d.y * 120.0, 3.0, 70.0)

func _process(delta: float) -> void:
	if not visible:
		return
	_take_pictures()
	if _arm_t > 0.0:
		_arm_t -= delta
		if _arm_t <= 0.0:
			armed.emit("car_" + car_id())
	if _hand_t > 0.0:
		_hand_t -= delta
		if _hand_t <= 0.0 and _tab == 0:
			_spin = true
	if _spin:
		_goal_view.x += delta * 14.0
	var k := 1.0 - exp(-delta / FLY_TIME)
	_view = _view.lerp(_goal_view, k)
	_at = _at.lerp(_goal_at, k)
	var yaw := deg_to_rad(_view.x)
	var pitch := deg_to_rad(_view.y)
	var aspect: float = _svc.size.x / maxf(_svc.size.y, 1.0)
	var far: float = _view.z * clampf(1.45 / aspect, 0.92, 2.0) # narrow pictures need more distance
	if _tab == 0: # the whole turntable and the cars beside it have to fit
		var fit: float = maxf(7.4, 2.6 / (tan(deg_to_rad(_cam.fov * 0.5)) * aspect * _disc()))
		far = lerpf(_far, fit, k) if _far > 0.0 else fit
	_far = far
	_cam.v_offset = lerpf(_cam.v_offset, (-0.22 if _tall() else 0.17) * far * tan(deg_to_rad(_cam.fov * 0.5)) if _tab == 0 else 0.0, k) # the big car stands low, upright above the others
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
		var ph: float = maxf(_px(0, 268), (b - t) * 0.45)
		_svc.position = Vector2(0, t + head)
		_svc.size = Vector2(vp.x, b - ph - row - _px(12, 8) - _svc.position.y)
		_panel.position = Vector2(l, b - ph)
		_panel.size = Vector2(r - l, ph)
		_plate.position = Vector2(l, b - ph - row - _px(10, 8))
		_plate.size = Vector2(r - l, row)
	else:
		var pw: float = clampf(vp.x * (0.48 if is_mob else 0.40), 0.0, _px(600, 440))
		_svc.position = Vector2(0, t + head * 0.5)
		_svc.size = Vector2(r - pw - _px(12, 8), b - row - _svc.position.y)
		_panel.position = Vector2(r - pw, t)
		_panel.size = Vector2(pw, b - t)
		_plate.position = Vector2(l, b - row)
		_plate.size = Vector2(_svc.size.x - l, row)
	_title.position = Vector2(l, t)
	_classes.position = Vector2(l, t + _px(48, 28))
	_classes.size = Vector2(minf((r if is_port else _svc.size.x) - l, _px(460, 400)), _px(42, 36))
	_arc.position = _svc.position
	_arc.size = _svc.size
	_apply_sizes()
	_place_cards(0.0)

func _px(desktop: float, phone_css: float) -> float:
	return phone_css * float(_size["unit"]) if int(_size["min"]) > 0 else desktop

func _fs(c: Control, desktop: float, phone_css: float) -> void:
	c.add_theme_font_size_override("font_size", maxi(int(_px(desktop, phone_css)), int(_size["min"])))

func _apply_sizes() -> void:
	var port: bool = _size["port"]
	var tap: float = _px(44, 44)
	_fs(_title, 28, 17)
	_classes.add_theme_constant_override("separation", int(_px(8, 5)))
	for cls: String in _class_btns:
		_fs(_class_btns[cls], 17, 13)
	_fs(_plate, 20, 13)
	if _tab == 0 and is_instance_valid(_stats):
		_stats.add_theme_constant_override("h_separation", int(_px(18, 12)))
		_stats.add_theme_constant_override("v_separation", int(_px(14, 3)))
		for v: Dictionary in _stat_views:
			_fs(v["label"], 17, 10)
			_fs(v["value"], 17, 10)
			(v["groove"] as ColorRect).custom_minimum_size.y = _px(7, 4)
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
		_fs(h, 18 if _opts.is_empty() else 13, 13 if _opts.is_empty() else 11)
	for g: GridContainer in _grids:
		g.columns = 4 if g.get_child_count() == 4 and not port else 3
	for o: Dictionary in _opts:
		_fs(o["btn"], 14, 11.5)
		(o["btn"] as Button).add_theme_constant_override("line_spacing", 0)
		(o["btn"] as Button).custom_minimum_size = Vector2(0, _px(62, 48 if port else 44))
		(o["btn"] as Button).clip_text = true
	_fs(_info, 15, 12)
	for b: Button in [_buy_btn, _stock_btn, _test_btn, _back_btn]:
		_fs(b, 16, 12)
		b.custom_minimum_size = Vector2(0, _px(52, 46 if port else 44))

func nav_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for b: Button in _class_btns.values() + [_plate] + _tab_btns:
		out.append(b)
	for o: Dictionary in _opts:
		out.append(o["btn"])
	for b: Button in [_buy_btn, _stock_btn, _test_btn, _back_btn]:
		out.append(b)
	return out.filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled)
