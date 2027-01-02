class_name DamageView
extends Control

## Small bars above the speed: what is left of engine, steering, chassis and tyres. Only while something is damaged.

var _parts: Array[float] = []
var _u: float = 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func set_unit(u: float) -> void:
	_u = u
	custom_minimum_size = Vector2(0.0, 34.0 * u)
	queue_redraw()

func show_damage(damage: CarDamage) -> void:
	visible = damage != null and damage.needs_service()
	if visible and _parts != damage.parts:
		_parts = damage.parts.duplicate()
		queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var fs: int = int(12.0 * _u)
	var cell: float = 30.0 * _u
	var area := Rect2(size.x - cell * 4.0 - 8.0 * _u, 0.0, cell * 4.0 + 8.0 * _u, 34.0 * _u)
	draw_style_box(BauhausPalette.make_stylebox(Color(0.07, 0.085, 0.11, 0.78), Color(1, 1, 1, 0.14), 1, Vector2.ZERO, 6), area)
	for i in range(_parts.size()):
		var x: float = area.position.x + 4.0 * _u + cell * float(i)
		var col := CarDamage.color_of(_parts[i])
		var w: float = font.get_string_size(CarDamage.LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(x + (cell - w) * 0.5, 15.0 * _u), CarDamage.LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, BauhausPalette.CREAM)
		var bar := Rect2(x + 4.0 * _u, 20.0 * _u, cell - 8.0 * _u, 7.0 * _u)
		draw_rect(bar, Color(0, 0, 0, 0.5))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * (1.0 - _parts[i]), bar.size.y)), col)
