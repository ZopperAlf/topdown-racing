class_name TrackTile
extends Button

## One track to choose in the menu: number in a disc that shows the best medal, name and difficulty.

var _disc := MedalStrip.new()
var _box := BoxContainer.new()
var _text := VBoxContainer.new()
var _name := Label.new()
var _sub := Label.new()

func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_box)
	_box.add_child(_disc)
	_text.alignment = BoxContainer.ALIGNMENT_CENTER
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.add_theme_constant_override("separation", 0)
	_box.add_child(_text)
	for l: Label in [_name, _sub]:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_text.add_child(l)
	for c: Control in [_box, _disc, _text, _name, _sub]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE

## item: text (in the disc), medal, dim, name, badge, col
func show_item(item: Dictionary, chosen: bool) -> void:
	_disc.setup([item] as Array[Dictionary], -1)
	_disc.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_name.text = item["name"]
	_sub.text = item["badge"]
	accessibility_name = "%s, %s" % [item["name"], item["badge"]]
	var col: Color = item["col"]
	_name.add_theme_color_override("font_color", BauhausPalette.CREAM if chosen else Color(0.86, 0.84, 0.78, 0.86))
	_sub.add_theme_color_override("font_color", BauhausPalette.CREAM if chosen else col.lightened(0.25))
	var bg: Color = col.darkened(0.30) if chosen else Color(0.14, 0.17, 0.21, 0.90)
	add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(bg, BauhausPalette.CREAM if chosen else Color(1, 1, 1, 0.14), 2 if chosen else 1, Vector2(0, 3), 6))
	add_theme_stylebox_override("hover", BauhausPalette.make_stylebox(bg.lightened(0.10), BauhausPalette.CREAM, 2, Vector2(0, 3), 6))
	add_theme_stylebox_override("pressed", BauhausPalette.make_stylebox(bg.darkened(0.10), BauhausPalette.CREAM, 2, Vector2(0, 2), 6))
	add_theme_stylebox_override("focus", BauhausPalette.make_stylebox(bg.lightened(0.10), BauhausPalette.YELLOW, 3, Vector2(0, 3), 6))

## stacked: disc above the name, for narrow tiles
func layout(height: float, name_px: int, sub_px: int, disc_px: float, stacked: bool) -> void:
	custom_minimum_size = Vector2(0.0, height)
	_box.vertical = stacked
	_box.offset_left = disc_px * 0.30
	_box.offset_right = -disc_px * 0.25
	_box.add_theme_constant_override("separation", 1 if stacked else int(disc_px * 0.3))
	_disc.set_disc_size(disc_px)
	_disc.custom_minimum_size = Vector2(disc_px * 1.1, disc_px * (1.0 if stacked else 1.28))
	_disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_text.size_flags_horizontal = Control.SIZE_FILL if stacked else Control.SIZE_EXPAND_FILL
	_name.add_theme_font_size_override("font_size", name_px)
	_sub.add_theme_font_size_override("font_size", sub_px)
	_sub.visible = not stacked
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if stacked else HORIZONTAL_ALIGNMENT_LEFT
