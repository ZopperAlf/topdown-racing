class_name DevOverlay
extends CanvasLayer

## Touch-friendly in-game developer tuning overlay (strictly disabled in Release builds!).
## Provides live sliders for active CarTuning, SurfaceTuning, Camera, Scenario/Time/Weather
## switching, Stage/Checkpoint teleport, FPS/Draw-Calls/Memory telemetry, and Save/Reset.

var game: Node
var _is_open: bool = false
var _selected_surface: int = 0
var _telemetry_timer: float = 0.0
var _status_timer: float = 0.0
var _syncing_ui: bool = false

var _toggle_btn: Button
var _panel: PanelContainer
var _scroll: ScrollContainer
var _telemetry_lbl: Label
var _status_lbl: Label
var _car_header_lbl: Label
var _car_sliders: Dictionary = {}
var _surf_sliders: Dictionary = {}
var _cam_sliders: Dictionary = {}
var _surf_btns: Array[Button] = []
var _time_btns: Dictionary = {}
var _weather_btns: Dictionary = {}
var _gfx_btns: Array[Button] = []

func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_all_sliders()
	_apply_responsive_layout()
	get_viewport().size_changed.connect(_apply_responsive_layout)

func setup(p_game: Node) -> void:
	game = p_game
	if is_inside_tree():
		_refresh_all_sliders()

