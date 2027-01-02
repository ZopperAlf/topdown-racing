class_name GateGuide
extends Control

## Wüstentour: an arrow to the next gate with its distance, and a map of the dunes. Which way to take is up to the player.

var unit: float = 1.0
var map_at := Vector2.ZERO # upper left corner of the map, below the checkpoint counter
var _dunes: DuneTrack
var _map: ImageTexture
var _next: int = 0
var _turn: float = 0.0 # direction of the gate on the screen, 0 = straight up
var _metres: int = 0
var _spot := Vector3.ZERO
var _heading: float = 0.0

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func set_track(track: TrackBuilder) -> void:
	_dunes = track as DuneTrack
	visible = _dunes != null
	_map = _dunes.make_map() if visible else null

func map_size() -> Vector2:
	if _map == null:
		return Vector2.ZERO
	return _map.get_size() * (250.0 * unit / _map.get_height())

func update(car: CarController, cam_yaw: float) -> void:
	_next = mini(car.next_checkpoint, _dunes.gates.size() - 1)
	var to: Vector3 = (_dunes.gates[_next] - car.global_position).rotated(Vector3.UP, -cam_yaw)
	_turn = atan2(to.x, -to.z)
	_metres = int(_dunes.gate_gap(car.global_position, _next))
	_spot = car.global_position
	_heading = car.heading
	queue_redraw()

func _on_map(p: Vector3) -> Vector2:
	var f: Rect2 = _dunes.field
	return map_at + (Vector2(p.x, p.z) - f.position) / f.size * map_size()

func _draw() -> void:
	if _dunes == null:
		return
	_draw_arrow()
	_draw_map()

func _draw_arrow() -> void:
	var font := get_theme_default_font()
	var wide: float = 196.0 * unit
	var box := Rect2((size.x - wide) * 0.5, 22.0 if size.x > size.y else map_at.y + 52.0 * unit, wide, 74.0 * unit)
	draw_style_box(BauhausPalette.make_stylebox(Color(0.07, 0.085, 0.11, 0.78), Color(1, 1, 1, 0.14), 1, Vector2.ZERO, 10), box)
	draw_set_transform(box.position + Vector2(40.0, 37.0) * unit, _turn, Vector2.ONE * unit)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -27), Vector2(20, 19), Vector2(0, 9), Vector2(-20, 19)]), BauhausPalette.YELLOW)
	draw_set_transform(Vector2.ZERO)
	var last: bool = _next == _dunes.gates.size() - 1
	draw_string(font, box.position + Vector2(78.0, 30.0) * unit, "ZIEL" if last else "TOR %d" % (_next + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(19.0 * unit), BauhausPalette.YELLOW)
	draw_string(font, box.position + Vector2(78.0, 59.0) * unit, "%d m" % _metres, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26.0 * unit), BauhausPalette.CREAM)

func _draw_map() -> void:
	var area := Rect2(map_at, map_size())
	draw_rect(area.grow(3.0 * unit), Color(0.07, 0.085, 0.11, 0.85))
	draw_texture_rect(_map, area, false, Color(1, 1, 1, 0.92))
	var last: int = _dunes.gates.size() - 1
	for i in range(last + 1):
		var p := _on_map(_dunes.gates[i])
		var col: Color = BauhausPalette.TEAL if i < _next else (BauhausPalette.YELLOW if i == _next else BauhausPalette.CREAM)
		if i == _next:
			draw_line(_on_map(_spot), p, Color(BauhausPalette.INK, 0.55), 1.5 * unit, true)
		draw_circle(p, (6.0 if i == _next else 4.0) * unit, BauhausPalette.INK)
		draw_circle(p, (4.5 if i == _next else 2.7) * unit, BauhausPalette.RED if i == last and i != _next else col)
	draw_set_transform(_on_map(_spot), -_heading, Vector2.ONE * unit)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7.5, 8), Vector2(0, 4), Vector2(-7.5, 8)]), BauhausPalette.INK)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -7), Vector2(5, 5.5), Vector2(0, 2.5), Vector2(-5, 5.5)]), BauhausPalette.RED)
	draw_set_transform(Vector2.ZERO)
