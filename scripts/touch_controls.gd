class_name TouchControls
extends CanvasLayer

## Multi-touch landscape controls overlay for Web (HTML5) & Android/iOS.
## Uses raw screen touch/drag events with per-finger tracking & action ref-counting
## so simultaneous Steer + Gas + Drift and thumb sliding between Left/Right feel flawless.

signal pause_pressed
signal reset_pressed

var _root: Control
var _pads: Array[Dictionary] = []
var _finger_map: Dictionary = {} # finger_index (int) -> action_name (String)
var _action_counts: Dictionary = {} # action_name (String) -> int
var _mouse_action: String = ""

var active_allowed: bool = false
var force_enabled: bool = false

func _ready() -> void:
	layer = 14
	force_enabled = is_touch_device()
	_build_ui()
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

func set_force_enabled(enabled: bool) -> void:
	force_enabled = enabled
	if not enabled:
		release_all()
	_update_visibility()

func is_shown_now() -> bool:
	return _root != null and _root.visible

func _update_visibility() -> void:
	if _root:
		_root.visible = (active_allowed and force_enabled)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		release_all()

func _make_pad(label_txt: String, action: String, bg: Color, anchor_preset: Control.LayoutPreset, off_l: float, off_t: float, off_r: float, off_b: float, font_sz: int = 24, is_signal: bool = false) -> Control:
	var panel := Panel.new()
	panel.set_anchors_preset(anchor_preset)
	panel.offset_left = off_l
	panel.offset_top = off_t
	panel.offset_right = off_r
	panel.offset_bottom = off_b
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb_idle := StyleBoxFlat.new()
	sb_idle.bg_color = Color(bg.r, bg.g, bg.b, 0.46)
	sb_idle.border_color = Color(1.0, 1.0, 1.0, 0.34)
	sb_idle.set_border_width_all(2)
	sb_idle.set_corner_radius_all(18)

	var sb_pressed := StyleBoxFlat.new()
	sb_pressed.bg_color = Color(bg.lightened(0.22).r, bg.lightened(0.22).g, bg.lightened(0.22).b, 0.84)
	sb_pressed.border_color = BauhausPalette.CREAM
	sb_pressed.set_border_width_all(3)
	sb_pressed.set_corner_radius_all(18)

	panel.add_theme_stylebox_override("panel", sb_idle)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", BauhausPalette.CREAM)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)

	_root.add_child(panel)
	_pads.append({
		"control": panel,
		"action": action,
		"sb_idle": sb_idle,
		"sb_pressed": sb_pressed,
		"is_signal": is_signal,
		"pressed": false,
	})
	return panel

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Bottom-Left: generous ergonomic Steering pads (◀ / ▶)
	_make_pad("◀", "steer_left",  Color("#1D222B"), Control.PRESET_BOTTOM_LEFT,  28.0, -172.0, 168.0, -28.0, 44)
	_make_pad("▶", "steer_right", Color("#1D222B"), Control.PRESET_BOTTOM_LEFT, 186.0, -172.0, 326.0, -28.0, 44)

	# Bottom-Right: Manual GAS + BRK + DRIFT pads
	_make_pad("GAS",   "accelerate", Color("#2D6B59"), Control.PRESET_BOTTOM_RIGHT, -172.0, -182.0,  -28.0,  -28.0, 26)
	_make_pad("DRIFT", "drift",      Color("#D9941E"), Control.PRESET_BOTTOM_RIGHT, -318.0, -162.0, -190.0,  -28.0, 20)
	_make_pad("BRK",   "brake",      Color("#9E3022"), Control.PRESET_BOTTOM_RIGHT, -172.0, -286.0,  -28.0, -198.0, 20)

	# Top-Right (below Timer/Best card): compact Reset & Pause touch buttons
	_make_pad("↺", "_reset", Color("#1D222B"), Control.PRESET_TOP_RIGHT, -158.0, 132.0, -96.0, 194.0, 28, true)
	_make_pad("⏸", "_pause", Color("#1D222B"), Control.PRESET_TOP_RIGHT,  -86.0, 132.0, -24.0, 194.0, 24, true)

func _hit_test(screen_pos: Vector2) -> Dictionary:
	# Slightly padded hitboxes make thumb driving way more forgiving on phones!
	var pad_margin := 14.0
	for pd: Dictionary in _pads:
		var ctrl := pd["control"] as Control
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
		# Allow single-button mouse testing when user toggles Touch UI on desktop!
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
