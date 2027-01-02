class_name TouchControls
extends CanvasLayer

## Responsive multi-touch controls overlay for Web (HTML5) & Android/iOS.
## - Crisp vector _draw() icons (never rely on Unicode font glyphs in Web builds!)
## - Auto-scales MUCH larger in Portrait mode vs. sleek ergonomic pads in Landscape.
## - Per-finger tracking + action ref-counting for flawless simultaneous Steer + Gas + Drift.
## - Optional Web Fullscreen + Landscape Orientation Lock button!

signal pause_pressed
signal reset_pressed

class PadIcon extends Control:
	var icon_kind: String = "" # left, right, reset, pause, fullscreen, horn
	var icon_col: Color = Color("#EFE6D4")

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.28
		match icon_kind:
			"left":
				var pts := PackedVector2Array([
					Vector2(c.x - r * 0.85, c.y),
					Vector2(c.x + r * 0.75, c.y - r * 0.95),
					Vector2(c.x + r * 0.75, c.y + r * 0.95),
				])
				draw_colored_polygon(pts, icon_col)
			"right":
				var pts := PackedVector2Array([
					Vector2(c.x + r * 0.85, c.y),
					Vector2(c.x - r * 0.75, c.y - r * 0.95),
					Vector2(c.x - r * 0.75, c.y + r * 0.95),
				])
				draw_colored_polygon(pts, icon_col)
			"pause":
				var bw: float = r * 0.42
				var bh: float = r * 1.45
				draw_rect(Rect2(c.x - bw * 1.55, c.y - bh * 0.5, bw, bh), icon_col, true)
				draw_rect(Rect2(c.x + bw * 0.55, c.y - bh * 0.5, bw, bh), icon_col, true)
			"reset":
				var arc_r: float = r * 0.90
				draw_arc(c, arc_r, deg_to_rad(-140.0), deg_to_rad(135.0), 22, icon_col, maxf(3.0, r * 0.22), true)
				var a: float = deg_to_rad(-140.0)
				var tip := c + Vector2(cos(a), sin(a)) * arc_r
				var dir := Vector2(sin(a), -cos(a)).normalized()
				var perp := Vector2(-dir.y, dir.x)
				var hl: float = r * 0.62
				var head := PackedVector2Array([
					tip + dir * (hl * 0.45),
					tip - dir * (hl * 0.55) + perp * (hl * 0.62),
					tip - dir * (hl * 0.55) - perp * (hl * 0.62),
				])
				draw_colored_polygon(head, icon_col)
			"horn": # bulb horn with sound waves
				draw_circle(c + Vector2(-r * 0.95, r * 0.10), r * 0.40, icon_col)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.72, -r * 0.08), c + Vector2(r * 0.30, -r * 0.62), c + Vector2(r * 0.30, r * 0.82), c + Vector2(-r * 0.72, r * 0.28),
				]), icon_col)
				for k: float in [0.55, 0.95]:
					draw_arc(c + Vector2(r * 0.30, r * 0.10), r * k, deg_to_rad(-42.0), deg_to_rad(42.0), 12, icon_col, maxf(2.5, r * 0.15), true)
			"fullscreen":
				var s: float = r * 0.92
				var l: float = s * 0.58
				var w: float = maxf(2.5, r * 0.18)
				# Four corner brackets
				draw_line(c + Vector2(-s, -s), c + Vector2(-s + l, -s), icon_col, w)
				draw_line(c + Vector2(-s, -s), c + Vector2(-s, -s + l), icon_col, w)
				draw_line(c + Vector2( s, -s), c + Vector2( s - l, -s), icon_col, w)
				draw_line(c + Vector2( s, -s), c + Vector2( s, -s + l), icon_col, w)
				draw_line(c + Vector2(-s,  s), c + Vector2(-s + l,  s), icon_col, w)
				draw_line(c + Vector2(-s,  s), c + Vector2(-s,  s - l), icon_col, w)
				draw_line(c + Vector2( s,  s), c + Vector2( s - l,  s), icon_col, w)
				draw_line(c + Vector2( s,  s), c + Vector2( s,  s - l), icon_col, w)

var _root: Control
var _pads: Array[Dictionary] = []
var _finger_map: Dictionary = {}
var _action_counts: Dictionary = {}
var _mouse_action: String = ""
var _is_portrait: bool = false

