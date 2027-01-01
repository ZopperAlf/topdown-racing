class_name GameMain
extends Node3D

## Root orchestrator for BAUHAUS GP (Art of Rally Golden-Hour Edition).
## Telephoto compressed diorama camera, Scandinavian sunset sky, distance haze,
## floating pollen dust motes, attract mode, Race vs. Time Trial (with Ghost).

enum GameState { MENU, COUNTDOWN, RACING, FINISHED, PAUSED }
enum GameMode { RACE, TIME_TRIAL, RALLY, ENDURANCE }

const RALLY_SAVE_PATH := "user://bauhaus_gp_rally.json"
const ENDURANCE_SAVE_PATH := "user://bauhaus_gp_endurance.json"
const DEV_TUNING_PATH := "user://bauhaus_gp_dev_tuning.json"

const TOTAL_LAPS := 3
# Telephoto Art-of-Rally lens: tight FOV compresses distance & turns the whole track into cinema!
const BASE_CAM_POS := Vector3(0.0, 92.0, 102.0)
const BASE_CAM_TARGET := Vector3(0.0, 0.0, -3.0)
const BASE_CAM_FOV := 33.5
const DEFAULT_CAM_HEIGHT := 44.0
const DEFAULT_CAM_DIST := 48.0
const DEFAULT_CAM_ZOOM := 0.14
# Follow camera in portrait view: largest sideways turn, how quickly it follows, how far it looks ahead (m)
var portrait_cam_turn: float = deg_to_rad(70.0)
var portrait_cam_speed: float = 2.5
var portrait_cam_lead: float = 7.0

var state: GameState = GameState.MENU
var mode: GameMode = GameMode.RACE
var pre_pause_state: GameState = GameState.RACING

var track: TrackBuilder
var skidmarks: SkidmarkManager
var sound: SoundManager
const TouchControlsScript := preload("res://scripts/touch_controls.gd")
const CarCatalogScript := preload("res://scripts/car_catalog.gd")

var hud: HudManager
var touch_controls: TouchControlsScript
var selected_car_index: int = 1 # Default: Valenza HF (Tier B)
var selected_stage_index: int = 0 # Default: Nordic Valley (Leicht)
var menu_stage_index: int = 0 # rally menu selection; the entry after the last stage is the championship
var champ_active: bool = false
var champ_times: Array[float] = [] # finished stages incl. penalties
var champ_penalty: float = 0.0 # restarts of the current stage
var champ_best_time: float = INF
var _rally_ghosts: Dictionary = {} # stage index -> GhostRecorder
var _cam_yaw: float = 0.0
var ai_car_indices: Array[int] = [0, 2, 3]
var ghost: GhostRecorder
var camera: Camera3D
var ambient_motes: CPUParticles3D
var rain_particles: CPUParticles3D
var snow_particles: CPUParticles3D
var key_sun: DirectionalLight3D
var bounce_light: DirectionalLight3D
var world_env: Environment
var sky_mat: ProceduralSkyMaterial
var is_lite_platform: bool = false
var active_scenario: ScenarioTuning = null
var _lightning_timer: float = 4.0
var _lightning_flash: float = 0.0
var _base_sun_energy: float = 1.65
var _base_ambient_energy: float = 0.36
var time_of_day: String = "sunset"
var weather: String = "clear"
var cam_fov_override: float = BASE_CAM_FOV
var cam_height_override: float = DEFAULT_CAM_HEIGHT
var cam_dist_override: float = DEFAULT_CAM_DIST
var cam_zoom_strength: float = DEFAULT_CAM_ZOOM
var _dev_overlay: CanvasLayer = null

var cars: Array[CarController] = []
var player_car: CarController
var ghost_visual: Node3D
var ghost_body_node: Node3D

var countdown_timer: float = 0.0
var countdown_duration: float = 2.60
var countdown_step: int = -1
var _launch_rpm: float = 0.08
var _launch_rpm_at_go: float = 0.08
var _waiting_for_fresh_gas: bool = false
var _launch_timeout: float = 0.0
var _launch_evaluated: bool = false
var _launch_sweet_min: float = 0.68
var _launch_sweet_max: float = 0.86
var _waiting_for_start_press: bool = false
var _start_press_guard: float = 0.0
var shake_amount: float = 0.0
var race_elapsed: float = 0.0
var best_rally_times: Dictionary = {}
var best_rally_time: float = INF
var selected_endurance_diff: int = 1 # 0=LEICHT, 1=MITTEL, 2=SCHWER
var selected_scenario_idx: int = 0
var user_picked_scenario: bool = false
var active_endurance_seed: int = 0
var endurance_times: Array[float] = [] # granted seconds per section, see TrackBuilder.compute_endurance_times
var best_endurance_by_diff: Dictionary = {}
var best_endurance_distance: float = 0.0
var best_endurance_cps: int = 0
var endurance_time_left: float = 0.0
var current_track_is_rally: bool = false
var current_track_stage_index: int = -1
var _rally_cam_target: Vector3 = Vector3.ZERO
var _cam_zoom_smooth: float = 0.0
var _cam_relief: float = 0.0
var _is_loading: bool = false
var _shadow_distance: float = 195.0 # limit of the active graphics tier
var _built_endurance_key: String = "" # seed/difficulty/scenario of the endurance track currently built

func _ready() -> void:
	# Cars & camera move at the 60 Hz physics tick: interpolate so 120/144/165 Hz displays stay smooth
	get_tree().physics_interpolation = true
	Engine.physics_jitter_fix = 0.0
	is_lite_platform = (
		OS.has_feature("web")
		or OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
	)
	_setup_gamepad_bindings()
	_setup_environment()
	_setup_camera()
	_setup_ambient_motes()
	_setup_rain_particles()
	_setup_snow_particles()
	active_scenario = ScenarioCatalog.get_scenario(0)

	if OS.is_debug_build():
		_load_dev_tuning()

	sound = SoundManager.new()
	add_child(sound)

	ghost = GhostRecorder.new()
	ghost.load_best()
	_load_rally_best()
	_load_endurance_best()

	track = TrackBuilder.new()
	add_child(track)
	track.build(false)

	skidmarks = SkidmarkManager.new()
	add_child(skidmarks)

	_build_ghost_visual()

	hud = HudManager.new()
	add_child(hud)
	hud.start_race_pressed.connect(_start_race_mode)
	hud.start_time_trial_pressed.connect(_start_time_trial_mode)
	hud.start_rally_pressed.connect(_start_rally_mode)
	hud.start_endurance_pressed.connect(_start_endurance_mode)
	hud.endurance_diff_selected.connect(_on_endurance_diff_selected)
	hud.scenario_cycle_requested.connect(_on_scenario_cycle)
	hud.weather_cycle_requested.connect(_on_weather_cycle)
	hud.night_toggled.connect(_on_night_toggled)
	hud.stage_selected.connect(_on_stage_selected)
	hud.menu_mode_opened.connect(_on_menu_mode_opened)
	hud.car_selected.connect(_on_car_selected)
	hud.ai_car_cycle_requested.connect(_on_ai_car_cycle)
	hud.ai_cars_randomize_requested.connect(_on_ai_cars_randomize)
	hud.restart_pressed.connect(_restart_current)
	_randomize_ai_cars()
	hud.menu_pressed.connect(_return_to_menu)
	hud.resume_pressed.connect(_toggle_pause)
	hud.mute_toggled.connect(_toggle_mute)
	hud.music_toggled.connect(func():
		sound.cycle_music_level()
		hud.set_music_label(SoundManager.MUSIC_LABELS[sound.music_level])
		sound.play_click()
	)
	hud.set_music_label(SoundManager.MUSIC_LABELS[sound.music_level])
	hud.touch_toggled.connect(_toggle_touch_controls)
	hud.graphics_quality_selected.connect(_on_graphics_quality_selected)

	_apply_graphics_quality(GraphicsSettings.get_quality(), false)

	touch_controls = TouchControlsScript.new()
	add_child(touch_controls)
	touch_controls.pause_pressed.connect(_toggle_pause)
	touch_controls.reset_pressed.connect(_on_touch_reset)
	hud.set_touch_ui_state(touch_controls.force_enabled)

	if OS.is_debug_build():
		var dev_script := load("res://scripts/dev_overlay.gd") as GDScript
		if dev_script != null:
			_dev_overlay = dev_script.new() as CanvasLayer
			add_child(_dev_overlay)
			if _dev_overlay.has_method("setup"):
				_dev_overlay.call("setup", self)

	_enter_attract_menu()