func _make_style(bg: Color, border: Color = Color(1, 1, 1, 0.14), radius: int = 10, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _build_ui() -> void:
	# Compact touch-friendly DEV toggle button (top-left)
	_toggle_btn = Button.new()
	_toggle_btn.text = "DEV"
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.custom_minimum_size = Vector2(72, 40)
	_toggle_btn.position = Vector2(12, 12)
	_toggle_btn.add_theme_font_size_override("font_size", 15)
	_toggle_btn.add_theme_color_override("font_color", Color("#F5EBD6"))
	_toggle_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.12, 0.15, 0.80), Color("#E6B325"), 8, 2))
	_toggle_btn.add_theme_stylebox_override("hover", _make_style(Color(0.16, 0.19, 0.24, 0.90), Color("#F0CE74"), 8, 2))
	_toggle_btn.add_theme_stylebox_override("pressed", _make_style(Color("#C98A1A"), Color("#FFF0C0"), 8, 2))
	_toggle_btn.pressed.connect(func(): set_open(not _is_open))
	add_child(_toggle_btn)

	# Frosted dark overlay drawer
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.13, 0.90), Color(1, 1, 1, 0.18), 14, 1))
	add_child(_panel)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 6)
	_panel.add_child(outer_vb)

	# Header bar with title & close button
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "DEV TUNING"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#F0CE74"))
	hdr.add_child(title)

	var close_btn := _make_chip("×", Color("#4A2624"), func(): set_open(false))
	close_btn.custom_minimum_size = Vector2(44, 38)
	hdr.add_child(close_btn)
	outer_vb.add_child(hdr)

	# Live Telemetry readout
	_telemetry_lbl = Label.new()
	_telemetry_lbl.text = "FPS: --  ·  Draws: --  ·  RAM: -- MB"
	_telemetry_lbl.add_theme_font_size_override("font_size", 13)
	_telemetry_lbl.add_theme_color_override("font_color", Color("#9EE8C8"))
	outer_vb.add_child(_telemetry_lbl)

	# Scrollable body for touch friendliness
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vb.add_child(_scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	_scroll.add_child(body)

	# --- Section 1: Active Car Tuning ---
	_car_header_lbl = _make_section_label("AUTO-TUNING")
	body.add_child(_car_header_lbl)
	_add_slider_row(body, _car_sliders, "max_speed", "Top-Speed", 22.0, 54.0, 0.5, func(v):
		_active_car_res().max_speed = v
		_notify_car_changed()
	)
	_add_slider_row(body, _car_sliders, "accel", "Beschleunigung", 10.0, 46.0, 0.5, func(v):
		_active_car_res().accel = v
		_notify_car_changed()
	)
	_add_slider_row(body, _car_sliders, "brake", "Bremse", 14.0, 48.0, 0.5, func(v):
		_active_car_res().brake = v
		_notify_car_changed()
	)
	_add_slider_row(body, _car_sliders, "steer_rate", "Lenkung", 1.8, 4.2, 0.04, func(v):
		_active_car_res().steer_rate = v
		_notify_car_changed()
	)
	_add_slider_row(body, _car_sliders, "drift_steer_mult", "Drift-Lenk.", 1.0, 2.4, 0.04, func(v):
		_active_car_res().drift_steer_mult = v
		_notify_car_changed()
	)
	_add_slider_row(body, _car_sliders, "offroad_grip", "Offroad-Grip", 0.5, 1.8, 0.02, func(v):
		_active_car_res().offroad_grip = v
		_notify_car_changed()
	)
	_add_slider_row(body, _car_sliders, "boost_mult", "Boost-Mult", 0.7, 1.6, 0.02, func(v):
		_active_car_res().boost_mult = v
		_notify_car_changed()
	)
	_add_slider_row(body, _car_sliders, "wheelspin", "Wheelspin", 0.1, 2.2, 0.04, func(v):
		_active_car_res().wheelspin = v
		_notify_car_changed()
	)

	# --- Section 2: Surface Tuning ---
	body.add_child(_make_section_label("UNTERGRUND"))
	var surf_grid := GridContainer.new()
	surf_grid.columns = 3
	surf_grid.add_theme_constant_override("h_separation", 4)
	surf_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(surf_grid)
	for i in range(SurfaceCatalog.count()):
		var s := SurfaceCatalog.get_surface(i)
		var btn := _make_chip(s.display_name, Color(0.18, 0.21, 0.26, 0.92), func():
			_selected_surface = i
			_refresh_surface_ui()
		)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		surf_grid.add_child(btn)
		_surf_btns.append(btn)

	_add_slider_row(body, _surf_sliders, "speed_mult", "Tempo-Faktor", 0.5, 1.15, 0.01, func(v):
		SurfaceCatalog.get_surface(_selected_surface).speed_mult = v
	)
	_add_slider_row(body, _surf_sliders, "grip_mult", "Grip-Faktor", 0.05, 1.5, 0.01, func(v):
		SurfaceCatalog.get_surface(_selected_surface).grip_mult = v
	)
	_add_slider_row(body, _surf_sliders, "drag_add", "Rollwiderstand", 0.0, 1.2, 0.02, func(v):
		SurfaceCatalog.get_surface(_selected_surface).drag_add = v
	)
	_add_slider_row(body, _surf_sliders, "accel_mult", "Antrieb-Faktor", 0.5, 1.2, 0.01, func(v):
		SurfaceCatalog.get_surface(_selected_surface).accel_mult = v
	)

	# --- Section 3: Camera Tuning ---
	body.add_child(_make_section_label("KAMERA"))
	_add_slider_row(body, _cam_sliders, "fov", "FOV", 20.0, 62.0, 0.5, func(v):
		if game: game.cam_fov_override = v
	)
	_add_slider_row(body, _cam_sliders, "height", "Höhe Y", 22.0, 95.0, 1.0, func(v):
		if game: game.cam_height_override = v
	)
	_add_slider_row(body, _cam_sliders, "dist", "Abstand Z", 22.0, 95.0, 1.0, func(v):
		if game: game.cam_dist_override = v
	)
	_add_slider_row(body, _cam_sliders, "zoom", "Speed-Zoom", 0.0, 0.5, 0.01, func(v):
		if game: game.cam_zoom_strength = v
	)

	# --- Section 4: Scenario, Time & Weather ---
	body.add_child(_make_section_label("SZENARIO · ZEIT · WETTER"))
	var scen_row := HBoxContainer.new()
	scen_row.add_theme_constant_override("separation", 6)
	var gp_btn := _make_chip("GP-KURS", Color("#2D4A68"), func():
		if game: game.dev_switch_scenario(false, 0)
		_refresh_all_sliders()
	)
	gp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ral_btn := _make_chip("RALLYE", Color("#7C561E"), func():
		if game: game.dev_switch_scenario(true, int(game.selected_stage_index))
		_refresh_all_sliders()
	)
	ral_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scen_row.add_child(gp_btn)
	scen_row.add_child(ral_btn)
	body.add_child(scen_row)

	var time_row := GridContainer.new()
	time_row.columns = 4
	time_row.add_theme_constant_override("h_separation", 4)
	body.add_child(time_row)
	for pair in [["morning", "MORGEN"], ["day", "TAG"], ["sunset", "SUNSET"], ["night", "NACHT"]]:
		var key: String = pair[0]
		var btn := _make_chip(pair[1], Color(0.18, 0.21, 0.26, 0.92), func():
			if game: game.set_time_of_day(key)
			_refresh_atmosphere_btns()
		)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		time_row.add_child(btn)
		_time_btns[key] = btn

	body.add_child(_make_section_label("BIOM-SZENARIO"))
	var bio_grid := GridContainer.new()
	bio_grid.columns = 2
	bio_grid.add_theme_constant_override("h_separation", 4)
	bio_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(bio_grid)
	for bi in range(ScenarioCatalog.count()):
		var bscn: ScenarioTuning = ScenarioCatalog.get_scenario(bi)
		var bbtn := _make_chip(bscn.display_name, Color(0.20, 0.24, 0.30, 0.92), func():
			if game and game.has_method("apply_scenario"):
				game.call("apply_scenario", bscn, true)
			_refresh_atmosphere_btns()
		)
		bbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bio_grid.add_child(bbtn)

	var wx_row := GridContainer.new()
	wx_row.columns = 3
	wx_row.add_theme_constant_override("h_separation", 4)
	wx_row.add_theme_constant_override("v_separation", 4)
	body.add_child(wx_row)
	for pair in [["clear", "KLAR"], ["fog", "NEBEL"], ["rain", "REGEN"], ["storm", "UNWETTER"], ["snow", "SCHNEE"]]:
		var key: String = pair[0]
		var btn := _make_chip(pair[1], Color(0.18, 0.21, 0.26, 0.92), func():
			if game: game.set_weather(key)
			_refresh_atmosphere_btns()
		)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wx_row.add_child(btn)
		_weather_btns[key] = btn

	body.add_child(_make_section_label("GRAFIKSTUFE"))
	var gfx_row := GridContainer.new()
	gfx_row.columns = 3
	gfx_row.add_theme_constant_override("h_separation", 4)
	body.add_child(gfx_row)
	for qi in range(GraphicsSettings.LABELS.size()):
		var gbtn := _make_chip(GraphicsSettings.LABELS[qi], Color(0.18, 0.21, 0.26, 0.92), func():
			if game and game.has_method("_apply_graphics_quality"):
				game.call("_apply_graphics_quality", qi, true)
			else:
				GraphicsSettings.set_quality(qi)
			_refresh_atmosphere_btns()
		)
		gbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gfx_row.add_child(gbtn)
		_gfx_btns.append(gbtn)

	# --- Section 5: Teleport (Stages & Checkpoints) ---
	body.add_child(_make_section_label("SPRUNG · ETAPPEN & CHECKPOINTS"))
	var stage_row := GridContainer.new()
	stage_row.columns = 4
	stage_row.add_theme_constant_override("h_separation", 4)
	body.add_child(stage_row)
	for s_idx in range(TrackBuilder.STAGES.size()):
		var sb := _make_chip("E%d" % (s_idx + 1), Color("#36454F"), func():
			if game: game.dev_switch_scenario(true, s_idx)
			_refresh_all_sliders()
		)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_row.add_child(sb)

	var cp_grid := GridContainer.new()
	cp_grid.columns = 4
	cp_grid.add_theme_constant_override("h_separation", 4)
	cp_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(cp_grid)
	var cp_items: Array = [["START", -1], ["CP1", 0], ["CP2", 1], ["CP3", 2], ["CP4", 3], ["CP5", 4], ["CP6", 5], ["ZIEL", 99]]
	for it in cp_items:
		var lbl_cp: String = it[0]
		var idx_cp: int = it[1]
		var cb := _make_chip(lbl_cp, Color("#293C38"), func():
			if game: game.dev_teleport_checkpoint(idx_cp)
		)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cp_grid.add_child(cb)

	# --- Footer Actions: Save & Reset ---
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	var save_btn := _make_chip("SPEICHERN", Color("#256A46"), func():
		if game and game.dev_save_tuning():
			_show_status("Gespeichert!")
		else:
			_show_status("Fehler beim Speichern")
	)
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rst_btn := _make_chip("ZURÜCKSETZEN", Color("#7A3128"), func():
		if game:
			game.dev_reset_tuning()
			_refresh_all_sliders()
			_show_status("Standardwerte wiederhergestellt")
	)
	rst_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(save_btn)
	act_row.add_child(rst_btn)
	outer_vb.add_child(act_row)

	_status_lbl = Label.new()
	_status_lbl.text = ""
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color("#F0CE74"))
	outer_vb.add_child(_status_lbl)