var _pad_left: Panel
var _pad_right: Panel
var _pad_gas: Panel
var _pad_brake: Panel
var _pad_reset: Panel
var _pad_pause: Panel
var _pad_fs: Panel
var _pad_horn: Panel

var active_allowed: bool = false
var force_enabled: bool = false

func _ready() -> void:
	layer = 14
	force_enabled = is_touch_device()
	_build_ui()
	get_viewport().size_changed.connect(_layout_pads)
	_layout_pads()
	_update_visibility()

static func is_touch_device() -> bool:
	return (
		DisplayServer.is_touchscreen_available()
		or OS.has_feature("android")
		or OS.has_feature("ios")
		or OS.has_feature("mobile")
	)

func set_active_allowed(allowed: bool) -> void:
	active_allowed = allowed
	if not allowed:
		release_all()
	_update_visibility()

## The ponies run by themselves
func set_without_gas(on: bool) -> void:
	_pad_gas.visible = not on

func set_force_enabled(enabled: bool) -> void:
	force_enabled = enabled
	if not enabled:
		release_all()
	_update_visibility()

func is_shown_now() -> bool:
	return _root != null and _root.visible

func is_portrait() -> bool:
	return _is_portrait

func _update_visibility() -> void:
	if _root:
		_root.visible = (active_allowed and force_enabled)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		release_all()

func _create_pad(action: String, bg: Color, text_lbl: String = "", icon_kind: String = "", font_sz: int = 24, is_signal: bool = false) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb_idle := StyleBoxFlat.new()
	sb_idle.bg_color = Color(bg.r, bg.g, bg.b, 0.52)
	sb_idle.border_color = Color(1.0, 1.0, 1.0, 0.38)
	sb_idle.set_border_width_all(2)
	sb_idle.set_corner_radius_all(20)

	var sb_pressed := StyleBoxFlat.new()
	sb_pressed.bg_color = Color(bg.lightened(0.22).r, bg.lightened(0.22).g, bg.lightened(0.22).b, 0.88)
	sb_pressed.border_color = BauhausPalette.CREAM
	sb_pressed.set_border_width_all(3)
	sb_pressed.set_corner_radius_all(20)

	panel.add_theme_stylebox_override("panel", sb_idle)

	var lbl: Label = null
	if text_lbl != "":
		lbl = Label.new()
		lbl.text = text_lbl
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", font_sz)
		lbl.add_theme_color_override("font_color", BauhausPalette.CREAM)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)

	if icon_kind != "":
		var icon := PadIcon.new()
		icon.icon_kind = icon_kind
		icon.icon_col = BauhausPalette.CREAM
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon)

	_root.add_child(panel)
	_pads.append({
		"control": panel,
		"label": lbl,
		"action": action,
		"sb_idle": sb_idle,
		"sb_pressed": sb_pressed,
		"is_signal": is_signal,
		"pressed": false,
	})
	return panel