func _setup_gamepad_bindings() -> void:
	# Clean runtime joypad support (works alongside Keyboard & Touch without touching project.godot!)
	_bind_joy_axis("accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_bind_joy_btn("accelerate", JOY_BUTTON_A)
	_bind_joy_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_bind_joy_btn("brake", JOY_BUTTON_B)
	_bind_joy_btn("brake", JOY_BUTTON_X)
	_bind_joy_axis("steer_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_joy_btn("steer_left", JOY_BUTTON_DPAD_LEFT)
	_bind_joy_axis("steer_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_joy_btn("steer_right", JOY_BUTTON_DPAD_RIGHT)
	_bind_joy_btn("reset_car", JOY_BUTTON_Y)
	_bind_joy_btn("reset_car", JOY_BUTTON_BACK)
	_bind_joy_btn("pause_game", JOY_BUTTON_START)

func _bind_joy_axis(action: String, axis: JoyAxis, axis_val: float) -> void:
	if not InputMap.has_action(action):
		return
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = axis_val
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadMotion:
			var em := existing as InputEventJoypadMotion
			if em.axis == axis and signf(em.axis_value) == signf(axis_val):
				return
	InputMap.action_add_event(action, ev)

func _bind_joy_btn(action: String, btn: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton and (existing as InputEventJoypadButton).button_index == btn:
			return
	InputMap.action_add_event(action, ev)

func _load_rally_best() -> void:
	best_rally_times.clear()
	best_rally_time = INF
	if not FileAccess.file_exists(RALLY_SAVE_PATH):
		return
	var f := FileAccess.open(RALLY_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		if parsed.has("best_times") and typeof(parsed["best_times"]) == TYPE_DICTIONARY:
			var bt_dict: Dictionary = parsed["best_times"]
			for k in bt_dict.keys():
				best_rally_times[str(k)] = float(bt_dict[k])
		elif parsed.has("best_time"):
			var bt: float = float(parsed.get("best_time", -1.0))
			if bt > 0.0:
				best_rally_times["0"] = bt
		var cb: float = float(parsed.get("champ_best", -1.0))
		champ_best_time = cb if cb > 0.0 else INF
		_sync_active_rally_best()

func _sync_active_rally_best() -> void:
	var key := str(selected_stage_index)
	best_rally_time = float(best_rally_times[key]) if best_rally_times.has(key) else INF

func _save_rally_best(t: float) -> bool:
	var key := str(selected_stage_index)
	var prev: float = float(best_rally_times[key]) if best_rally_times.has(key) else INF
	if t < prev:
		best_rally_times[key] = t
		best_rally_time = t
		_write_rally_save()
		return true
	return false

func _save_champ_best(t: float) -> bool:
	if t >= champ_best_time:
		return false
	champ_best_time = t
	_write_rally_save()
	return true

func _write_rally_save() -> void:
	var f := FileAccess.open(RALLY_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"best_times": best_rally_times,
			"best_time": best_rally_time,
			"champ_best": -1.0 if is_inf(champ_best_time) else champ_best_time,
		}))
		f.close()

func _rally_ghost(stage: int) -> GhostRecorder:
	if not _rally_ghosts.has(stage):
		var g := GhostRecorder.new("user://bauhaus_gp_ghost_stage_%d.json" % stage)
		g.load_best()
		_rally_ghosts[stage] = g
	return _rally_ghosts[stage]

## Ghost of the current track, null in modes without one.
func _active_ghost() -> GhostRecorder:
	if mode == GameMode.TIME_TRIAL:
		return ghost
	return _rally_ghost(selected_stage_index) if mode == GameMode.RALLY else null

## One entry per car: empty = available, otherwise what unlocks it.
func _car_locks() -> Array[String]:
	var out: Array[String] = []
	for i in range(CarCatalogScript.count()):
		out.append(RallyProgress.lock_text(CarCatalogScript.get_car_resource(i).id, best_rally_times, champ_best_time))
	return out

func _load_endurance_best() -> void:
	best_endurance_by_diff.clear()
	best_endurance_distance = 0.0
	best_endurance_cps = 0
	if not FileAccess.file_exists(ENDURANCE_SAVE_PATH):
		return
	var f := FileAccess.open(ENDURANCE_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		if parsed.has("best_by_diff") and typeof(parsed["best_by_diff"]) == TYPE_DICTIONARY:
			var bd: Dictionary = parsed["best_by_diff"]
			for k in bd.keys():
				best_endurance_by_diff[str(k)] = float(bd[k])
		elif parsed.has("best_distance"):
			best_endurance_by_diff["1"] = float(parsed.get("best_distance", 0.0))
		best_endurance_cps = int(parsed.get("best_cps", 0))
		_sync_active_endurance_best()

func _sync_active_endurance_best() -> void:
	var key := str(selected_endurance_diff)
	best_endurance_distance = float(best_endurance_by_diff[key]) if best_endurance_by_diff.has(key) else 0.0

func _on_endurance_diff_selected(diff_idx: int) -> void:
	selected_endurance_diff = clampi(diff_idx, 0, TrackBuilder.ENDURANCE_DIFFICULTIES.size() - 1)
	_use_default_scenario(GameMode.ENDURANCE)
	_sync_menu_scenario_ui()
	_sync_menu_records()
	sound.play_click()

func _save_endurance_best(dist_m: float, cps: int) -> bool:
	var key := str(selected_endurance_diff)
	var prev: float = float(best_endurance_by_diff[key]) if best_endurance_by_diff.has(key) else 0.0
	if dist_m > prev:
		best_endurance_by_diff[key] = dist_m
		best_endurance_distance = dist_m
		best_endurance_cps = maxi(best_endurance_cps, cps)
		var f := FileAccess.open(ENDURANCE_SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({
				"best_by_diff": best_endurance_by_diff,
				"best_distance": best_endurance_distance,
				"best_cps": best_endurance_cps,
			}))
			f.close()
		return true
	return false

func _on_stage_selected(idx: int) -> void:
	menu_stage_index = posmod(idx, TrackBuilder.STAGES.size() + 1)
	sound.play_click()
	_sync_menu_stage()
	_use_default_scenario(GameMode.RALLY)
	_sync_menu_scenario_ui()

func _is_champ_selected() -> bool:
	return menu_stage_index == TrackBuilder.STAGES.size()

func _sync_menu_stage() -> void:
	selected_stage_index = 0 if _is_champ_selected() else menu_stage_index
	_sync_active_rally_best()
	hud.set_car_locks(_car_locks())
	hud.set_selected_stage(menu_stage_index, champ_best_time if _is_champ_selected() else best_rally_time)

func _on_scenario_cycle() -> void:
	user_picked_scenario = true
	selected_scenario_idx = (selected_scenario_idx + 1) % ScenarioCatalog.count()
	var scn: ScenarioTuning = ScenarioCatalog.get_scenario(selected_scenario_idx)
	apply_scenario(scn, false)
	_sync_menu_scenario_ui()
	sound.play_click()

func _on_weather_cycle() -> void:
	if active_scenario == null:
		return
	var allowed: PackedStringArray = active_scenario.allowed_weathers
	if allowed.is_empty():
		return
	var cur_i: int = allowed.find(weather)
	var next_i: int = (cur_i + 1) % allowed.size()
	weather = str(allowed[next_i])
	_apply_atmosphere()
	_sync_menu_scenario_ui()
	sound.play_click()

func _on_night_toggled() -> void:
	if time_of_day == "night":
		time_of_day = active_scenario.time_of_day if active_scenario != null and active_scenario.time_of_day != "night" else "sunset"
	else:
		time_of_day = "night"
	_apply_atmosphere()
	_sync_menu_scenario_ui()
	sound.play_click()

func _sync_menu_scenario_ui() -> void:
	if hud != null and active_scenario != null:
		hud.set_scenario_weather_ui(active_scenario.display_name, weather, active_scenario.id, time_of_day == "night")

func _on_graphics_quality_selected(q: int) -> void:
	sound.play_click()
	_apply_graphics_quality(q, true)

func _apply_graphics_quality(q: int, rebuild_active_track: bool = true) -> void:
	GraphicsSettings.set_quality(q)
	var prof: Dictionary = GraphicsSettings.get_profile(q)
	if hud:
		hud.set_graphics_quality(q)
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = float(prof.get("render_scale", 1.0))
	if key_sun != null:
		key_sun.shadow_enabled = bool(prof.get("shadow_enabled", true))
		_shadow_distance = float(prof.get("shadow_max_distance", 195.0))
		key_sun.directional_shadow_max_distance = _shadow_distance
		key_sun.shadow_opacity = float(prof.get("shadow_opacity", 0.88))
		key_sun.light_energy = float(prof.get("sun_energy", 1.65))
	if world_env != null:
		world_env.ambient_light_energy = float(prof.get("ambient_energy", 0.42))
		world_env.fog_aerial_perspective = float(prof.get("aerial_perspective", 0.25))
		world_env.tonemap_exposure = float(prof.get("exposure", 0.96))
		world_env.glow_enabled = bool(prof.get("use_glow", false))
		world_env.ssao_enabled = bool(prof.get("use_ssao", false))
		world_env.ssil_enabled = bool(prof.get("use_ssil", false))
		world_env.adjustment_enabled = bool(prof.get("use_adjustment", false))
	if ambient_motes != null:
		var m_amt: int = int(prof.get("mote_amount", 28))
		ambient_motes.emitting = m_amt > 0
		if m_amt > 0:
			ambient_motes.amount = m_amt
	if rain_particles != null:
		rain_particles.amount = int(prof.get("rain_amount", 140))
	_apply_atmosphere()
	if rebuild_active_track and track != null and not _is_loading:
		track.rebuild_quality_detail()

func _endurance_key() -> String:
	return "%d/%d" % [active_endurance_seed, selected_endurance_diff]

## True when the requested track is already built, so restarts skip the whole rebuild.
func _is_track_current(want_rally: bool, want_stage: int) -> bool:
	if track == null or current_track_is_rally != want_rally or current_track_stage_index != want_stage:
		return false
	return want_stage != TrackBuilder.ENDURANCE_STAGE_INDEX or _built_endurance_key == _endurance_key()

func _rebuild_track(want_rally: bool) -> void:
	var want_end: bool = (mode == GameMode.ENDURANCE and want_rally)
	var want_stage: int = TrackBuilder.ENDURANCE_STAGE_INDEX if want_end else (selected_stage_index if want_rally else -1)
	if _is_track_current(want_rally, want_stage):
		track.apply_scenario_look(active_scenario)
		return
	current_track_is_rally = want_rally
	current_track_stage_index = want_stage
	_built_endurance_key = _endurance_key() if want_end else ""
	if track != null:
		track.queue_free()
	track = TrackBuilder.new()
	add_child(track)
	move_child(track, 0)
	track.build(want_rally, want_stage if want_rally else selected_stage_index, selected_endurance_diff, active_endurance_seed, active_scenario)

func _rebuild_track_async(want_rally: bool, title_txt: String) -> void:
	var want_end: bool = (mode == GameMode.ENDURANCE and want_rally)
	var want_stage: int = TrackBuilder.ENDURANCE_STAGE_INDEX if want_end else (selected_stage_index if want_rally else -1)
	if _is_track_current(want_rally, want_stage):
		track.apply_scenario_look(active_scenario)
		return
	_is_loading = true
	hud.show_loading(title_txt, "Strecke wird vorbereitet…")
	await get_tree().process_frame
	current_track_is_rally = want_rally
	current_track_stage_index = want_stage
	_built_endurance_key = _endurance_key() if want_end else ""
	if track != null:
		remove_child(track)
		track.queue_free()
	track = TrackBuilder.new()
	add_child(track)
	move_child(track, 0)
	track.build_begin(want_rally, want_stage if want_rally else selected_stage_index, selected_endurance_diff, active_endurance_seed, active_scenario)
	for step_i in range(8):
		var st_info: Dictionary = track.build_step(step_i)
		hud.update_loading(float(st_info["progress"]), str(st_info["label"]))
		await get_tree().process_frame
	hud.update_loading(1.0, "Bereit!")
	await get_tree().process_frame
	hud.hide_loading()
	_is_loading = false

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()

	# Warm Nordic Golden-Hour Sky Gradient
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#5A7FA6")
	sm.sky_horizon_color = Color("#E8C49E")
	sm.ground_horizon_color = Color("#CFAF8A")
	sm.ground_bottom_color = Color("#4B5742")
	sm.sun_angle_max = 18.0
	sm.sun_curve = 0.14
	sky_mat = sm
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

	# Cool slate-blue shadow ambient balanced against warm golden raking sun (natural contrast!)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5F7FA6")
	env.ambient_light_energy = 0.22 if is_lite_platform else 0.14
	env.ambient_light_sky_contribution = 0.18

	# Subtle natural atmospheric distance haze (no milky wash-out!)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("#BFA488")
	env.fog_light_energy = 0.42
	env.fog_density = 0.0014
	env.fog_aerial_perspective = 0.35 if not is_lite_platform else 0.18
	env.fog_sky_affect = 0.28

	# Cinematic filmic tonemapping (heavy post-processing auto-disabled on Web/Mobile for smooth 60 FPS!)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.78 if is_lite_platform else 0.74
	env.glow_enabled = not is_lite_platform
	env.glow_intensity = 0.18
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.45
	env.ssao_enabled = not is_lite_platform
	env.ssao_radius = 2.4
	env.ssao_intensity = 1.85
	env.ssil_enabled = not is_lite_platform
	env.ssil_radius = 5.0
	env.ssil_intensity = 0.65
	env.adjustment_enabled = not is_lite_platform
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.06

	world_env = env
	we.environment = env
	add_child(we)

	# Low raking golden-hour key sunlight casting long poetic shadows!
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#FFDCA8")
	sun.light_energy = 1.75 if is_lite_platform else 1.65
	sun.rotation_degrees = Vector3(-28.0, -38.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_opacity = 0.88
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 195.0
	add_child(sun)
	key_sun = sun

	# Gentle sky-colored counter bounce so shadowed sides stay sculpted & readable
	var bounce := DirectionalLight3D.new()
	bounce.light_color = Color("#8EB2DE")
	bounce.light_energy = 0.32
	bounce.rotation_degrees = Vector3(-42.0, 140.0, 0.0)
	bounce.shadow_enabled = false
	add_child(bounce)
	bounce_light = bounce

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.position = BASE_CAM_POS
	camera.fov = BASE_CAM_FOV
	camera.near = 1.0
	camera.far = 520.0
	add_child(camera)
	camera.look_at(BASE_CAM_TARGET, Vector3.UP)

func _setup_ambient_motes() -> void:
	# Soft drifting golden pollen/dust motes across the sunlit valley
	var motes := CPUParticles3D.new()
	motes.position = Vector3(0.0, 8.0, 0.0)
	motes.amount = 36 if is_lite_platform else 110
	motes.lifetime = 8.0
	motes.preprocess = 4.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(78.0, 10.0, 48.0)
	motes.direction = Vector3(1.0, 0.08, 0.25)
	motes.spread = 22.0
	motes.initial_velocity_min = 1.0
	motes.initial_velocity_max = 2.6
	motes.gravity = Vector3.ZERO
	var q := SphereMesh.new()
	q.radius = 0.16
	q.height = 0.32
	q.radial_segments = 6
	q.rings = 4
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color(1.0, 0.90, 0.70, 0.42)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = qm
	motes.mesh = q
	add_child(motes)
	ambient_motes = motes

func _setup_rain_particles() -> void:
	var rp := CPUParticles3D.new()
	rp.position = Vector3(0.0, 34.0, 0.0)
	rp.amount = 140 if is_lite_platform else 320
	rp.lifetime = 0.85
	rp.emitting = false
	rp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rp.emission_box_extents = Vector3(52.0, 2.0, 44.0)
	rp.direction = Vector3(0.16, -1.0, 0.08)
	rp.spread = 4.0
	rp.initial_velocity_min = 42.0
	rp.initial_velocity_max = 52.0
	rp.gravity = Vector3.ZERO
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 1.55, 0.08)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.88, 0.98, 0.56)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = mat
	rp.mesh = bm
	rp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rp)
	rain_particles = rp

func _setup_snow_particles() -> void:
	var sp := CPUParticles3D.new()
	sp.position = Vector3(0.0, 28.0, 0.0)
	sp.amount = 110 if is_lite_platform else 260
	sp.lifetime = 3.2
	sp.emitting = false
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(48.0, 4.0, 42.0)
	sp.direction = Vector3(0.28, -1.0, 0.14)
	sp.spread = 18.0
	sp.initial_velocity_min = 4.5
	sp.initial_velocity_max = 8.5
	sp.gravity = Vector3(0.0, -1.2, 0.0)
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 6
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.97, 1.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	sp.mesh = sm
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sp)
	snow_particles = sp

func apply_scenario(scn: ScenarioTuning, rebuild_track_now: bool = false) -> void:
	if scn == null:
		return
	active_scenario = scn
	time_of_day = scn.time_of_day
	weather = scn.default_weather
	_apply_atmosphere()
	_sync_headlights()
	if track != null and not _is_loading:
		track.apply_scenario_look(scn) # menu background shows the chosen biome right away
	if rebuild_track_now and track != null and not _is_loading:
		var want_r: bool = current_track_is_rally
		current_track_stage_index = -999
		_rebuild_track(want_r)

func _sync_headlights() -> void:
	var hl_on: bool = (time_of_day == "night")
	for c in cars:
		if c != null and is_instance_valid(c):
			c.set_headlights_enabled(hl_on)

func _apply_atmosphere() -> void:
	if world_env == null or sky_mat == null or key_sun == null or bounce_light == null:
		return
	# Apply active scenario palette first, then time-of-day overrides if user tweaked manually
	if active_scenario != null and time_of_day == active_scenario.time_of_day:
		sky_mat.sky_top_color = active_scenario.sky_top_color
		sky_mat.sky_horizon_color = active_scenario.sky_horizon_color
		sky_mat.ground_horizon_color = active_scenario.ground_horizon_color
		sky_mat.ground_bottom_color = active_scenario.ground_bottom_color
		key_sun.light_color = active_scenario.sun_color
		key_sun.light_energy = active_scenario.sun_energy
		key_sun.rotation_degrees = active_scenario.sun_rotation
		bounce_light.light_color = active_scenario.bounce_color
		bounce_light.light_energy = active_scenario.bounce_energy
		world_env.ambient_light_color = active_scenario.ambient_color
		world_env.ambient_light_energy = active_scenario.ambient_energy
		world_env.fog_light_color = active_scenario.fog_color
		world_env.fog_density = active_scenario.fog_density
		world_env.tonemap_exposure = active_scenario.tonemap_exposure
	else:
		match time_of_day:
			"morning":
				sky_mat.sky_top_color = Color("#4E749E")
				sky_mat.sky_horizon_color = Color("#D8BA9E")
				sky_mat.ground_horizon_color = Color("#A89E8A")
				key_sun.light_color = Color("#F5D8B2")
				key_sun.light_energy = 1.10 if is_lite_platform else 1.05
				key_sun.rotation_degrees = Vector3(-20.0, -72.0, 0.0)
				bounce_light.light_color = Color("#7E9EC4")
				bounce_light.light_energy = 0.14
				world_env.ambient_light_color = Color("#7492B4")
				world_env.ambient_light_energy = 0.20 if is_lite_platform else 0.14
				world_env.fog_light_color = Color("#C2AE98")
				world_env.tonemap_exposure = 0.80 if is_lite_platform else 0.76
			"day":
				sky_mat.sky_top_color = Color("#3468A3")
				sky_mat.sky_horizon_color = Color("#A4C2DA")
				sky_mat.ground_horizon_color = Color("#869878")
				key_sun.light_color = Color("#FFF4DE")
				key_sun.light_energy = 1.25 if is_lite_platform else 1.18
				key_sun.rotation_degrees = Vector3(-56.0, -28.0, 0.0)
				bounce_light.light_color = Color("#84A9CC")
				bounce_light.light_energy = 0.16
				world_env.ambient_light_color = Color("#7698B8")
				world_env.ambient_light_energy = 0.22 if is_lite_platform else 0.16
				world_env.fog_light_color = Color("#A8BECE")
				world_env.tonemap_exposure = 0.74 if is_lite_platform else 0.70
			"night":
				sky_mat.sky_top_color = Color("#0C1730")
				sky_mat.sky_horizon_color = Color("#24365A")
				sky_mat.ground_horizon_color = Color("#0E1420")
				key_sun.light_color = Color("#8FA9D6")
				key_sun.light_energy = 0.56 if is_lite_platform else 0.52
				key_sun.rotation_degrees = Vector3(-34.0, 42.0, 0.0)
				bounce_light.light_color = Color("#283A5A")
				bounce_light.light_energy = 0.12
				world_env.ambient_light_color = Color("#8095BC")
				world_env.ambient_light_energy = 0.56 if is_lite_platform else 0.50
				world_env.fog_light_color = Color("#111A2B")
				world_env.tonemap_exposure = 1.08 if is_lite_platform else 1.05
			_: # "sunset" (Natural Nordic Golden Hour)
				sky_mat.sky_top_color = Color("#42658A")
				sky_mat.sky_horizon_color = Color("#CFA780")
				sky_mat.ground_horizon_color = Color("#AC8C6A")
				key_sun.light_color = Color("#F5C98E")
				key_sun.light_energy = 1.18 if is_lite_platform else 1.12
				key_sun.rotation_degrees = Vector3(-28.0, -38.0, 0.0)
				bounce_light.light_color = Color("#6D90BA")
				bounce_light.light_energy = 0.12
				world_env.ambient_light_color = Color("#5F7FA6")
				world_env.ambient_light_energy = 0.20 if is_lite_platform else 0.14
				world_env.fog_light_color = Color("#BFA488")
				world_env.tonemap_exposure = 0.78 if is_lite_platform else 0.74

	# Weather layer overrides (respects scenario allowed_weathers!)
	match weather:
		"fog":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0058
			world_env.fog_aerial_perspective = 0.48 if not is_lite_platform else 0.28
			if rain_particles: rain_particles.emitting = false
			if snow_particles: snow_particles.emitting = false
		"rain":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0032
			key_sun.light_energy *= 0.72
			if rain_particles: rain_particles.emitting = true
			if snow_particles: snow_particles.emitting = false
		"storm":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0044
			key_sun.light_energy *= 0.54
			if rain_particles: rain_particles.emitting = true
			if snow_particles: snow_particles.emitting = false
		"snow":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0034
			if rain_particles: rain_particles.emitting = false
			if snow_particles: snow_particles.emitting = true
		_: # "clear"
			world_env.fog_enabled = true
			world_env.fog_density = active_scenario.fog_density if active_scenario != null else 0.0014
			world_env.fog_aerial_perspective = 0.35 if not is_lite_platform else 0.18
			if rain_particles: rain_particles.emitting = false
			if snow_particles: snow_particles.emitting = false

	_base_sun_energy = key_sun.light_energy
	_base_ambient_energy = world_env.ambient_light_energy
	_sync_headlights()
	_sync_puddle_sky()

func _sync_puddle_sky() -> void:
	if track != null and sky_mat != null:
		track.set_sky_look(sky_mat.sky_top_color, sky_mat.sky_horizon_color, 1.0 if weather == "rain" or weather == "storm" else 0.0)

func set_time_of_day(preset: String) -> void:
	time_of_day = preset
	_apply_atmosphere()

func set_weather(preset: String) -> void:
	if active_scenario != null and not active_scenario.allows_weather(preset):
		return
	weather = preset
	_apply_atmosphere()

func dev_apply_active_car_tuning() -> void:
	if player_car != null:
		player_car.apply_tuning(CarCatalogScript.get_car_resource(selected_car_index))

func dev_switch_scenario(is_rally: bool, stage_idx: int = 0) -> void:
	if is_rally:
		var n: int = TrackBuilder.STAGES.size()
		selected_stage_index = ((stage_idx % n) + n) % n
		_sync_active_rally_best()
		champ_active = false
		mode = GameMode.RALLY
	else:
		mode = GameMode.RACE
	_begin_session()
	# Skip waiting-for-press in Dev quick-switch so player can drive right away
	_waiting_for_start_press = false
	_launch_evaluated = true
	countdown_timer = 0.0
	state = GameState.RACING
	hud.fade_out_countdown()
	for c in cars:
		c.controls_enabled = true

func dev_teleport_checkpoint(cp_idx: int) -> void:
	if track == null or player_car == null:
		return
	var target_s: float = 0.0
	var next_cp: int = 0
	if track.is_rally_stage:
		if cp_idx < 0:
			target_s = 0.0
			next_cp = 0
		elif cp_idx >= 99:
			target_s = maxf(track.total_length - 18.0, 0.0)
			next_cp = track.checkpoints.size()
		else:
			var idx: int = clampi(cp_idx, 0, track.checkpoints.size() - 1)
			if not track.checkpoints.is_empty():
				target_s = maxf(float(track.checkpoints[idx]["s"]) - 10.0, 0.0)
				next_cp = idx
	else:
		var frac: float = 0.0 if cp_idx < 0 else (0.95 if cp_idx >= 99 else float(cp_idx + 1) / 7.0)
		target_s = clampf(frac, 0.0, 0.96) * track.total_length
	# Make sure we're actually racing & unlocked
	if state == GameState.COUNTDOWN or state == GameState.MENU:
		_waiting_for_start_press = false
		_launch_evaluated = true
		state = GameState.RACING
		hud.show_hud(mode == GameMode.TIME_TRIAL or mode == GameMode.RALLY or mode == GameMode.ENDURANCE)
		hud.fade_out_countdown()
		if touch_controls:
			touch_controls.set_active_allowed(true)
	player_car.teleport_to_s(target_s, next_cp)
	_rally_cam_target = player_car.global_position
	sound.play_respawn()

func _load_dev_tuning() -> void:
	if not OS.is_debug_build() or not FileAccess.file_exists(DEV_TUNING_PATH):
		return
	var f := FileAccess.open(DEV_TUNING_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	if parsed.has("cars") and typeof(parsed["cars"]) == TYPE_DICTIONARY:
		CarCatalogScript.apply_overrides(parsed["cars"])
	if parsed.has("surfaces") and typeof(parsed["surfaces"]) == TYPE_DICTIONARY:
		SurfaceCatalog.apply_overrides(parsed["surfaces"])
	if parsed.has("camera") and typeof(parsed["camera"]) == TYPE_DICTIONARY:
		var cd: Dictionary = parsed["camera"]
		cam_fov_override = float(cd.get("fov", BASE_CAM_FOV))
		cam_height_override = float(cd.get("height", DEFAULT_CAM_HEIGHT))
		cam_dist_override = float(cd.get("dist", DEFAULT_CAM_DIST))
		cam_zoom_strength = float(cd.get("zoom", DEFAULT_CAM_ZOOM))

func dev_save_tuning() -> bool:
	if not OS.is_debug_build():
		return false
	var payload := {
		"cars": CarCatalogScript.export_overrides(),
		"surfaces": SurfaceCatalog.export_overrides(),
		"camera": {
			"fov": cam_fov_override,
			"height": cam_height_override,
			"dist": cam_dist_override,
			"zoom": cam_zoom_strength,
		},
	}
	var f := FileAccess.open(DEV_TUNING_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

func dev_reset_tuning() -> void:
	CarCatalogScript.reset_all_to_defaults()
	SurfaceCatalog.reset_all_to_defaults()
	cam_fov_override = BASE_CAM_FOV
	cam_height_override = DEFAULT_CAM_HEIGHT
	cam_dist_override = DEFAULT_CAM_DIST
	cam_zoom_strength = DEFAULT_CAM_ZOOM
	dev_apply_active_car_tuning()
	if OS.is_debug_build() and FileAccess.file_exists(DEV_TUNING_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DEV_TUNING_PATH))

func _build_ghost_visual() -> void:
	if ghost_visual != null:
		ghost_visual.queue_free()
	ghost_visual = Node3D.new()
	ghost_visual.visible = false
	add_child(ghost_visual)

	ghost_body_node = Node3D.new()
	ghost_visual.add_child(ghost_body_node)

	var g := _active_ghost()
	var spec: Dictionary = CarCatalogScript.get_car(g.best_car if g != null and g.best_car >= 0 else selected_car_index)
	var body := CarModel.create_ghost(str(spec.get("model", CarModel.FALLBACK_PATH)))
	if body != null:
		ghost_body_node.add_child(body)

func _randomize_ai_cars() -> void:
	var n: int = CarCatalogScript.count()
	var pool: Array[int] = []
	for k in range(n):
		pool.append(k)
	pool.shuffle()
	ai_car_indices.clear()
	for i in range(3):
		ai_car_indices.append(pool[i % pool.size()])

func _on_ai_cars_randomize() -> void:
	_randomize_ai_cars()
	sound.play_click()
	if hud:
		hud.set_ai_cars(ai_car_indices)
	if state == GameState.MENU:
		_spawn_cars(true)

func _on_ai_car_cycle(slot: int) -> void:
	if slot < 0 or slot >= ai_car_indices.size():
		return
	var n: int = CarCatalogScript.count()
	ai_car_indices[slot] = (ai_car_indices[slot] + 1) % n
	sound.play_click()
	if hud:
		hud.set_ai_cars(ai_car_indices)
	if state == GameState.MENU:
		_spawn_cars(true)

func _on_car_selected(idx: int) -> void:
	selected_car_index = ((idx % CarCatalogScript.count()) + CarCatalogScript.count()) % CarCatalogScript.count()
	sound.play_click()
	hud.set_selected_car(selected_car_index)
	_build_ghost_visual()
	if state == GameState.MENU:
		_spawn_cars(true)

func _clear_cars() -> void:
	for c in cars:
		c.queue_free()
	cars.clear()
	player_car = null
	skidmarks.clear_all()
	ghost_visual.visible = false

func _spawn_cars(attract: bool) -> void:
	_clear_cars()
	var solo: bool = (not attract and (mode == GameMode.TIME_TRIAL or mode == GameMode.RALLY or mode == GameMode.ENDURANCE))
	var count := 1 if solo else 4
	for i in range(count):
		var c := CarController.new()
		var is_p := (not attract and i == 0)
		var is_ai := (attract or i > 0)
		var spec_idx: int = selected_car_index if i == 0 else ai_car_indices[(i - 1) % ai_car_indices.size()]
		var spec: Dictionary = CarCatalogScript.get_car(spec_idx)
		add_child(c)
		c.setup(i, track, skidmarks, is_p, is_ai, TOTAL_LAPS, spec)
		c.controls_enabled = attract
		if is_p:
			player_car = c
			c.boosted.connect(_on_player_boosted)
			c.jumped.connect(_on_player_jumped)
			c.landed.connect(_on_player_landed)
			c.backfired.connect(func(_car: CarController, strength: float): sound.play_backfire(strength))
			c.drift_tier_reached.connect(_on_player_drift_tier)
			c.lap_completed.connect(_on_player_lap)
			c.finished_race.connect(_on_player_finished)
			c.crashed.connect(_on_player_crashed)
			c.respawned.connect(_on_player_respawned)
			c.checkpoint_passed.connect(_on_player_checkpoint)
			c.water_splashed.connect(_on_player_splashed)
			c.water_entered.connect(_on_player_water_entered)
			c.water_exited.connect(_on_player_water_exited)
			sound.set_engine(c.car_id)
		elif not attract:
			c.finished_race.connect(_on_ai_finished)
			c.ai_mistake.connect(_on_ai_mistake)
		cars.append(c)
	if count > 1:
		for c in cars:
			c.rivals = cars.duplicate()
	_sync_headlights()

func _enter_attract_menu() -> void:
	state = GameState.MENU
	sound.stop_loops()
	if touch_controls:
		touch_controls.set_active_allowed(false)
	_rebuild_track(false)
	_spawn_cars(true)
	hud.set_selected_car(selected_car_index)
	_sync_menu_stage()
	hud.set_ai_cars(ai_car_indices)
	_sync_menu_scenario_ui()
	_sync_menu_records()
	hud.show_menu()

func _enter_attract_menu_async() -> void:
	if _is_loading:
		return
	state = GameState.MENU
	sound.stop_loops()
	if touch_controls:
		touch_controls.set_active_allowed(false)
	await _rebuild_track_async(false, "HAUPTMENÜ")
	_spawn_cars(true)
	hud.set_selected_car(selected_car_index)
	_sync_menu_stage()
	hud.set_ai_cars(ai_car_indices)
	_sync_menu_scenario_ui()
	_sync_menu_records()
	hud.show_menu()

func _start_race_mode() -> void:
	if _is_loading:
		return
	sound.play_click()
	champ_active = false
	mode = GameMode.RACE
	_begin_session_async()

func _start_time_trial_mode() -> void:
	if _is_loading:
		return
	sound.play_click()
	champ_active = false
	mode = GameMode.TIME_TRIAL
	_begin_session_async()

func _start_rally_mode() -> void:
	if _is_loading:
		return
	sound.play_click()
	mode = GameMode.RALLY
	champ_active = _is_champ_selected()
	champ_times.clear()
	champ_penalty = 0.0
	selected_stage_index = 0 if champ_active else menu_stage_index
	_begin_session_async()

func _start_endurance_mode() -> void:
	if _is_loading:
		return
	sound.play_click()
	champ_active = false
	mode = GameMode.ENDURANCE
	active_endurance_seed = randi_range(1000, 9999)
	_sync_active_endurance_best()
	_begin_session_async()

## Championship: "again" on the result screen means next stage (or a new championship after the last one),
## restarting a running stage costs a time penalty.
func _restart_current() -> void:
	if _is_loading:
		return
	sound.play_click()
	if champ_active:
		if state == GameState.FINISHED:
			if champ_times.size() >= TrackBuilder.STAGES.size():
				champ_times.clear()
			champ_penalty = 0.0
			selected_stage_index = champ_times.size()
		elif player_car != null and player_car.race_time > 0.0:
			champ_penalty += RallyProgress.RESTART_PENALTY
	_begin_session_async()

func _return_to_menu() -> void:
	if _is_loading:
		return
	sound.play_click()
	if champ_active:
		champ_active = false
		if user_picked_scenario:
			apply_scenario(ScenarioCatalog.get_scenario(selected_scenario_idx), false)
	get_tree().paused = false
	_enter_attract_menu_async()

## Applies the mode's own scenario unless the player picked a biome. Weather & night chosen in the menu
## survive, because they are only reset when the scenario really changes.
func _use_default_scenario(for_mode: GameMode) -> void:
	if champ_active and for_mode == GameMode.RALLY:
		# Same conditions for everyone, otherwise championship times could not be compared
		apply_scenario(ScenarioCatalog.get_for_stage(selected_stage_index), false)
		return
	if user_picked_scenario:
		return
	var scn: ScenarioTuning = ScenarioCatalog.get_scenario(0)
	if for_mode == GameMode.RALLY:
		scn = ScenarioCatalog.get_for_stage(selected_stage_index)
	elif for_mode == GameMode.ENDURANCE:
		scn = ScenarioCatalog.get_scenario(selected_endurance_diff % ScenarioCatalog.count())
	selected_scenario_idx = maxi(ScenarioCatalog.PATHS.find("res://resources/scenarios/%s.tres" % scn.id), 0)
	if active_scenario == null or active_scenario.id != scn.id:
		apply_scenario(scn, false)

func _on_menu_mode_opened(for_mode: int) -> void:
	sound.play_click()
	hud.set_car_locks(_car_locks())
	_use_default_scenario(for_mode as GameMode)
	_sync_menu_scenario_ui()
	_sync_menu_records()

func _sync_menu_records() -> void:
	_sync_active_endurance_best()
	hud.set_menu_records(ghost.best_time, best_endurance_distance)

func _begin_session_async() -> void:
	get_tree().paused = false
	_use_default_scenario(mode)
	_apply_atmosphere()
	var want_rally: bool = (mode == GameMode.RALLY or mode == GameMode.ENDURANCE)
	if mode == GameMode.ENDURANCE and active_endurance_seed <= 0:
		active_endurance_seed = randi_range(1000, 9999)
	var e_lbl: String = str(TrackBuilder.ENDURANCE_DIFFICULTIES[selected_endurance_diff]["label"])
	var load_title: String = ("AUSDAUER · %s · #%d" % [e_lbl, active_endurance_seed]) if mode == GameMode.ENDURANCE else (str(TrackBuilder.STAGES[selected_stage_index]["short"]) if mode == GameMode.RALLY else ("ZEITFAHREN" if mode == GameMode.TIME_TRIAL else "GP-RENNEN"))
	if champ_active:
		load_title = "MEISTERSCHAFT %d/%d · %s" % [selected_stage_index + 1, TrackBuilder.STAGES.size(), load_title]
	await _rebuild_track_async(want_rally, load_title)
	_begin_session_after_track()

func _begin_session() -> void:
	get_tree().paused = false
	if mode == GameMode.ENDURANCE and active_endurance_seed <= 0:
		active_endurance_seed = randi_range(1000, 9999)
	_rebuild_track(mode == GameMode.RALLY or mode == GameMode.ENDURANCE)
	_begin_session_after_track()

func _begin_session_after_track() -> void:
	_sync_puddle_sky()
	if mode == GameMode.RALLY:
		_sync_active_rally_best()
	hud.set_restart_label("ETAPPE NEU (+%d s)" % int(RallyProgress.RESTART_PENALTY) if champ_active else "NEUSTART")
	if mode == GameMode.ENDURANCE:
		endurance_times = track.compute_endurance_times(CarCatalogScript.get_car_resource(selected_car_index))
		endurance_time_left = endurance_times[0]
	if track.is_rally_stage:
		track.update_checkpoint_visuals(0)
		track.reset_knockables()
	_spawn_cars(false)
	_build_ghost_visual()
	_cam_zoom_smooth = 0.0
	var vp_start: Vector2 = get_viewport().get_visible_rect().size
	var start_port_follow: bool = (vp_start.y > vp_start.x * 1.02 and (mode == GameMode.RACE or mode == GameMode.TIME_TRIAL))
	var use_rally_like: bool = (mode == GameMode.RALLY or mode == GameMode.ENDURANCE)
	if (use_rally_like or start_port_follow) and player_car != null:
		var p_start: Vector3 = player_car.global_position
		_rally_cam_target = Vector3(p_start.x, p_start.y, p_start.z)
		var init_off := Vector3(0.0, 62.0, 48.0) if start_port_follow else Vector3(0.0, 44.0, 48.0)
		_cam_yaw = _portrait_cam_yaw() if vp_start.y > vp_start.x * 1.02 else 0.0
		camera.position = _rally_cam_target + init_off.rotated(Vector3.UP, _cam_yaw)
		camera.look_at(_rally_cam_target, Vector3.UP)
	else:
		camera.position = BASE_CAM_POS
		camera.look_at(BASE_CAM_TARGET, Vector3.UP)
	camera.v_offset = 0.0 if (use_rally_like or start_port_follow) else _gp_view_shift()
	camera.reset_physics_interpolation()
	if _active_ghost() != null:
		_active_ghost().reset_recording()
	race_elapsed = 0.0
	# 4-stage Rallye start: ROT -> ROT -> GELB -> ALLE GRÜN (3 * 0.65s + randomized 0.40..0.95s hold)
	countdown_duration = 1.95 + randf_range(0.40, 0.95)
	countdown_timer = countdown_duration
	countdown_step = -1
	_launch_rpm = 0.08
	_launch_rpm_at_go = 0.08
	_waiting_for_fresh_gas = false
	_launch_timeout = 0.0
	_launch_evaluated = false
	_waiting_for_start_press = true
	_start_press_guard = 0.22
	state = GameState.COUNTDOWN
	var spec_p: Dictionary = CarCatalogScript.get_car(selected_car_index)
	_launch_sweet_min = float(spec_p.get("sweet_min", 0.66))
	_launch_sweet_max = float(spec_p.get("sweet_max", 0.85))
	hud.set_launch_rpm_style(str(spec_p.get("gauge_style", "analog_italy")))
	hud.show_hud(mode == GameMode.TIME_TRIAL or mode == GameMode.RALLY or mode == GameMode.ENDURANCE)
	hud.show_countdown_lights(0, false, "BEREIT")
	hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "BELIEBIGE TASTE / TIPPEN", BauhausPalette.CREAM)
	if touch_controls:
		touch_controls.set_active_allowed(true)
	for c in cars:
		c.controls_enabled = false

func _toggle_pause() -> void:
	if state == GameState.RACING or state == GameState.COUNTDOWN:
		pre_pause_state = state
		state = GameState.PAUSED
		sound.stop_loops()
		if touch_controls:
			touch_controls.set_active_allowed(false)
		hud.set_paused(true)
		sound.play_click()
	elif state == GameState.PAUSED:
		state = pre_pause_state
		if touch_controls:
			touch_controls.set_active_allowed(true)
		hud.set_paused(false)
		sound.play_click()

func _toggle_touch_controls() -> void:
	if touch_controls == null:
		return
	var next_state: bool = not touch_controls.force_enabled
	touch_controls.set_force_enabled(next_state)
	hud.set_touch_ui_state(next_state)
	sound.play_click()

func _on_touch_reset() -> void:
	if state == GameState.RACING and player_car != null:
		player_car.reset_to_track()
		sound.play_click()

func _toggle_mute() -> void:
	sound.muted = not sound.muted
	hud.set_muted(sound.muted)
	if not sound.muted:
		sound.play_click()

func _input(event: InputEvent) -> void:
	Haptics.track_device(event)
	if state != GameState.COUNTDOWN or not _waiting_for_start_press or _start_press_guard > 0.0:
		return
	if event.is_action_pressed("pause_game"):
		return
	var triggered := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		triggered = ke.pressed and not ke.echo and ke.keycode != KEY_ESCAPE
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		triggered = jb.pressed and jb.button_index != JOY_BUTTON_START
	elif event is InputEventScreenTouch:
		triggered = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		triggered = (event as InputEventMouseButton).pressed
	if triggered:
		_waiting_for_start_press = false
		countdown_timer = countdown_duration
		countdown_step = -1
		sound.play_click()
		hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if state == GameState.RACING or state == GameState.COUNTDOWN or state == GameState.PAUSED:
			_toggle_pause()
	elif event.is_action_pressed("reset_car"):
		if state == GameState.RACING and player_car != null:
			player_car.reset_to_track()
			sound.play_click()
		elif state == GameState.FINISHED:
			_restart_current()

func _update_music() -> void:
	if state == GameState.MENU:
		sound.set_music("menu")
	else:
		var duck := -9.0 if state == GameState.PAUSED else (-5.0 if state == GameState.COUNTDOWN else -2.0)
		sound.set_music("rally" if mode == GameMode.RALLY or mode == GameMode.ENDURANCE else "race", duck)

## Tells the player that a rival close by just overshot a corner.
func _on_ai_mistake(car: CarController) -> void:
	if state == GameState.RACING and player_car != null and car.global_position.distance_to(player_car.global_position) < 40.0:
		hud.show_banner(car.racer_name + " VERBREMST SICH!", BauhausPalette.BLUE, 1.3)

func _process(delta: float) -> void:
	_update_music()
	if state == GameState.PAUSED:
		return

	# Thunderstorm lightning flash & delayed rolling thunder
	if weather == "storm" and key_sun != null and world_env != null:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(3.5, 9.5)
			_lightning_flash = 1.0
			if sound != null:
				sound.play_thunder(randf_range(0.65, 1.0))
		if _lightning_flash > 0.0:
			_lightning_flash = maxf(_lightning_flash - delta * 3.8, 0.0)
			key_sun.light_energy = _base_sun_energy + _lightning_flash * 2.8
			world_env.ambient_light_energy = _base_ambient_energy + _lightning_flash * 0.95
		elif absf(key_sun.light_energy - _base_sun_energy) > 0.01:
			key_sun.light_energy = _base_sun_energy
			world_env.ambient_light_energy = _base_ambient_energy

	if state == GameState.COUNTDOWN:
		if _waiting_for_start_press:
			_start_press_guard = maxf(_start_press_guard - delta, 0.0)
			if player_car != null:
				sound.update_car_audio(0.10, false, false, false, true)
			hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "BELIEBIGE TASTE / TIPPEN", BauhausPalette.CREAM)
			return
		countdown_timer -= delta
		# Start RPM mini-game: HOLD forward to rev up, TAP repeatedly to keep needle in Sweet Spot!
		var thr_cd: float = Input.get_action_strength("accelerate")
		if thr_cd > 0.25:
			var push_rate: float = 0.62 if _launch_rpm > _launch_sweet_max else 1.24
			_launch_rpm = minf(_launch_rpm + push_rate * thr_cd * delta, 1.0)
		else:
			_launch_rpm = maxf(_launch_rpm - 0.72 * delta, 0.08)

		if player_car != null:
			player_car.set_revving_at_line(_launch_rpm, delta)
			sound.update_car_audio(0.14 + _launch_rpm * 0.95, false, false, false, true, true)
		hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max)

		var elapsed_cd: float = countdown_duration - countdown_timer
		var lit: int = clampi(int(floorf(elapsed_cd / 0.65)) + 1, 1, 3)
		if countdown_timer > 0.0:
			if lit != countdown_step:
				countdown_step = lit
				hud.show_countdown_lights(lit, false)
				sound.play_beep()
		else:
			state = GameState.RACING
			sound.play_go()
			_launch_rpm_at_go = _launch_rpm
			_launch_evaluated = false
			_launch_timeout = 1.60
			# Player MUST press forward FRESH on Green to launch!
			_waiting_for_fresh_gas = (thr_cd > 0.30)
			for c in cars:
				if c.is_ai:
					c.controls_enabled = true
				elif not _waiting_for_fresh_gas and thr_cd <= 0.30:
					c.controls_enabled = false
			if _waiting_for_fresh_gas:
				hud.show_countdown_lights(3, true, "LOS!")
				hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "LOSLASSEN & NEU GAS!", BauhausPalette.YELLOW)
			else:
				hud.show_countdown_lights(3, true, "LOS!")
				hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "JETZT GAS GEBEN!", Color("#27EE7A"))

	elif state == GameState.RACING:
		race_elapsed += delta
		# Await fresh forward press after GREEN to release player car & score the RPM launch!
		if not _launch_evaluated and player_car != null:
			_launch_timeout -= delta
			var thr_go: float = Input.get_action_strength("accelerate")
			if _waiting_for_fresh_gas:
				# Hold line revving until they release & press forward anew!
				_launch_rpm = maxf(_launch_rpm - 0.38 * delta, 0.08)
				player_car.set_revving_at_line(_launch_rpm, delta)
				hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "LOSLASSEN & NEU GAS!", BauhausPalette.YELLOW)
				if thr_go < 0.18:
					_waiting_for_fresh_gas = false
					hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "JETZT GAS!", Color("#27EE7A"))
			elif thr_go > 0.32 or _launch_timeout <= 0.0:
				_launch_evaluated = true
				player_car.controls_enabled = true
				var score_rpm: float = maxf(_launch_rpm_at_go, _launch_rpm)
				if score_rpm >= _launch_sweet_min and score_rpm <= _launch_sweet_max:
					player_car.trigger_boost(0.45, 1.14, 3.2)
					player_car.wheelspin = maxf(player_car.wheelspin, 1.10)
					hud.show_countdown_lights(3, true, "PERFEKT!")
					hud.update_launch_rpm(score_rpm, _launch_sweet_min, _launch_sweet_max, "OPTIMALER START!", Color("#27EE7A"))
					hud.show_banner("PERFEKT-START!", BauhausPalette.YELLOW, 1.1)
				elif score_rpm > _launch_sweet_max:
					player_car.wheelspin = maxf(player_car.wheelspin, 1.38)
					hud.show_countdown_lights(3, true, "ÜBERDREHT!")
					hud.update_launch_rpm(score_rpm, _launch_sweet_min, _launch_sweet_max, "STARKER WHEELSPIN!", Color("#FF7566"))
				elif score_rpm >= 0.48:
					player_car.trigger_boost(0.28, 1.07, 1.6)
					player_car.wheelspin = maxf(player_car.wheelspin, 0.85)
					hud.show_countdown_lights(3, true, "GUT!")
					hud.update_launch_rpm(score_rpm, _launch_sweet_min, _launch_sweet_max, "GUTER START!", Color("#27EE7A"))
				else:
					hud.show_countdown_lights(3, true, "LOS!")
				get_tree().create_timer(0.80).timeout.connect(func():
					if state == GameState.RACING:
						hud.fade_out_countdown()
				)
		if player_car != null:
			if not _launch_evaluated:
				sound.update_car_audio(0.14 + _launch_rpm * 0.95, false, false, false, true, true)
			else:
				var audio_spd: float = maxf(player_car.speed, player_car.wheelspin * 12.0) / maxf(player_car.car_max_speed, 1.0)
				sound.update_car_audio(audio_spd, player_car.drifting or player_car.wheelspin > 0.22, player_car.boost_timer > 0.0, player_car.airborne, true)
			hud.update_hud(
				_get_player_rank(),
				cars.size(),
				player_car.lap,
				TOTAL_LAPS,
				player_car.race_time,
				player_car.best_lap_time,
				player_car.get_speed_kmh(),
				player_car.drift_charge,
				player_car.drift_tier,
				player_car.boost_timer > 0.0,
				player_car.wrong_way,
				mode == GameMode.TIME_TRIAL,
				best_rally_time if mode == GameMode.RALLY else ghost.best_time,
				player_car.offtrack_level,
				mode == GameMode.RALLY or mode == GameMode.ENDURANCE,
				player_car.next_checkpoint,
				track.checkpoints.size(),
				_medal_goal_text(),
				player_car.grade
			)
			if mode == GameMode.ENDURANCE:
				if _launch_evaluated:
					endurance_time_left -= delta
					if endurance_time_left <= 0.0:
						endurance_time_left = 0.0
						_on_endurance_timeout()
						return
				hud.update_endurance_hud(endurance_time_left, player_car.current_s, best_endurance_distance, player_car.next_checkpoint, track.checkpoints.size(), active_endurance_seed)
			if mode == GameMode.RALLY or mode == GameMode.ENDURANCE:
				hud.update_pacenote(track.query_upcoming_pacenote(player_car.current_s, player_car.speed))
			else:
				hud.update_pacenote({ "active": false })

	elif state == GameState.FINISHED:
		sound.update_car_audio(0.0, false, false, false, false)