func _make_section_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#A9B8CC"))
	return l

func _make_chip(txt: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color("#F5F0E6"))
	b.add_theme_stylebox_override("normal", _make_style(bg, Color(1, 1, 1, 0.14), 7, 1))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), Color(1, 1, 1, 0.30), 7, 1))
	b.add_theme_stylebox_override("pressed", _make_style(bg.lightened(0.26), Color("#F0CE74"), 7, 2))
	b.pressed.connect(cb)
	return b

func _add_slider_row(parent: VBoxContainer, bucket: Dictionary, key: String, label_txt: String, min_v: float, max_v: float, step_v: float, on_change: Callable) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	var nm := Label.new()
	nm.text = label_txt
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", Color("#E8E4DC"))
	var val_lbl := Label.new()
	val_lbl.text = "0.00"
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", Color("#F0CE74"))
	top.add_child(nm)
	top.add_child(val_lbl)
	row.add_child(top)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.focus_mode = Control.FOCUS_NONE
	sl.custom_minimum_size = Vector2(0, 30)
	sl.value_changed.connect(func(v: float):
		val_lbl.text = "%.2f" % v if step_v < 0.25 else "%.1f" % v
		if not _syncing_ui:
			on_change.call(v)
	)
	row.add_child(sl)
	parent.add_child(row)
	bucket[key] = { "slider": sl, "label": val_lbl, "step": step_v }

