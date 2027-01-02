class_name CarReveal
extends ColorRect

## Title card for a new car: it stands in the dark, then the lights go on, the name drops in and the engine revs once.
## Any key or tap ends it. Several cars at once (secret codes) come one after the other, the fleet of a mode together.

signal lit(car_id: String) # the lights go on
signal began
signal closed

const TIME := 5.2
const LIGHT_AT := 0.95
const LEAVE := 0.45
const FLEET := -2 # shown instead of a car index
## Places of the fleet on the disc: across, towards the camera. The biggest stand behind.
const FLEET_SPOTS: Array[Vector2] = [Vector2(1.55, 0.55), Vector2(0.05, 1.6), Vector2(-1.65, -0.75), Vector2(0.2, -1.6), Vector2(-1.5, 0.95)]
const FLEET_SIZE := 0.5

var _svc: SubViewportContainer
var _cam: Camera3D
var _env: Environment
var _lights: Array[Dictionary] = [] # node, energy
var _holder: Node3D
var _face: Control
var _spec: Dictionary = {}
var _queue: Array[int] = []
var _shown: int = -1
var _fleet: Array[int] = []
var _fleet_card: Dictionary = {}
var _t: float = -1.0
var _warm: int = 0 # frames left of drawing everything almost invisibly, so that the browser does not stall later
var _top: float = 0.0
var _bottom: float = 0.0

func setup(stage: Callable) -> void:
	color = Color(0.03, 0.035, 0.05)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_svc = SubViewportContainer.new()
	_svc.stretch = true
	_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_svc.show_behind_parent = false
	add_child(_svc)
	var vp: SubViewport = stage.call(_svc)
	_cam = vp.get_node("Cam")
	for n: Node in vp.get_children():
		if n is DirectionalLight3D:
			_lights.append({ "node": n, "energy": (n as DirectionalLight3D).light_energy })
		elif n is WorldEnvironment:
			_env = (n as WorldEnvironment).environment
	_holder = Node3D.new()
	vp.add_child(_holder)
	_face = Control.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)
	set_process(false)

func layout(sa: Dictionary) -> void:
	_top = float(sa["top"])
	_bottom = float(sa["bottom"])

func is_on() -> bool:
	return _t >= 0.0

## The price was tapped once: get the car and the big letters ready for the second tap.
func prepare(idx: int) -> void:
	if is_on():
		return
	_put(idx)
	_t = -1.0
	_warm = 3
	modulate.a = 0.006
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true
	_pose(LIGHT_AT + 1.5)
	set_process(true)

## All of them on one disc under one title: { "head", "name", "say", "lit" = whose engine is heard }
func prepare_fleet(cars: Array[int], card: Dictionary) -> void:
	if is_on():
		return
	_fleet = cars
	_fleet_card = card
	prepare(FLEET)

func play_fleet(cars: Array[int], card: Dictionary) -> void:
	_fleet = cars
	_fleet_card = card
	play([FLEET] as Array[int])

func play(cars: Array[int]) -> void:
	_queue = cars.duplicate()
	_warm = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	set_process(true)
	_next()

func skip() -> void:
	if _t > 0.35: # not with the tap that bought it
		_t = maxf(_t, TIME - LEAVE)

func _next() -> void:
	_put(_queue.pop_front())
	_t = 0.0
	modulate.a = 1.0
	_pose(0.0)
	began.emit()

func _put(idx: int) -> void:
	if idx == _shown:
		return
	_clear()
	_shown = idx
	if idx == FLEET:
		_spec = CarCatalog.get_car(_fleet[0])
		for i in range(_fleet.size()):
			var one: Dictionary = CarCatalog.get_car(_fleet[i])
			var node := CarModel.create_car(one, {})
			if node != null:
				node.scale = Vector3.ONE * CarModel.show_scale(one) * FLEET_SIZE
				node.position = Vector3(FLEET_SPOTS[i].x, 0.0, -FLEET_SPOTS[i].y)
				node.rotation.y = 0.16 * FLEET_SPOTS[i].x
				_holder.add_child(node)
		return
	_spec = CarCatalog.get_car(idx)
	var car := CarModel.create_car(_spec, {})
	if car != null:
		car.scale = Vector3.ONE * CarModel.show_scale(_spec)
		_holder.add_child(car)