func _physics_process(delta: float) -> void:
	if state == GameState.PAUSED:
		for c in cars:
			c.set_physics_process(false)
		return
	for c in cars:
		c.set_physics_process(true)

	if state == GameState.MENU:
		for c in cars:
			if c.finished:
				c.finished = false
				c.lap = 1
				c.max_sector_reached = 0

	var n: int = cars.size()
	for i in range(n):
		for j in range(i + 1, n):
			var a: CarController = cars[i]
			var b: CarController = cars[j]
			if a.respawn_blink_timer > 0.0 or b.respawn_blink_timer > 0.0:
				continue
			if absf(a.global_position.y - b.global_position.y) > 1.8:
				continue
			var d: Vector3 = b.global_position - a.global_position
			d.y = 0.0
			var dist: float = d.length()
			var min_d: float = CarController.CAR_RADIUS * 2.0
			if dist > 0.001 and dist < min_d:
				var dir: Vector3 = d / dist
				var pen: float = (min_d - dist) * 0.5
				a.global_position -= dir * pen
				b.global_position += dir * pen
				var rel_v: float = (b.velocity - a.velocity).dot(dir)
				if rel_v < 0.0:
					var closing: float = -rel_v
					var imp: float = closing * 0.78
					var heavy: bool = closing > 19.0
					a.apply_impact(-dir * imp, clampf(closing / 16.0, 0.2, 1.2), heavy and a.is_ai, false)
					b.apply_impact( dir * imp, clampf(closing / 16.0, 0.2, 1.2), heavy and b.is_ai, false)
					if a.is_player or b.is_player:
						shake_amount = maxf(shake_amount, clampf(closing * 0.032, 0.12, 0.52))
						Haptics.pulse(closing / 20.0, 0.14)
						if closing > 10.0:
							sound.play_crash(closing / 20.0)
						else:
							sound.play_bump(closing / 12.0)

	if mode == GameMode.RACE and state == GameState.RACING and player_car != null:
		for c in cars:
			if c.is_ai:
				var gap: float = player_car.total_progress - c.total_progress
				if gap > 28.0:
					c.ai_rubber_band = lerpf(c.ai_rubber_band, 1.12, delta * 1.5)
				elif gap < -34.0:
					c.ai_rubber_band = lerpf(c.ai_rubber_band, 0.90, delta * 1.5)
				else:
					c.ai_rubber_band = lerpf(c.ai_rubber_band, 1.0, delta * 1.5)

	if state == GameState.RACING and player_car != null and _active_ghost() != null:
		_update_ghost(_active_ghost(), delta)

	# Keep camera synced to the exact physics tick rate -> ZERO micro-stutter / zuckeln!
	_update_camera(delta)