func _set_pad_rect(panel: Panel, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	panel.set_anchors_preset(preset)
	panel.offset_left = l
	panel.offset_top = t
	panel.offset_right = r
	panel.offset_bottom = b

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_pad_left  = _create_pad("steer_left",  Color("#1D222B"), "",      "left")
	_pad_right = _create_pad("steer_right", Color("#1D222B"), "",      "right")
	_pad_gas   = _create_pad("accelerate",  Color("#2D6B59"), "GAS",   "",     28)
	_pad_brake = _create_pad("brake",       Color("#9E3022"), "BREMSE", "",   20)
	_pad_reset = _create_pad("_reset",      Color("#1D222B"), "",      "reset", 24, true)
	_pad_pause = _create_pad("_pause",      Color("#1D222B"), "",      "pause", 24, true)
	_pad_fs    = _create_pad("_fullscreen", Color("#2A5988"), "",      "fullscreen", 24, true)
	_pad_horn  = _create_pad("horn",        Color("#1D222B"), "",      "horn")
	_pad_fs.visible = OS.has_feature("web")

func _layout_pads() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_is_portrait = vp.y > vp.x * 1.02

	if _is_portrait:
		# Extra-large single-row Portrait thumb zones: [ ◀ ] [ ▶ ]   [ BREMSE ] [ GAS ] (no Drift button!)
		var w: float = vp.x
		var gap: float = 18.0
		var margin: float = 24.0
		var half_w: float = (w - margin * 2.0 - gap * 3.0) * 0.25
		var pad_h: float = clampf(vp.y * 0.12, 220.0, 420.0)
		var bot: float = -36.0
		var top: float = bot - pad_h

		# Single super clean row across full width (zero upper row blocking the road!)
		_set_pad_rect(_pad_left,  Control.PRESET_BOTTOM_LEFT,  margin,                        top, margin + half_w,                         bot)
		_set_pad_rect(_pad_right, Control.PRESET_BOTTOM_LEFT,  margin + half_w + gap,         top, margin + half_w * 2.0 + gap,             bot)
		_set_pad_rect(_pad_brake, Control.PRESET_BOTTOM_RIGHT, -(margin + half_w * 2.0 + gap), top, -(margin + half_w + gap),               bot)
		_set_pad_rect(_pad_gas,   Control.PRESET_BOTTOM_RIGHT, -(margin + half_w),            top, -margin,                                 bot)

		# Large top-right utility buttons in Portrait (incl. Fullscreen + Landscape Lock on Web!)
		var u_sz: float = clampf(44.0 * BauhausPalette.ui_unit(get_viewport()), 112.0, 190.0)
		var u_top: float = 224.0
		_set_pad_rect(_pad_pause, Control.PRESET_TOP_RIGHT, -(margin + u_sz), u_top, -margin, u_top + u_sz)
		_set_pad_rect(_pad_reset, Control.PRESET_TOP_RIGHT, -(margin + u_sz * 2.0 + gap), u_top, -(margin + u_sz + gap), u_top + u_sz)
		_set_pad_rect(_pad_fs,    Control.PRESET_TOP_RIGHT, -(margin + u_sz * 3.0 + gap * 2.0), u_top, -(margin + u_sz * 2.0 + gap * 2.0), u_top + u_sz)

		# Horn above the steering, out of the way of the thumb that holds the gas
		_set_pad_rect(_pad_horn,  Control.PRESET_BOTTOM_LEFT, margin, top - gap - u_sz, margin + u_sz, top - gap)

		_set_pad_font_size(_pad_gas, 56)
		_set_pad_font_size(_pad_brake, 34)
		_set_all_corner_radius(30)
	else:
		# Clean Landscape ergonomic layout: [ ◀ ] [ ▶ ] on left, [ BREMSE ] [ GAS ] on right
		_set_pad_rect(_pad_left,  Control.PRESET_BOTTOM_LEFT,   28.0, -178.0, 178.0, -28.0)
		_set_pad_rect(_pad_right, Control.PRESET_BOTTOM_LEFT,  196.0, -178.0, 346.0, -28.0)
		_set_pad_rect(_pad_gas,   Control.PRESET_BOTTOM_RIGHT, -180.0, -190.0,  -28.0, -28.0)
		_set_pad_rect(_pad_brake, Control.PRESET_BOTTOM_RIGHT, -338.0, -172.0, -198.0, -28.0)
		var l_sz: float = clampf(44.0 * BauhausPalette.ui_unit(get_viewport()), 70.0, 122.0)
		var l_top: float = 186.0
		for k in range(3):
			var l_right: float = -28.0 - float(k) * (l_sz + 12.0)
			_set_pad_rect([_pad_pause, _pad_reset, _pad_fs][k], Control.PRESET_TOP_RIGHT, l_right - l_sz, l_top, l_right, l_top + l_sz)

		_set_pad_rect(_pad_horn,  Control.PRESET_BOTTOM_LEFT, 28.0, -196.0 - l_sz, 28.0 + l_sz, -196.0)

		_set_pad_font_size(_pad_gas, 28)
		_set_pad_font_size(_pad_brake, 20)
		_set_all_corner_radius(20)

func _set_all_corner_radius(rad: int) -> void:
	for pd: Dictionary in _pads:
		(pd["sb_idle"] as StyleBoxFlat).set_corner_radius_all(rad)
		(pd["sb_pressed"] as StyleBoxFlat).set_corner_radius_all(rad)

func _set_pad_font_size(panel: Panel, sz: int) -> void:
	for pd: Dictionary in _pads:
		if pd["control"] == panel and pd["label"] != null:
			(pd["label"] as Label).add_theme_font_size_override("font_size", sz)
			return

func _hit_test(screen_pos: Vector2) -> Dictionary:
	var pad_margin := 16.0 if _is_portrait else 14.0
	for pd: Dictionary in _pads:
		var ctrl := pd["control"] as Control
		if not ctrl.visible:
			continue
		var r: Rect2 = ctrl.get_global_rect().grow(pad_margin)
		if r.has_point(screen_pos):
			return pd
	return {}

func _input(event: InputEvent) -> void:
	if not _root.visible:
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var hit := _hit_test(st.position)
			if not hit.is_empty():
				var act: String = str(hit["action"])
				if bool(hit["is_signal"]):
					_emit_pad_signal(act)
				else:
					_set_finger_action(st.index, act)
				get_viewport().set_input_as_handled()
		else:
			if _finger_map.has(st.index):
				_clear_finger(st.index)
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _finger_map.has(sd.index):
			var hit := _hit_test(sd.position)
			if hit.is_empty() or bool(hit["is_signal"]):
				_clear_finger(sd.index)
			else:
				var new_act: String = str(hit["action"])
				if new_act != str(_finger_map[sd.index]):
					_set_finger_action(sd.index, new_act)
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit := _hit_test(mb.position)
				if not hit.is_empty():
					var act: String = str(hit["action"])
					if bool(hit["is_signal"]):
						_emit_pad_signal(act)
					else:
						_mouse_action = act
						_inc_action(act)
					get_viewport().set_input_as_handled()
			elif _mouse_action != "":
				_dec_action(_mouse_action)
				_mouse_action = ""
				get_viewport().set_input_as_handled()

func _emit_pad_signal(act: String) -> void:
	if act == "_pause":
		pause_pressed.emit()
	elif act == "_reset":
		reset_pressed.emit()
	elif act == "_fullscreen":
		_request_landscape_fullscreen()

func _request_landscape_fullscreen() -> void:
	if OS.has_feature("web"):
		# Enters fullscreen and locks landscape orientation where supported (Android Chrome/Firefox/Edge!)
		JavaScriptBridge.eval("""
			(function() {
				const el = document.documentElement;
				const req = el.requestFullscreen || el.webkitRequestFullscreen;
				if (!document.fullscreenElement && !document.webkitFullscreenElement && req) {
					Promise.resolve(req.call(el)).then(() => {
						if (screen.orientation && screen.orientation.lock) {
							screen.orientation.lock('landscape').catch(() => {});
						}
					}).catch(() => {});
				} else if (document.exitFullscreen) {
					document.exitFullscreen().catch(() => {});
				} else if (document.webkitExitFullscreen) {
					document.webkitExitFullscreen();
				}
			})();
		""")

func _set_finger_action(finger_idx: int, action: String) -> void:
	if _finger_map.has(finger_idx):
		var old_act: String = str(_finger_map[finger_idx])
		if old_act == action:
			return
		_dec_action(old_act)
	_finger_map[finger_idx] = action
	_inc_action(action)

func _clear_finger(finger_idx: int) -> void:
	if not _finger_map.has(finger_idx):
		return
	var old_act: String = str(_finger_map[finger_idx])
	_finger_map.erase(finger_idx)
	_dec_action(old_act)

func _inc_action(action: String) -> void:
	var c: int = int(_action_counts.get(action, 0)) + 1
	_action_counts[action] = c
	if c == 1:
		Input.action_press(action)
	_refresh_pad_visuals()

func _dec_action(action: String) -> void:
	var c: int = maxi(int(_action_counts.get(action, 0)) - 1, 0)
	_action_counts[action] = c
	if c == 0:
		Input.action_release(action)
	_refresh_pad_visuals()

func release_all() -> void:
	for act_key in _action_counts.keys():
		var act: String = str(act_key)
		if int(_action_counts[act]) > 0:
			Input.action_release(act)
	_finger_map.clear()
	_action_counts.clear()
	_mouse_action = ""
	_refresh_pad_visuals()

func _refresh_pad_visuals() -> void:
	for pd: Dictionary in _pads:
		if bool(pd["is_signal"]):
			continue
		var act: String = str(pd["action"])
		var active: bool = int(_action_counts.get(act, 0)) > 0
		if active != bool(pd["pressed"]):
			pd["pressed"] = active
			var ctrl := pd["control"] as Panel
			ctrl.add_theme_stylebox_override("panel", pd["sb_pressed"] if active else pd["sb_idle"])