func _clear() -> void:
	_shown = -1
	for ch: Node in _holder.get_children():
		_holder.remove_child(ch)
		ch.queue_free()

func _process(delta: float) -> void:
	if _t < 0.0:
		_warm -= 1
		if _warm <= 0:
			visible = false
			set_process(false)
		return
	var before := _t
	_t += minf(delta, 0.05)
	if before < LIGHT_AT and _t >= LIGHT_AT:
		lit.emit(str(_fleet_card["lit"]) if _shown == FLEET else str(_spec["id"]))
	if _t >= TIME:
		if not _queue.is_empty():
			_next()
			return
		_t = -1.0
		visible = false
		set_process(false)
		_clear()
		closed.emit()
		return
	_pose(_t)
	if _queue.is_empty(): # the page below comes back softly
		modulate.a = clampf((TIME - _t) / LEAVE, 0.0, 1.0)

func _is_port() -> bool:
	return size.y > size.x

## Light and camera at this moment.
func _pose(t: float) -> void:
	var on: float = clampf((t - LIGHT_AT) / 0.10, 0.0, 1.0)
	var flash: float = 1.0 + 1.6 * exp(-maxf(t - LIGHT_AT, 0.0) * 7.0) * on
	for l: Dictionary in _lights:
		(l["node"] as DirectionalLight3D).light_energy = float(l["energy"]) * on * flash
	_env.ambient_light_energy = lerpf(0.07, 0.68, on)
	var u: float = 1.0 - pow(1.0 - clampf(t / TIME, 0.0, 1.0), 2.5)
	var yaw := deg_to_rad(lerpf(236.0, 142.0, u))
	# Width of the picture decides how close the camera gets; the car stands above the middle, the name below
	var far: float = lerpf(8.6, 6.9, u) * clampf(1.5 * size.y / maxf(size.x, 1.0), 1.0, 2.6)
	_cam.position = Vector3(sin(yaw) * 0.97, 0.23, cos(yaw) * 0.97) * far
	_cam.look_at(Vector3.ZERO, Vector3.UP)
	_cam.v_offset = far * tan(deg_to_rad(_cam.fov * 0.5)) * -(0.30 if _is_port() else 0.32) + 0.55
	_face.queue_redraw()

func _draw_face() -> void:
	var font := get_theme_default_font()
	var t: float = _t if _t >= 0.0 else LIGHT_AT + 1.5
	var k: float = 2.0 if _is_port() else 1.0
	k = minf(k, size.y / 760.0)
	var bar: float = size.y * 0.07 * TitleCards.ease_out(t / 0.5)
	_face.draw_rect(Rect2(0, 0, size.x, bar + _top), Color.BLACK)
	_face.draw_rect(Rect2(0, size.y - bar - _bottom, size.x, bar + _bottom), Color.BLACK)
	if t < 0.3: # out of the dark
		_face.draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.035, 0.05, 1.0 - t / 0.3))
	var since: float = t - LIGHT_AT
	if since > 0.0 and since < 0.18:
		_face.draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.96, 0.86, 0.5 * (1.0 - since / 0.18)))
	var fun: bool = CarCatalog.HIDDEN.has(_shown)
	var head: String = ("NEUES PONY" if str(_spec.get("pony", "")) != "" else "NEUES GEFÄHRT") if fun else ("NEU IN DER WÜSTENTOUR" if _spec["tier"] == CarCatalog.DESERT else "NEUES AUTO  ·  KLASSE %s" % _spec["tier"])
	var mid: float = size.y * (0.72 if _is_port() else 0.80)
	var cols: Array[Color] = [_spec["body"], _spec["accent"], _spec["tier_col"]]
	var text := { "head": head, "name": str(_spec["name"]).to_upper(), "say": str(_spec["tag"]), "cols": cols }
	if _shown == FLEET:
		text.merge(_fleet_card, true)
	TitleCards.draw_title(_face, font, text, since, mid, 128.0 * k, k, 1.0)