func _update_ghost(g: GhostRecorder, delta: float) -> void:
	g.record_sample(player_car.race_time, player_car.global_position, player_car.heading + player_car.visual_slip, player_car.body_pitch, player_car.body_roll, delta)
	if not g.has_ghost():
		return
	var gs := g.sample_ghost(player_car.race_time)
	if not gs["valid"]:
		return
	var ghost_pos: Vector3 = gs["pos"]
	if g.on_old_heights:
		ghost_pos.y = (track.query_closest(ghost_pos)["pos"] as Vector3).y + CarController.ROAD_SURFACE_OFFSET
	ghost_visual.global_position = ghost_pos
	ghost_visual.rotation.y = float(gs["yaw"])
	ghost_body_node.rotation.x = float(gs["pitch"])
	ghost_body_node.rotation.z = float(gs["roll"])
	if not ghost_visual.visible:
		ghost_visual.visible = true
		ghost_visual.reset_physics_interpolation()

## Moves the whole-track GP view up, so the speedometer & touch buttons do not cover the home straight.
## Portrait shows little to the left & right, so the camera turns a bit into the driving direction. Follows the
## road ahead instead of the car (drifts would make it wobble); the sine keeps it calm when the road comes back.
func _portrait_cam_yaw() -> float:
	var t: Vector3 = track.sample_at_s(player_car.current_s + 8.0 + player_car.speed * 0.3)["tan"]
	return -t.x / maxf(Vector2(t.x, t.z).length(), 0.001) * portrait_cam_turn