func _active_car_res() -> CarTuning:
	var idx: int = int(game.selected_car_index) if game != null else 0
	return CarCatalog.get_car_resource(idx)

func _notify_car_changed() -> void:
	if game != null and game.has_method("dev_apply_active_car_tuning"):
		game.dev_apply_active_car_tuning()

func _refresh_all_sliders() -> void:
	if _car_sliders.is_empty():
		return
	_syncing_ui = true
	var c := _active_car_res()
	_car_header_lbl.text = "AUTO-TUNING · %s (%s)" % [c.short_name, c.tier]
	_set_slider(_car_sliders, "max_speed", c.max_speed)
	_set_slider(_car_sliders, "accel", c.accel)
	_set_slider(_car_sliders, "brake", c.brake)
	_set_slider(_car_sliders, "steer_rate", c.steer_rate)
	_set_slider(_car_sliders, "drift_steer_mult", c.drift_steer_mult)
	_set_slider(_car_sliders, "offroad_grip", c.offroad_grip)
	_set_slider(_car_sliders, "boost_mult", c.boost_mult)
	_set_slider(_car_sliders, "wheelspin", c.wheelspin)

	if game != null:
		_set_slider(_cam_sliders, "fov", float(game.cam_fov_override))
		_set_slider(_cam_sliders, "height", float(game.cam_height_override))
		_set_slider(_cam_sliders, "dist", float(game.cam_dist_override))
		_set_slider(_cam_sliders, "zoom", float(game.cam_zoom_strength))
	_syncing_ui = false
	_refresh_surface_ui()
	_refresh_atmosphere_btns()

