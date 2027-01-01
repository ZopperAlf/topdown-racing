class_name MedalStrip
extends Control

## Row of medal discs with a short text in each: one per stage or per car. Reached medals are filled,
## missing ones are empty rings, the chosen one has a white frame. A tap on a disc picks it.

signal picked(index: int)

const INK := Color(0.10, 0.11, 0.14)

var _items: Array[Dictionary] = [] # { text, medal, dim }
var _selected: int = -1
var _px: float = 24.0

func setup(items: Array[Dictionary], selected: int) -> void:
	_items = items
	_selected = selected
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	queue_redraw()

func set_disc_size(px: float) -> void:
	_px = px
	custom_minimum_size = Vector2(0.0, px * 1.28)
	queue_redraw()

func _step() -> float:
	return minf(size.x / maxf(_items.size(), 1.0), _px * 2.1)

func _draw() -> void:
	var font := get_theme_default_font()
	var fs: int = int(_px * 0.56)
	for i in range(_items.size()):
		var it: Dictionary = _items[i]
		var medal: int = it["medal"]
		var a: float = 0.45 if it["dim"] else 1.0
		var c := Vector2((i + 0.5) * _step(), size.y * 0.5)
		var r: float = _px * 0.5
		if i == _selected:
			draw_circle(c, r * 1.26, BauhausPalette.CREAM, true, -1.0, true)
			draw_circle(c, r * 1.12, INK, true, -1.0, true)
		if medal > RallyProgress.NONE:
			var col: Color = RallyProgress.MEDAL_COLORS[medal]
			draw_circle(c, r, Color(col.lightened(0.45), a), true, -1.0, true)
			draw_circle(c, r * 0.84, Color(col, a), true, -1.0, true)
		else:
			draw_circle(c, r, Color(INK, 0.9 * a), true, -1.0, true)
			draw_circle(c, r * 0.92, Color(1, 1, 1, 0.34 * a), false, maxf(_px * 0.06, 1.0), true)
		var txt: String = it["text"]
		var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base: float = c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		draw_string(font, Vector2(c.x - w * 0.5, base), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if medal > RallyProgress.NONE else Color(1, 1, 1, 0.72 * a))

func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var i: int = int(mb.position.x / maxf(_step(), 1.0))
	if i >= 0 and i < _items.size():
		accept_event()
		picked.emit(i)