func _relief_zoom() -> float:
	var around := 0.0
	for ds: float in [-90.0, -45.0, 45.0, 90.0]:
		around += (track.sample_at_s(player_car.current_s + ds)["pos"] as Vector3).y * 0.25
	return clampf((player_car.ground_y - around) * 0.018, -0.10, 0.18)

## Best medal that is still possible in the running attempt.
func _medal_goal_text() -> String:
	if mode != GameMode.RALLY:
		return ""
	var targets: Array = RallyProgress.STAGE_TARGETS[selected_stage_index]
	var m: int = RallyProgress.medal_for(player_car.race_time, targets)
	return "" if m == RallyProgress.NONE else "%s  %s" % [RallyProgress.MEDAL_NAMES[m], hud.format_time(float(targets[m - 1]))]

func _gp_view_shift() -> float:
	return -13.0 if (touch_controls != null and touch_controls.force_enabled) else -6.0

func _update_camera(delta: float) -> void:
	shake_amount = lerpf(shake_amount, 0.0, clampf(delta * 9.0, 0.0, 1.0))
	var shake := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake_amount

	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	var is_portrait_view: bool = vp_sz.y > vp_sz.x * 1.02
	var use_portrait_race_follow: bool = (is_portrait_view and (mode == GameMode.RACE or mode == GameMode.TIME_TRIAL))
	var use_follow_cam: bool = (state != GameState.MENU and player_car != null and (mode == GameMode.RALLY or mode == GameMode.ENDURANCE or use_portrait_race_follow))

	camera.v_offset = lerpf(camera.v_offset, 0.0 if (use_follow_cam or state == GameState.MENU) else _gp_view_shift(), clampf(delta * 6.5, 0.0, 1.0))
	if use_follow_cam:
		# Calm, rock-steady scrolling telephoto camera (follows true 3D hill elevation!)
		var car_xyz := Vector3(player_car.global_position.x, player_car.global_position.y, player_car.global_position.z)
		var vel_xz := Vector3(player_car.velocity.x, 0.0, player_car.velocity.z)
		var lead: Vector3 = vel_xz * 0.14
		if lead.length() > 4.5:
			lead = lead.normalized() * 4.5
		var raw_target: Vector3 = car_xyz + lead
		if is_portrait_view:
			raw_target += Vector3(0.0, 0.0, -portrait_cam_lead).rotated(Vector3.UP, _cam_yaw) # car sits lower, more road above it
		_rally_cam_target = _rally_cam_target.lerp(raw_target, 1.0 - exp(-5.0 * delta))

		# Minimal, ultra-smooth speed-based zoom out (no FOV warping!)
		var target_zoom: float = clampf(player_car.speed / maxf(player_car.car_max_speed, 1.0), 0.0, 1.15)
		_cam_zoom_smooth = lerpf(_cam_zoom_smooth, target_zoom, 1.0 - exp(-2.8 * delta))
		# Hilltops open the view, valleys bring the camera closer: makes the heights readable from above
		_cam_relief = lerpf(_cam_relief, _relief_zoom(), 1.0 - exp(-1.6 * delta))
		var zoom_mult: float = 1.0 + _cam_zoom_smooth * cam_zoom_strength + _cam_relief

		_cam_yaw = lerpf(_cam_yaw, _portrait_cam_yaw() if is_portrait_view else 0.0, 1.0 - exp(-portrait_cam_speed * delta))
		var base_off := Vector3(0.0, cam_height_override + 18.0, cam_dist_override) if use_portrait_race_follow else Vector3(0.0, cam_height_override, cam_dist_override)
		var desired_pos: Vector3 = _rally_cam_target + base_off.rotated(Vector3.UP, _cam_yaw) * zoom_mult + shake
		camera.position = camera.position.lerp(desired_pos, 1.0 - exp(-5.8 * delta))
		camera.fov = cam_fov_override
		camera.look_at(_rally_cam_target, Vector3.UP)
		if ambient_motes:
			ambient_motes.position = Vector3(_rally_cam_target.x, _rally_cam_target.y + 8.0, _rally_cam_target.z)
		if rain_particles:
			rain_particles.position = Vector3(_rally_cam_target.x, _rally_cam_target.y + 34.0, _rally_cam_target.z)
		if snow_particles:
			snow_particles.position = Vector3(_rally_cam_target.x, _rally_cam_target.y + 28.0, _rally_cam_target.z)
		if key_sun:
			key_sun.directional_shadow_max_distance = minf(155.0, _shadow_distance)
		return

	# GP Circuit whole-track telephoto overview (ultra-steady)
	var bias := Vector3.ZERO
	if state == GameState.MENU:
		var t: float = Time.get_ticks_msec() * 0.00018
		bias = Vector3(sin(t) * 3.5, sin(t * 0.7) * 1.2, cos(t) * 2.0)
	elif player_car != null:
		bias = Vector3(player_car.global_position.x * 0.025, 0.0, player_car.global_position.z * 0.02)

	var gp_scale_y: float = cam_height_override / DEFAULT_CAM_HEIGHT
	var gp_scale_z: float = cam_dist_override / DEFAULT_CAM_DIST
	var target_pos: Vector3 = Vector3(BASE_CAM_POS.x, BASE_CAM_POS.y * gp_scale_y, BASE_CAM_POS.z * gp_scale_z) + bias + shake
	camera.position = camera.position.lerp(target_pos, clampf(delta * 6.5, 0.0, 1.0))
	camera.fov = cam_fov_override
	camera.look_at(BASE_CAM_TARGET + bias * 0.5, Vector3.UP)
	if ambient_motes:
		ambient_motes.position = Vector3(0.0, 8.0, 0.0)
	if rain_particles:
		rain_particles.position = Vector3(0.0, 38.0, 0.0)
	if snow_particles:
		snow_particles.position = Vector3(0.0, 30.0, 0.0)
	if key_sun:
		key_sun.directional_shadow_max_distance = minf(195.0, _shadow_distance)