func _refresh_surface_ui() -> void:
	_syncing_ui = true
	var s := SurfaceCatalog.get_surface(_selected_surface)
	_set_slider(_surf_sliders, "speed_mult", s.speed_mult)
	_set_slider(_surf_sliders, "grip_mult", s.grip_mult)
	_set_slider(_surf_sliders, "drag_add", s.drag_add)
	_set_slider(_surf_sliders, "accel_mult", s.accel_mult)
	_syncing_ui = false
	for i in range(_surf_btns.size()):
		var active: bool = (i == _selected_surface)
		var bg: Color = Color("#C98A1A") if active else Color(0.18, 0.21, 0.26, 0.92)
		var bdr: Color = Color("#FFF0C0") if active else Color(1, 1, 1, 0.14)
		_surf_btns[i].add_theme_stylebox_override("normal", _make_style(bg, bdr, 7, 2 if active else 1))

func _refresh_atmosphere_btns() -> void:
	var tod: String = str(game.time_of_day) if game != null else "sunset"
	var wx: String = str(game.weather) if game != null else "clear"
	for k in _time_btns.keys():
		var act: bool = (str(k) == tod)
		var b := _time_btns[k] as Button
		b.add_theme_stylebox_override("normal", _make_style(Color("#3C628F") if act else Color(0.18, 0.21, 0.26, 0.92), Color("#F0CE74") if act else Color(1, 1, 1, 0.14), 7, 2 if act else 1))
	for k in _weather_btns.keys():
		var act: bool = (str(k) == wx)
		var allowed: bool = true
		if game != null and game.active_scenario != null:
			allowed = game.active_scenario.allows_weather(str(k))
		var b := _weather_btns[k] as Button
		b.disabled = not allowed
		b.modulate.a = 1.0 if allowed else 0.38
		b.add_theme_stylebox_override("normal", _make_style(Color("#2F6E6E") if act else Color(0.18, 0.21, 0.26, 0.92), Color("#F0CE74") if act else Color(1, 1, 1, 0.14), 7, 2 if act else 1))
	var gq: int = GraphicsSettings.get_quality()
	for qi in range(_gfx_btns.size()):
		var act_g: bool = (qi == gq)
		_gfx_btns[qi].add_theme_stylebox_override("normal", _make_style(Color("#C98A1A") if act_g else Color(0.18, 0.21, 0.26, 0.92), Color("#FFF0C0") if act_g else Color(1, 1, 1, 0.14), 7, 2 if act_g else 1))

func _set_slider(bucket: Dictionary, key: String, val: float) -> void:
	if not bucket.has(key):
		return
	var entry: Dictionary = bucket[key]
	var sl := entry["slider"] as HSlider
	var lbl := entry["label"] as Label
	var step_v: float = float(entry["step"])
	sl.value = val
	lbl.text = "%.2f" % val if step_v < 0.25 else "%.1f" % val

func _show_status(msg: String) -> void:
	_status_lbl.text = msg
	_status_timer = 2.2

func set_open(open: bool) -> void:
	_is_open = open
	_panel.visible = open
	if open:
		_refresh_all_sliders()
		_apply_responsive_layout()

func _apply_responsive_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var portrait: bool = vp.y > vp.x * 1.02
	var pw: float = minf(vp.x - 24.0, 400.0) if portrait else clampf(vp.x * 0.28, 320.0, 390.0)
	var ph: float = minf(vp.y - 78.0, vp.y * 0.72) if portrait else (vp.y - 74.0)
	_panel.position = Vector2(12, 58)
	_panel.size = Vector2(pw, ph)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_F1 or ke.keycode == KEY_QUOTELEFT):
			set_open(not _is_open)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _status_timer > 0.0:
		_status_timer -= delta
		if _status_timer <= 0.0:
			_status_lbl.text = ""
	if not _is_open:
		return
	_telemetry_timer -= delta
	if _telemetry_timer <= 0.0:
		_telemetry_timer = 0.25
		var fps: float = Engine.get_frames_per_second()
		var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var mem_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
		_telemetry_lbl.text = "FPS: %d  ·  Draws: %d  ·  RAM: %.1f MB" % [int(fps), draws, mem_mb]