func _get_player_rank() -> int:
	if player_car == null:
		return 1
	var rank := 1
	for c in cars:
		if c == player_car:
			continue
		if c.finished and not player_car.finished:
			rank += 1
		elif not c.finished and player_car.finished:
			continue
		elif c.finished and player_car.finished:
			if c.race_time < player_car.race_time:
				rank += 1
		elif c.total_progress > player_car.total_progress:
			rank += 1
	return rank

func _on_player_boosted(_car: CarController, power: float) -> void:
	if state != GameState.RACING:
		return
	sound.play_boost(power)
	Haptics.pulse(0.45, 0.12)
	shake_amount = maxf(shake_amount, 0.16)

func _on_player_jumped(_car: CarController) -> void:
	if state == GameState.RACING:
		sound.play_jump()

func _on_player_landed(_car: CarController, strength: float) -> void:
	if state != GameState.RACING:
		return
	sound.play_land()
	Haptics.pulse(0.30 + strength * 0.5, 0.10)
	shake_amount = maxf(shake_amount, 0.24 + strength * 0.40)

func _on_player_drift_tier(_car: CarController, tier: int) -> void:
	if state == GameState.RACING:
		sound.play_drift_tier(tier)

func _on_player_crashed(_car: CarController, intensity: float, out_of_bounds: bool) -> void:
	if state != GameState.RACING:
		return
	sound.play_crash(intensity)
	Haptics.pulse(0.45 + intensity * 0.55, 0.28)
	shake_amount = maxf(shake_amount, clampf(0.28 + intensity * 0.42, 0.25, 0.85))
	if out_of_bounds:
		hud.show_banner("ABFLUG  ·  RESPAWN", BauhausPalette.RED, 1.1)
	elif intensity >= 0.95:
		hud.show_banner("UNFALL!", BauhausPalette.ORANGE, 0.95)

func _on_player_respawned(_car: CarController) -> void:
	if state == GameState.RACING:
		sound.play_respawn()

func _on_player_checkpoint(_car: CarController, cp_idx: int, total_cps: int, split_time: float) -> void:
	if state != GameState.RACING:
		return
	sound.play_checkpoint()
	if mode == GameMode.ENDURANCE:
		endurance_time_left += endurance_times[cp_idx]
		hud.show_time_bonus(endurance_times[cp_idx])
	else:
		var splits: Array = _active_ghost().best_splits if _active_ghost() != null else []
		if cp_idx <= splits.size():
			var diff: float = split_time - float(splits[cp_idx - 1])
			hud.show_banner("CHECKPOINT %d / %d  ·  %+.2f s" % [cp_idx, total_cps, diff], BauhausPalette.TEAL if diff <= 0.0 else BauhausPalette.RED, 1.35)
		else:
			hud.show_banner("CHECKPOINT %d / %d  ·  %s" % [cp_idx, total_cps, hud.format_time(split_time)], BauhausPalette.YELLOW, 1.35)

func _on_endurance_timeout() -> void:
	if state == GameState.FINISHED:
		return
	state = GameState.FINISHED
	if player_car != null:
		player_car.controls_enabled = false
		player_car.finished = true
	if touch_controls:
		touch_controls.set_active_allowed(false)
	hud.update_pacenote({ "active": false })
	sound.play_finish()
	var dist_m: float = player_car.current_s if player_car != null else 0.0
	var cps: int = player_car.next_checkpoint if player_car != null else 0
	var is_rec: bool = _save_endurance_best(dist_m, cps)
	var rows: Array[Dictionary] = [
		{ "label": "DISTANZ", "time_str": "%d m" % int(roundf(dist_m)), "color": BauhausPalette.YELLOW, "is_player": true },
		{ "label": "CHECKPOINTS", "time_str": "%d / %d" % [cps, track.checkpoints.size()], "color": BauhausPalette.TEAL, "is_player": false },
		{ "label": "REKORD", "time_str": "%d m" % int(roundf(best_endurance_distance)), "color": BauhausPalette.BLUE, "is_player": false },
	]
	var title := "NEUER REKORD!" if is_rec else "ZEIT ABGELAUFEN"
	var sub := "WEITESTE DISTANZ: %d m" % int(roundf(best_endurance_distance))
	hud.show_finish(title, sub, rows, true)

func _on_player_splashed(_car: CarController, intensity: float) -> void:
	if state == GameState.RACING:
		sound.play_splash(intensity)

func _on_player_water_entered(_car: CarController, intensity: float) -> void:
	if state == GameState.RACING:
		sound.play_water_enter(intensity)

func _on_player_water_exited(_car: CarController, intensity: float) -> void:
	if state == GameState.RACING:
		sound.play_water_exit(intensity)

func _on_player_lap(_car: CarController, new_lap: int, lap_time: float) -> void:
	if state != GameState.RACING:
		return
	sound.play_lap()
	if new_lap == TOTAL_LAPS:
		hud.show_banner("LETZTE RUNDE  ·  " + hud.format_time(lap_time), BauhausPalette.RED, 2.0)
	else:
		hud.show_banner("RUNDE %d  ·  %s" % [new_lap, hud.format_time(lap_time)], BauhausPalette.BLUE, 1.8)

func _on_ai_finished(_car: CarController, _t: float) -> void:
	pass

func _on_player_finished(car: CarController, total_time: float) -> void:
	state = GameState.FINISHED
	if touch_controls:
		touch_controls.set_active_allowed(false)
	hud.update_pacenote({ "active": false })
	sound.play_finish()
	if mode == GameMode.ENDURANCE:
		var dist_m_fin: float = track.total_length
		var is_rec_e: bool = _save_endurance_best(dist_m_fin, track.checkpoints.size())
		var rows_e: Array[Dictionary] = [
			{ "label": "DISTANZ", "time_str": "%d m" % int(roundf(dist_m_fin)), "color": BauhausPalette.YELLOW, "is_player": true },
			{ "label": "RESTZEIT", "time_str": "%.1f s" % maxf(endurance_time_left, 0.0), "color": BauhausPalette.TEAL, "is_player": false },
			{ "label": "REKORD", "time_str": "%d m" % int(roundf(best_endurance_distance)), "color": BauhausPalette.BLUE, "is_player": false },
		]
		hud.show_finish("AUSDAUER GESCHAFFT!" if is_rec_e else "ZIEL ERREICHT!", "DISTANZ: %d m  ·  REST: %.1f s" % [int(roundf(dist_m_fin)), maxf(endurance_time_left, 0.0)], rows_e, true)
	elif mode == GameMode.RALLY:
		_show_rally_finish(car, total_time)
	elif mode == GameMode.TIME_TRIAL:
		var is_record: bool = ghost.save_if_better(total_time, car.best_lap_time, selected_car_index)
		var rows: Array[Dictionary] = []
		for i in range(car.lap_times.size()):
			rows.append({
				"label": "RUNDE %d" % (i + 1),
				"time_str": hud.format_time(car.lap_times[i]),
				"color": BauhausPalette.BLUE if i % 2 == 0 else BauhausPalette.TEAL,
				"is_player": absf(car.lap_times[i] - car.best_lap_time) < 0.001,
			})
		rows.append({
			"label": "GESAMT",
			"time_str": hud.format_time(total_time),
			"color": BauhausPalette.RED,
			"is_player": true,
		})
		var title := "NEUER REKORD" if is_record else "ZEITFAHREN BEENDET"
		var sub := "GESPEICHERT ALS GHOST  ·  " + hud.format_time(total_time) if is_record else "REKORD: " + hud.format_time(ghost.best_time)
		hud.show_finish(title, sub, rows, true)
	else:
		var sorted: Array[CarController] = cars.duplicate()
		sorted.sort_custom(func(a: CarController, b: CarController):
			if a.finished and b.finished:
				return a.race_time < b.race_time
			if a.finished != b.finished:
				return a.finished
			return a.total_progress > b.total_progress
		)
		var rows: Array[Dictionary] = []
		var player_rank := 1
		for idx in range(sorted.size()):
			var rc: CarController = sorted[idx]
			if rc.is_player:
				player_rank = idx + 1
			rows.append({
				"label": "%d." % (idx + 1),
				"name": rc.racer_name,
				"time_str": hud.format_time(rc.race_time) if rc.finished else "FÄHRT...",
				"color": rc.body_color,
				"is_player": rc.is_player,
			})
		var title := "SIEG · 1. PLATZ" if player_rank == 1 else "%d. PLATZ" % player_rank
		var sub := "GESAMTZEIT  " + hud.format_time(total_time) + "  ·  BESTE RUNDE  " + hud.format_time(car.best_lap_time)
		hud.show_finish(title, sub, rows, false)

func _show_rally_finish(car: CarController, total_time: float) -> void:
	var locks_before: Array[String] = _car_locks()
	var targets: Array = RallyProgress.STAGE_TARGETS[selected_stage_index]
	var medal: int = RallyProgress.medal_for(total_time, targets)
	var is_rec: bool = _save_rally_best(total_time)
	_rally_ghost(selected_stage_index).save_if_better(total_time, INF, selected_car_index, car.checkpoint_splits)
	var title := "ETAPPEN-REKORD!" if is_rec else "RALLYE BEENDET"
	var sub := _rally_result_text(total_time, targets, medal, is_rec, best_rally_time)
	var rows: Array[Dictionary] = []
	var again := "NOCHMAL"
	if champ_active:
		var stage_n: int = TrackBuilder.STAGES.size()
		champ_times.append(total_time + champ_penalty)
		var total := 0.0
		for i in range(champ_times.size()):
			total += champ_times[i]
			rows.append({
				"label": "%d · %s" % [i + 1, TrackBuilder.STAGES[i]["short"]],
				"time_str": hud.format_time(champ_times[i]),
				"color": TrackBuilder.STAGES[i]["col"],
				"is_player": false,
			})
		rows.append({ "label": "GESAMT", "time_str": hud.format_time(total), "color": BauhausPalette.YELLOW, "is_player": true })
		if champ_times.size() < stage_n:
			title = "ETAPPE %d / %d GESCHAFFT" % [champ_times.size(), stage_n]
			again = "NÄCHSTE ETAPPE"
			if champ_penalty > 0.0:
				sub = "INKL. +%d s STRAFE FÜR NEUSTART" % int(champ_penalty)
		else:
			var champ_t: Array = RallyProgress.champ_targets()
			medal = RallyProgress.medal_for(total, champ_t)
			is_rec = _save_champ_best(total)
			title = "MEISTERSCHAFT BEENDET"
			sub = _rally_result_text(total, champ_t, medal, is_rec, champ_best_time)
	else:
		for i in range(car.checkpoint_splits.size()):
			rows.append({
				"label": "CHECKPOINT %d" % (i + 1),
				"time_str": hud.format_time(car.checkpoint_splits[i]),
				"color": BauhausPalette.TEAL if i % 2 == 0 else BauhausPalette.BLUE,
				"is_player": false,
			})
		rows.append({ "label": "ZIEL B", "time_str": hud.format_time(total_time), "color": BauhausPalette.YELLOW, "is_player": true })
	var locks_now: Array[String] = _car_locks()
	var new_cars: PackedStringArray = []
	for i in range(locks_now.size()):
		if locks_now[i] == "" and locks_before[i] != "":
			new_cars.append(str(CarCatalogScript.get_car_resource(i).short_name))
	hud.set_car_locks(locks_now)
	hud.show_finish(title, sub, rows, true, medal, "" if new_cars.is_empty() else "NEUES AUTO: " + ", ".join(new_cars), again)

func _rally_result_text(t: float, targets: Array, medal: int, is_rec: bool, best: float) -> String:
	var out := "NEUE BESTZEIT" if is_rec else "REKORD " + hud.format_time(best)
	if medal < RallyProgress.GOLD:
		out += "  ·  NOCH %.2f s BIS %s" % [t - float(targets[medal]), RallyProgress.MEDAL_NAMES[medal + 1]]
	return out
