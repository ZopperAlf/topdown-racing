class_name GameMain
extends Node3D

## Root orchestrator for TURBO GRAVEL (Art of Rally Golden-Hour Edition).
## Telephoto compressed diorama camera, Scandinavian sunset sky, distance haze,
## floating pollen dust motes, attract mode, Race vs. Time Trial (with Ghost).

enum GameState { MENU, COUNTDOWN, RACING, FINISHED, PAUSED }
enum GameMode { RALLY, CROSS, HILL, ENDURANCE, DESERT, CITY }
const KINDS: Array[String] = ["rally", "cross", "hill", "endurance", "desert", "city"] # TrackCatalog kind per mode
const DAILY := 3 # 4th choice in the random mode, after the difficulties
const DAILY_DIFF := 1

# Save files keep the name from before the game was renamed, otherwise progress would be lost.
const ENDURANCE_SAVE_PATH := "user://bauhaus_gp_endurance.json"
const DEV_TUNING_PATH := "user://bauhaus_gp_dev_tuning.json"

# Telephoto Art-of-Rally lens: tight FOV compresses distance & turns the whole track into cinema!
const BASE_CAM_POS := Vector3(0.0, 92.0, 102.0)
const BASE_CAM_TARGET := Vector3(0.0, 0.0, -3.0)
const BASE_CAM_FOV := 33.5
const CLIMB_FOV := 47.0 # wide enough for valley and horizon
const CLIMB_FOV_SPEED := 13.0 # added at top speed: the road rushes past
const DEFAULT_CAM_HEIGHT := 44.0
const DEFAULT_CAM_DIST := 48.0
const DEFAULT_CAM_ZOOM := 0.14
# Follow camera in portrait view: largest sideways turn, how quickly it follows, how far it looks ahead (m)
var portrait_cam_turn: float = deg_to_rad(70.0)
var portrait_cam_speed: float = 2.5
var portrait_cam_lead: float = 7.0

var state: GameState = GameState.MENU
var mode: GameMode = GameMode.RALLY
var pre_pause_state: GameState = GameState.RACING

var track: TrackBuilder
var skidmarks: SkidmarkManager
var sound: SoundManager
const TouchControlsScript := preload("res://scripts/touch_controls.gd")
const CarCatalogScript := preload("res://scripts/car_catalog.gd")

var hud: HudManager
var touch_controls: TouchControlsScript
var selected_car_index: int = 1 # Default: Valenza HF (Tier B)
var save := SaveGame.new()
var track_id: String = "nordic_valley" # track of the running or next session
var menu_biome: int = 0
var co_pilot := CoPilot.new()
var menu_index: Array[int] = [0, 0, 0, 0, 0, 0] # selection per mode; in those with a championship the entry after the last stage is the championship
var _conditions_id: String = "" # track whose time of day & weather are set
var _built_id: String = ""
var sand_particles: CPUParticles3D
var hints := FirstHints.new()
var testing: bool = false # on the test track of the workshop: no times, medals or points
var _test_area: int = 0
var _test_lane: int = 0
var _test_top: int = 0 # km/h
var _test_back: Array = [] # mode and car from before
var champ_active: bool = false
var champ_times: Array[float] = [] # finished stages
var champ_restarts: int = RallyProgress.CHAMP_RESTARTS # left
var champ_damage := CarDamage.new() # state of the car at the start of the running stage, after the finish: now
var champ_dents: Array[Vector4] = []
var champ_repairs: float = 0.0 # s spent on the service, part of the total time
var _ghosts: Dictionary = {} # track id -> GhostRecorder
var _cam_yaw: float = 0.0
var ai_car_indices: Array[int] = [0, 2, 3] # only the model, the class is the one of the player
var ai_builds: Array[Dictionary] = [{}, {}, {}]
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
var _scene_ambient: float = 0.36 # before shadows are brightened
const DAY_FILL := { "wueste": 0.12, "regenwald": 0.22 } # light that reaches the shadows by day, more on dark ground
const DAY_SHADOW := 0.72
var time_of_day: String = "sunset"
var weather: String = "clear"
var cam_fov_override: float = BASE_CAM_FOV
var cam_height_override: float = DEFAULT_CAM_HEIGHT
var cam_dist_override: float = DEFAULT_CAM_DIST
var _cam_grade: float = 0.0
var cam_zoom_strength: float = DEFAULT_CAM_ZOOM
var _dev_overlay: CanvasLayer = null
var feedback := FeedbackPage.new() # dev mode, see there
var run_share := RunShare.new() # anonymous times, only with consent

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
const LAUNCH_TIME := 1.6 # s after green until the car is released in any case
const LAUNCH_HELD_GO := 0.6 # s left of it when a car with the gas held all the time drives off
var _launch_timeout: float = 0.0
var _launch_evaluated: bool = false
var _launch_sweet_min: float = 0.68
var _launch_sweet_max: float = 0.86
var _waiting_for_start_press: bool = false
var _start_press_guard: float = 0.0
var shake_amount: float = 0.0
var race_elapsed: float = 0.0
var selected_endurance_diff: int = 1 # 0=LEICHT, 1=MITTEL, 2=SCHWER
var daily_active: bool = false
var active_endurance_seed: int = 0
var endurance_times: Array[float] = [] # granted seconds per section, see TrackBuilder.compute_endurance_times
var best_endurance_by_diff: Dictionary = {}
var best_endurance_distance: float = 0.0
var best_endurance_cps: int = 0
var endurance_time_left: float = 0.0
var _time_tick: int = 0 # last full second heard, for the closing countdown
var _rally_cam_target: Vector3 = Vector3.ZERO
const STANDARD_TUNES := { "rally": "SCHOTTERPISTE", "race": "ERSTE KURVE" }
var _lamps_warm: bool = false
var is_soft_start: bool = OS.has_feature("web")
var _soft_start: SoftStart
var _is_warming: bool = false # _prewarm() has just begun
var _reveal_wait: int = 0 # frames before it begins: the camera stays at the car until _prewarm() has drawn everything
var _reveal_t: float = -1.0 # >= 0: the title card of a new country is on, the camera flies back along the road to the car
var _cam_zoom_smooth: float = 0.0
var _cam_relief: float = 0.0
# Mountain roads: how far the camera has to rise so that no slope hides the car, one spot is checked per frame
var _sight: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _sight_i: int = 0
var _cam_lift: float = 0.0
var _is_loading: bool = false
var _warm_key: String = "" # track, car and conditions of the last prewarming
var _shadow_distance: float = 195.0 # limit of the active graphics tier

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
	_setup_sand_particles()
	active_scenario = ScenarioCatalog.get_scenario(0)

	if OS.is_debug_build():
		_load_dev_tuning()

	sound = SoundManager.new()
	add_child(sound)

	save.load_file()
	Career.all_open = FeedbackPage.is_on()
	_find_secrets()
	var last: int = Career.favourite(save.last_class, save)
	selected_car_index = last if last >= 0 else 1
	_recover_car_medals()
	_load_endurance_best()

	track = TrackBuilder.new()
	add_child(track)
	track.build(_menu_spec(), active_scenario)
	_built_id = str(_menu_spec()["id"])

	skidmarks = SkidmarkManager.new()
	add_child(skidmarks)

	_build_ghost_visual()

	hud = HudManager.new()
	add_child(hud)
	hud.add_to_race(hints)
	hud.start_pressed.connect(_start_mode)
	hud.endurance_diff_selected.connect(_on_endurance_diff_selected)
	hud.biome_selected.connect(_on_biome_selected)
	hud.weather_cycle_requested.connect(_on_weather_cycle)
	hud.night_toggled.connect(_on_night_toggled)
	hud.stage_selected.connect(_on_stage_selected)
	hud.menu_mode_opened.connect(_on_menu_mode_opened)
	hud.car_selected.connect(_on_car_selected)
	hud.class_selected.connect(func(cls: String): _on_car_selected(Career.favourite(cls, save)))
	hud.unlock_requested.connect(_on_unlock_requested)
	hud.workshop_event.connect(_on_workshop_event)
	hud.workshop_horn.connect(func(car: String, id: String): sound.try_horn(car, id))
	hud.code_entered.connect(_on_code_entered)
	hud.code_typed.connect(sound.play_click)
	hud.workshop_closed.connect(_on_workshop_closed)
	hud.test_drive.connect(_start_test_drive)
	hud.ai_car_cycle_requested.connect(_on_ai_car_cycle)
	hud.ai_cars_randomize_requested.connect(_on_ai_cars_randomize)
	hud.restart_pressed.connect(_restart_current)
	_randomize_ai_cars()
	hud.menu_pressed.connect(_return_to_menu)
	hud.next_pressed.connect(_start_next)
	hud.service_page.done.connect(_on_service_done)
	hud.service_page.toggled.connect(sound.play_click)
	hud.resume_pressed.connect(_toggle_pause)
	hud.mute_toggled.connect(_toggle_mute)
	hud.music_toggled.connect(func():
		sound.cycle_music_level()
		hud.set_music_label(SoundManager.MUSIC_LABELS[sound.music_level])
		sound.play_click()
	)
	hud.set_music_label(SoundManager.MUSIC_LABELS[sound.music_level])
	hud.tune_stepped.connect(func():
		sound.step_tune(state == GameState.MENU)
		sound.play_click()
	)
	hud.tune_tried.connect(func(id: String):
		sound.jukebox.preview = id
		sound.jukebox.fetch(id)
		if sound.jukebox.stream(id) != null:
			hud.show_tune_state(id, true)
		sound.play_click()
	)
	sound.jukebox.arrived.connect(func(id: String, ok: bool):
		if sound.jukebox.preview == id:
			hud.show_tune_state(id, ok)
	)
	hud.tune_preview_ended.connect(sound.jukebox.end_preview)
	sound.tune_started.connect(func(id: String): # the menu theme after every race would be too much
		hud.cards.now_playing(Career.TUNES.get(id, STANDARD_TUNES.get(id, "")))
	)
	hud.unlock_armed.connect(func(id: String): # start loading before the second press, then the tune is there at once
		if Career.tune_of(id) != "":
			sound.jukebox.fetch(Career.tune_of(id))
		if id.begins_with("car_"):
			hud.car_reveal.prepare(CarCatalogScript.index_of(id.trim_prefix("car_")))
			sound.prepare_rev(id.trim_prefix("car_"))
		if id == "mode_desert":
			hud.car_reveal.prepare_fleet(CarCatalogScript.desert_cars(), DESERT_CARD)
			sound.prepare_rev(DESERT_CARD["lit"]))
	hud.car_reveal.began.connect(sound.play_result.bind("drop"))
	hud.car_reveal.lit.connect(sound.rev_up)
	sound.jukebox.chosen_changed.connect(func(): hud.set_tune_label(sound.jukebox.label(), not sound.jukebox.open.is_empty()))
	sound.jukebox.set_open(Career.open_tunes(save))
	hud.touch_toggled.connect(_toggle_touch_controls)
	hud.graphics_quality_selected.connect(_on_graphics_quality_selected)

	_apply_graphics_quality(GraphicsSettings.get_quality(), false)

	touch_controls = TouchControlsScript.new()
	add_child(touch_controls)
	touch_controls.pause_pressed.connect(_toggle_pause)
	touch_controls.reset_pressed.connect(_on_touch_reset)
	hud.set_touch_ui_state(touch_controls.force_enabled)

	add_child(run_share)
	run_share.changed.connect(hud.refresh_share_btn)
	hud.refresh_share_btn()
	hud.share_page.decided.connect(run_share.decide)
	add_child(feedback)
	feedback.context = _feedback_context
	feedback.more_text = _old_times_text
	feedback.in_race = func() -> bool: return hud.page_name() == "Fahrt"
	feedback.setup(hud._make_button, hud._make_label)
	feedback.opening.connect(func():
		if state == GameState.RACING or state == GameState.COUNTDOWN:
			_toggle_pause()
	)

	if OS.is_debug_build():
		var dev_script := load("res://scripts/dev_overlay.gd") as GDScript
		if dev_script != null:
			_dev_overlay = dev_script.new() as CanvasLayer
			add_child(_dev_overlay)
			if _dev_overlay.has_method("setup"):
				_dev_overlay.call("setup", self)

	_lamps_warm = is_soft_start # comes at the end of it
	_enter_attract_menu()
	if is_soft_start:
		_soft_start = SoftStart.begin(self)
		_soft_start.done.connect(func():
			if state == GameState.MENU and not _is_loading and not cars.is_empty():
				_warm_lamps(true))

func _setup_gamepad_bindings() -> void:
	if not InputMap.has_action("horn"):
		InputMap.add_action("horn")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_H
		InputMap.action_add_event("horn", key)
	_bind_joy_btn("horn", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_joy_btn("horn", JOY_BUTTON_LEFT_STICK)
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

## Track catalog entry (or random track) of the current mode.
func _current_spec() -> Dictionary:
	if testing:
		return TestGround.spec()
	if mode == GameMode.ENDURANCE:
		if daily_active:
			var day: String = today()
			return TrackBuilder.endurance_spec(1000 + hash(day) % 9000, DAILY_DIFF, TrackCatalog.BIOMES[hash(day + "biom") % 4])
		return TrackBuilder.endurance_spec(active_endurance_seed, selected_endurance_diff, TrackCatalog.BIOMES[menu_biome])
	return TrackCatalog.by_id(track_id)

static func today() -> String:
	return Time.get_date_string_from_system()

func _menu_spec() -> Dictionary:
	return TrackCatalog.of_kind("cross")[0]

func _is_circuit() -> bool:
	return mode == GameMode.CROSS

func _laps() -> int:
	return int(_current_spec().get("laps", 1))

func _ghost_of(spec: Dictionary) -> GhostRecorder:
	var id: String = spec["id"]
	if not _ghosts.has(id):
		var g := GhostRecorder.new(GhostRecorder.path_of(spec))
		g.load_best()
		_ghosts[id] = g
	return _ghosts[id]

## Ghost of the current track, null in modes without one.
func _active_ghost() -> GhostRecorder:
	return _ghost_of(_current_spec()) if mode != GameMode.CROSS and mode != GameMode.ENDURANCE and not _for_fun() else null

const DESERT_CARD := { "head": "NEU IN DER GARAGE", "name": "WÜSTENTOUR", "say": "Buggy, Crossbike, Allrad, Truck und Enduro", "lit": "karawan_v8" }

func _on_unlock_requested(id: String) -> void:
	if Career.buy(id, save):
		if not id.begins_with("car_"): # a new car has its own entrance
			sound.play_result("unlock")
		sound.jukebox.set_open(Career.open_tunes(save))
		sound.jukebox.unlocked(Career.tune_of(id))
		if id.begins_with("car_"):
			var idx: int = CarCatalogScript.index_of(id.trim_prefix("car_"))
			_on_car_selected(idx) # new cars want to be driven
			hud.car_reveal.play([idx] as Array[int])
		if id == "mode_desert":
			_find_secrets()
			hud.car_reveal.play_fleet(CarCatalogScript.in_class(CarCatalogScript.DESERT), DESERT_CARD)
		_sync_menu_track()
	else:
		sound.play_back()

func _find_secrets() -> void:
	CarCatalogScript.desert_open = Career.is_open("mode_desert", save)
	CarCatalogScript.found.clear()
	for s: Dictionary in Career.SECRETS:
		for id: String in s["cars"]:
			if Career.is_open("car_" + id, save):
				CarCatalogScript.found.append(CarCatalogScript.index_of(id))

## Ponies run for fun: medals and cheers, but no records, ghosts or points.
func _for_fun() -> bool:
	return testing or CarCatalogScript.is_pony(selected_car_index)

func _pay(key: String, medal: int, per_medal: int = 1) -> Array[int]:
	return ([] as Array[int]) if _for_fun() else Career.pay(key, medal, save, _car_id(), per_medal)

## Everything that helps to find the spot of a note again.
func _feedback_context() -> Dictionary:
	var c := { "page": hud.page_name(), "car": _car_id(), "class": _car_class() }
	if state == GameState.PAUSED:
		c["page"] = "Pause"
	if state != GameState.MENU and track != null and is_instance_valid(player_car):
		var p := player_car
		c["track"] = (track_id if mode != GameMode.ENDURANCE else "random") if not testing else TestGround.ID
		if mode == GameMode.ENDURANCE:
			c.merge({ "seed": active_endurance_seed, "diff": selected_endurance_diff, "land": TrackCatalog.BIOMES[menu_biome], "daily": daily_active })
		c.merge({
			"s": roundi(p.current_s), "percent": roundi(100.0 * p.current_s / maxf(track.total_length, 1.0)), "lat": snappedf(p.lane_lat, 0.1), "lap": p.lap,
			"time": snappedf(p.race_time, 0.01), "speed": snappedf(p.speed, 0.1), "heading": roundi(rad_to_deg(p.heading)), "pos": "%.0f/%.0f/%.0f" % [p.global_position.x, p.global_position.y, p.global_position.z],
			"champ": champ_times.size() if champ_active else -1,
		})
	var vp: Vector2i = get_window().size
	c.merge({ "weather": weather, "tod": time_of_day, "fps": roundi(Engine.get_frames_per_second()), "gfx": GraphicsSettings.label(), "window": "%dx%d" % [vp.x, vp.y], "touch": touch_controls != null and touch_controls.force_enabled })
	c["build"] = str(JavaScriptBridge.eval("localStorage.getItem('bauhaus_gp_version')||''", true)) if OS.has_feature("web") else "desktop"
	return c

## Everything is open while the dev mode is on. Afterwards only what has been bought.
func _set_dev_mode(on: bool) -> void:
	Career.all_open = on
	if not on:
		CarParts.strip_unpaid(save)
		if not Career.is_open("car_" + _car_id(), save):
			var left: int = Career.favourite(_car_class(), save)
			_on_car_selected(left if left >= 0 else 1)
	_find_secrets()
	sound.jukebox.set_open(Career.open_tunes(save))
	hud.set_career(save)
	hud.show_code_result("DEV-MODUS AN. Alles ist frei, deine Zeiten werden mitgeschrieben. Knopf FEEDBACK oder F8: Notizen. F9: alles als Textdatei." if on else "DEV-MODUS AUS. Notizen und Fahrten bleiben gespeichert.", true)

## For the dev mode: every finish with the goals it was measured against.
func _log_run(total_time: float, medal: int, place: int = 0) -> void:
	_share_run(total_time, place)
	if not feedback.enabled:
		return
	var run := { "kind": KINDS[mode], "track": track_id, "name": _current_spec()["name"], "car": _car_id(), "class": _car_class(), "time": snappedf(total_time, 0.01), "medal": medal,
		"place": place, "stage": champ_times.size() + 1 if champ_active else 0, "goals": [] if place > 0 else RallyProgress.targets(track_id, _car_class()),
		"splits": player_car.checkpoint_splits.map(func(t: float) -> float: return snappedf(t, 0.01)), "assist": DriveAssist.is_enabled() }
	run.merge(_feedback_context()) # weather, device, build; what is in there already stays
	feedback.add_run(run)

## Ponies run for fun, their times would only blur the picture.
func _share_run(total_time: float, place: int) -> void:
	if _for_fun():
		return
	var version: String = str(JavaScriptBridge.eval("localStorage.getItem('bauhaus_gp_version')||''", true)) if OS.has_feature("web") else "app"
	run_share.add_run({ "kind": KINDS[mode], "track": track_id, "class": _car_class(), "car": _car_id(), "time": snappedf(total_time, 0.01),
		"splits": player_car.checkpoint_splits.map(func(t: float) -> float: return snappedf(t, 0.01)), "stage": champ_times.size() + 1 if champ_active else 0, "place": place,
		"assist": DriveAssist.is_enabled(), "touch": touch_controls != null and touch_controls.force_enabled, "version": version })
	if run_share.should_ask():
		get_tree().create_timer(1.6).timeout.connect(_ask_to_share)

func _ask_to_share() -> void:
	if state == GameState.FINISHED and hud.page_name() == "Ergebnis" and not hud.car_reveal.is_on() and run_share.should_ask():
		run_share.was_asked()
		hud.open_share()

## Best times from before the fresh start. The ghost of that run knows the car.
func _old_times_text() -> String:
	var out := ""
	for t: Dictionary in TrackCatalog.of_kind("rally", "") + TrackCatalog.of_kind("hill", ""):
		var key: String = SaveGame.time_key(t["id"])
		if not save.old_times.has(key):
			continue
		var was: float = save.old_times[key]
		out += "%s (%s)  %.2f s" % [t["name"], t["id"], was]
		var g := GhostRecorder.new(GhostRecorder.old_path_of(t, key))
		g.load_best()
		if g.best_car >= 0 and absf(g.best_time - was) < 0.02:
			var cls: String = CarCatalogScript.get_car_resource(g.best_car).tier
			out += "  %s, Klasse %s  ·  Gold heute %.1f s" % [CarCatalogScript.get_car_resource(g.best_car).id, cls, float(RallyProgress.targets(t["id"], cls)[2])]
		out += "\n"
	return "" if out == "" else "\nALTE BESTZEITEN VOR DEM ZURÜCKSETZEN\n" + out

func _on_code_entered(code: String) -> void:
	if code.strip_edges().to_upper() == "DEV":
		sound.play_click()
		_set_dev_mode(feedback.toggle())
		return
	var secret := Career.secret_of(code)
	if secret.is_empty():
		sound.play_back()
		hud.show_code_result("Dieser Code passt nicht.", false)
	elif Career.is_open("car_" + str(secret["cars"][0]), save):
		sound.play_click()
		hud.show_code_result(secret["old"], true)
	else:
		for id: String in secret["cars"]:
			save.unlocked.append("car_" + id)
		save.store()
		_find_secrets()
		_on_car_selected(CarCatalogScript.index_of(secret["cars"][0]))
		hud.set_career(save)
		hud.show_code_result(secret["new"], true)
		var found: Array[int] = []
		found.assign((secret["cars"] as Array).map(func(id: String) -> int: return CarCatalogScript.index_of(id)))
		hud.car_reveal.play(found)

func _on_workshop_event(kind: String) -> void:
	match kind:
		"buy": sound.play_result("unlock")
		"fit": sound.play_lap()
		"poor": sound.play_back()
		_: sound.play_click()

func _on_workshop_closed(car_idx: int, changed: bool) -> void:
	sound.play_back()
	if changed:
		_on_car_selected(car_idx) # new car in the picture behind the menu, new ghost
	_sync_menu_track()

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
	daily_active = diff_idx == DAILY
	if not daily_active:
		selected_endurance_diff = diff_idx
	sound.play_click()
	_sync_menu_track()

func _save_endurance_best(dist_m: float, cps: int) -> bool:
	if _for_fun():
		return false
	if daily_active:
		return save.add_daily(today(), roundf(dist_m), snappedf(endurance_time_left, 0.1))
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
	menu_index[mode] = posmod(idx, _menu_tracks().size() + int(_has_champ()))
	sound.play_click()
	_sync_menu_track()

func _on_biome_selected(idx: int) -> void:
	if idx != menu_biome:
		menu_index[GameMode.RALLY] = 0 # a country begins with its first stage
	menu_biome = idx
	sound.play_click()
	_sync_menu_track()

## Tracks that can be chosen in the current menu page.
func _menu_tracks() -> Array[Dictionary]:
	return TrackCatalog.of_kind(KINDS[mode], TrackCatalog.BIOMES[menu_biome] if mode == GameMode.RALLY else "")

## Modes whose stages can be driven in a row for a total time.
func _has_champ() -> bool:
	return mode == GameMode.RALLY or mode == GameMode.DESERT or mode == GameMode.CITY

## Name of that championship in the saved results and for its targets: the land in Rallye, otherwise the mode.
func _champ_key() -> String:
	return TrackCatalog.BIOMES[menu_biome] if mode == GameMode.RALLY else KINDS[mode]

func _is_champ_selected() -> bool:
	return _has_champ() and menu_index[mode] >= _menu_tracks().size()

func _car_class() -> String:
	return CarCatalogScript.get_car_resource(selected_car_index).tier

## Fills the menu card for the chosen track and shows its conditions in the background.
func _sync_menu_track(new_track: bool = true) -> void:
	hud.set_career(save)
	var champ_key: String = _champ_key()
	if mode == GameMode.ENDURANCE:
		_sync_active_endurance_best()
		var spec := _current_spec()
		var record := "REKORD %d m" % int(roundf(best_endurance_distance))
		if daily_active:
			var has_run: bool = str(save.daily.get("date", "")) == today()
			record = "HEUTE NOCH NICHT GEFAHREN" if not has_run else "HEUTE %d m" % int(save.daily["metres"])
			if has_run and float(save.daily["rest"]) > 0.0:
				record = "HEUTE GESCHAFFT · %.1f s REST" % float(save.daily["rest"])
		hud.show_random_options(DAILY if daily_active else selected_endurance_diff, record, _german_date() + " · " + ScenarioCatalog.get_by_id(spec["biome"]).display_name + " · für alle dieselbe Strecke" if daily_active else "", save.medal(_medal_key()))
	else:
		var list := _menu_tracks()
		var is_champ := _is_champ_selected()
		var spec: Dictionary = list[mini(menu_index[mode], list.size() - 1)]
		if is_champ:
			spec = list[0]
		track_id = spec["id"]
		var card := {
			"index": menu_index[mode], "count": list.size(), "champ": is_champ, "name": spec["name"], "desc": spec["desc"],
			"badge": spec["difficulty"], "col": TrackCatalog.DIFF_COLORS[spec["difficulty"]],
		}
		if is_champ:
			card.merge({ "name": "Meisterschaft", "desc": "Gesamtzeit zählt · %d Neustarts · Schäden bleiben" % RallyProgress.CHAMP_RESTARTS, "badge": "ALLE %d" % list.size(), "col": BauhausPalette.RED }, true)
		if mode == GameMode.CROSS:
			var place: int = save.place(track_id)
			card["desc"] = "%s · %s · %d Runden" % [ScenarioCatalog.get_by_id(spec["biome"]).display_name, spec["desc"], int(spec["laps"])]
			card["record"] = "BESTER PLATZ %d." % place if place > 0 else ""
			card["goals"] = ["Platz 3", "Platz 2", "Platz 1"]
			card["medal"] = save.car_medal(_car_id(), _medal_key())
		else:
			var best: float = save.champ(champ_key) if is_champ else save.time(track_id)
			var goals: Array = RallyProgress.champ_targets(champ_key, _car_class()) if is_champ else RallyProgress.targets(track_id, _car_class())
			if mode == GameMode.HILL:
				card["desc"] = "%s · %s" % [ScenarioCatalog.get_by_id(spec["biome"]).display_name, spec["desc"]]
			card["record"] = "ZIELE KLASSE %s  ·  BEST " % _car_class() + hud.format_time(best)
			card["goals"] = goals.map(func(g: float) -> String: return hud.format_time(g))
			card["medal"] = save.car_medal(_car_id(), "champ_" + champ_key if is_champ else _medal_key())
		hud.show_track_card(card)
	var keys: Array[String] = []
	var texts: Array[String] = []
	if mode == GameMode.ENDURANCE:
		for i in range(DAILY):
			keys.append("random_%d" % i)
			texts.append(str(i + 1))
		keys.append(SaveGame.DAILY_KEY + today())
		texts.append("T")
	else:
		for t: Dictionary in _menu_tracks():
			keys.append(SaveGame.medal_key(t["id"]))
			texts.append(str(texts.size() + 1))
		if _has_champ():
			keys.append("champ_" + champ_key)
			texts.append("M")
	var random_pick: int = DAILY if daily_active else selected_endurance_diff
	var chosen: int = random_pick if mode == GameMode.ENDURANCE else menu_index[mode]
	_show_medals(keys, texts, mini(chosen, keys.size() - 1))
	hud.set_biome(menu_biome)
	if not new_track:
		return
	_apply_track_conditions()
	_sync_menu_scenario_ui()

func _car_id() -> String:
	return CarCatalogScript.get_car_resource(selected_car_index).id

## Medals from before they were kept per car: the ghost of a stage knows who drove the best time.
func _recover_car_medals() -> void:
	if not save.car_medals.is_empty():
		return
	for t: Dictionary in TrackCatalog.of_kind("rally", "") + TrackCatalog.of_kind("hill", ""):
		var key: String = SaveGame.medal_key(t["id"])
		if save.medal(key) == RallyProgress.NONE:
			continue
		# The ghost file of that time: many courses and their file names have changed since
		var g := GhostRecorder.new(GhostRecorder.old_path_of(t, key))
		g.load_best()
		if g.best_car >= 0:
			save.set_car_medal(CarCatalogScript.get_car_resource(g.best_car).id, key, save.medal(key))

## Medal overview for the menu: all tracks of the page, and all cars on the chosen one.
func _show_medals(keys: Array[String], texts: Array[String], chosen: int) -> void:
	var tracks: Array[Dictionary] = []
	var list: Array[Dictionary] = []
	if mode != GameMode.ENDURANCE:
		list = _menu_tracks()
	for i in range(keys.size()):
		var item := { "text": texts[i], "medal": save.medal(keys[i]), "dim": false, "name": "Meisterschaft", "badge": "ALLE %d" % list.size(), "col": BauhausPalette.RED }
		if mode == GameMode.ENDURANCE:
			item.merge({ "name": "Tagesstrecke", "badge": "FÜR ALLE GLEICH", "col": Color("#4A85B5") } if i == DAILY else { "name": str(TrackBuilder.ENDURANCE_DIFFICULTIES[i]["label"]).capitalize(), "badge": "ZUFALL", "col": TrackBuilder.ENDURANCE_DIFFICULTIES[i]["col"] }, true)
		elif i < list.size():
			item.merge({ "name": list[i]["name"], "badge": list[i]["difficulty"], "col": TrackCatalog.DIFF_COLORS[list[i]["difficulty"]] }, true)
		tracks.append(item)
	var classes: Dictionary = {}
	for i in CarCatalogScript.listed():
		var cls: String = CarCatalogScript.class_of(i)
		classes[cls] = maxi(int(classes.get(cls, 0)), save.car_medal(CarCatalogScript.get_car_resource(i).id, keys[chosen]))
	hud.show_medals(tracks, chosen, classes, save.car_medal(_car_id(), keys[chosen]))

## Under this key the medals of the current track are paid.
func _medal_key() -> String:
	if mode != GameMode.ENDURANCE:
		return SaveGame.medal_key(track_id)
	return SaveGame.DAILY_KEY + today() if daily_active else "random_%d" % selected_endurance_diff

func _german_date() -> String:
	var d: Dictionary = Time.get_date_dict_from_system()
	return "%02d.%02d.%d" % [d["day"], d["month"], d["year"]]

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
		hud.set_conditions_ui(weather, time_of_day == "night")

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

func _replace_track(id: String, kind: String) -> void:
	_built_id = id
	if track != null:
		remove_child(track)
		track.queue_free()
	track = DuneTrack.new() if kind == "desert" else (CityTrack.new() if kind == "city" else TrackBuilder.new())
	add_child(track)
	move_child(track, 0)

## Restarts on the same track skip the whole rebuild.
func _rebuild_track(spec: Dictionary) -> void:
	if str(spec["id"]) == _built_id:
		track.apply_scenario_look(active_scenario)
		return
	_replace_track(spec["id"], spec["kind"])
	track.build(spec, active_scenario)

func _rebuild_track_async(spec: Dictionary, title_txt: String) -> void:
	if str(spec["id"]) == _built_id:
		track.apply_scenario_look(active_scenario)
		return
	_is_loading = true
	hud.show_loading(title_txt, "Strecke wird vorbereitet…")
	if not testing and not save.seen_lands.has(str(spec["biome"])):
		hud.cards.warm_up(str(spec["biome"]))
	await get_tree().process_frame
	_clear_cars() # they still point to the old track
	_replace_track(spec["id"], spec["kind"])
	track.build_begin(spec, active_scenario)
	for step_i in range(8):
		var st_info: Dictionary = track.build_step(step_i)
		hud.update_loading(float(st_info["progress"]), str(st_info["label"]))
		await get_tree().process_frame
	hud.update_loading(1.0, "Licht und Effekte…")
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

## Long streaks of sand racing across the road
func _setup_sand_particles() -> void:
	var p := CPUParticles3D.new()
	p.amount = 90 if is_lite_platform else 220
	p.lifetime = 1.5
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(50.0, 5.0, 44.0)
	p.direction = Vector3(1.0, 0.04, 0.22)
	p.spread = 5.0
	p.initial_velocity_min = 34.0
	p.initial_velocity_max = 52.0
	p.gravity = Vector3.ZERO
	p.particle_flag_align_y = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 2.6, 0.07)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.86, 0.58, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = mat
	p.mesh = bm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	sand_particles = p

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

func apply_scenario(scn: ScenarioTuning) -> void:
	if scn == null:
		return
	active_scenario = scn
	time_of_day = scn.time_of_day
	weather = scn.default_weather

## Biome, time of day & weather of the chosen track. Changes made in the menu survive until another track is chosen.
func _apply_track_conditions(force: bool = false) -> void:
	var spec := _current_spec()
	if str(spec["id"]) != _conditions_id or force:
		_conditions_id = spec["id"]
		apply_scenario(ScenarioCatalog.get_by_id(spec["biome"]))
		time_of_day = str(spec.get("time", time_of_day))
		weather = str(spec.get("weather", weather))
		if mode == GameMode.ENDURANCE and daily_active:
			weather = active_scenario.allowed_weathers[hash(today() + "wetter") % active_scenario.allowed_weathers.size()]
	_apply_atmosphere()
	if state == GameState.MENU and track != null and not _is_loading:
		track.apply_scenario_look(active_scenario) # menu background shows the chosen biome right away

## In the menu only the lamps glow: things lit by a spot light need shaders of their own, and Windows browsers take
## seconds to build them. Before the first race at night that happens behind the loading screen, see _begin_session_async().
func _sync_headlights() -> void:
	var hl_on: bool = (time_of_day == "night")
	for c in cars:
		if c != null and is_instance_valid(c):
			c.set_headlights_enabled(hl_on, state != GameState.MENU)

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
			world_env.fog_density = 0.0088
			world_env.fog_light_color = world_env.fog_light_color.lightened(0.0 if time_of_day == "night" else 0.25)
			world_env.fog_aerial_perspective = 0.48 if not is_lite_platform else 0.28
		"rain":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0032
			key_sun.light_energy *= 0.72
		"storm":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0044
			key_sun.light_energy *= 0.54
		"sand":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0088
			world_env.fog_light_color = Color("#D9A25E")
			world_env.fog_aerial_perspective = 0.30
			sky_mat.sky_horizon_color = Color("#D0A066")
			key_sun.light_energy *= 0.66
		"snow":
			world_env.fog_enabled = true
			world_env.fog_density = 0.0034
		_: # "clear"
			world_env.fog_enabled = true
			world_env.fog_density = active_scenario.fog_density if active_scenario != null else 0.0014
			world_env.fog_aerial_perspective = 0.35 if not is_lite_platform else 0.18

	rain_particles.emitting = weather == "rain" or weather == "storm"
	snow_particles.emitting = weather == "snow"
	sand_particles.emitting = weather == "sand"
	_base_sun_energy = key_sun.light_energy
	_scene_ambient = world_env.ambient_light_energy
	if time_of_day != "night": # the low sun throws long shadows over the road: what lies in them stays readable
		var fill: float = DAY_FILL.get(active_scenario.id if active_scenario != null else "", 0.15 if time_of_day == "day" else 0.34)
		world_env.ambient_light_color = world_env.ambient_light_color.lerp(Color.WHITE, 0.25)
		world_env.ambient_light_energy = maxf(world_env.ambient_light_energy, fill / world_env.ambient_light_color.srgb_to_linear().get_luminance())
	key_sun.shadow_opacity = minf(float(GraphicsSettings.get_profile().get("shadow_opacity", 0.88)), 0.88 if time_of_day == "night" else DAY_SHADOW)
	_base_ambient_energy = world_env.ambient_light_energy
	_sync_headlights()
	_sync_puddle_sky()

## The sky meets the sand in haze, there is no dark band between them.
func _light_desert() -> void:
	var haze: Color = sky_mat.sky_horizon_color.lerp(world_env.fog_light_color, 0.35)
	sky_mat.ground_horizon_color = haze
	sky_mat.ground_bottom_color = haze

## The low camera looks past the edge of the mountain and the slopes cast long shadows:
## haze instead of a dark void behind it, and a higher sun with softer shadows on the road.
func _light_mountain() -> void:
	var night: bool = time_of_day == "night"
	var haze: Color = sky_mat.sky_horizon_color.lerp(world_env.fog_light_color, 0.35)
	sky_mat.ground_horizon_color = haze
	sky_mat.ground_bottom_color = haze.darkened(0.30)
	key_sun.rotation_degrees.x = minf(key_sun.rotation_degrees.x, -44.0)
	if track != null and track.mountain_view != null:
		var sun: Color = Color("#3A4A6A") if night else Color.WHITE.lerp(key_sun.light_color, 0.5)
		track.mountain_view.set_light(haze, sun, key_sun.basis.z, world_env.fog_density)
	if not night:
		world_env.ambient_light_energy = maxf(world_env.ambient_light_energy, _scene_ambient * 2.2)
		_base_ambient_energy = world_env.ambient_light_energy

func _sync_puddle_sky() -> void:
	if track != null and sky_mat != null:
		track.set_sky_look(sky_mat.sky_top_color, sky_mat.sky_horizon_color, 1.0 if weather == "rain" or weather == "storm" else 0.0)
		track.set_night(time_of_day == "night")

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

func dev_start_track(id: String) -> void:
	track_id = id
	mode = KINDS.find(str(TrackCatalog.by_id(id)["kind"])) as GameMode
	champ_active = false
	_apply_track_conditions(true)
	_rebuild_track(_current_spec())
	_begin_session_after_track()
	_reveal_t = -1.0
	hud.set_reveal(false)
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
		hud.show_hud(not _is_circuit(), _laps())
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

	if _for_fun():
		return
	var g := _active_ghost()
	var spec: Dictionary = CarCatalogScript.get_car(g.best_car if g != null and g.best_car >= 0 else selected_car_index)
	var body := CarModel.create_ghost(spec, save.build(str(spec["id"])))
	if body != null:
		ghost_body_node.add_child(body)

func _randomize_ai_cars() -> void:
	var pool := CarCatalogScript.rival_pool(selected_car_index)
	pool.shuffle()
	ai_car_indices.clear()
	for i in range(3):
		ai_car_indices.append(pool[i % pool.size()])
		_dress_rival(i)

## Two rivals in the same model should not look like twins.
func _dress_rival(slot: int) -> void:
	var id: String = CarCatalogScript.get_car_resource(ai_car_indices[slot]).id
	for _try in range(8):
		ai_builds[slot] = CarParts.random_build(id)
		var paint: String = str(ai_builds[slot].get("paint", ""))
		var taken: bool = paint == str(save.build(id).get("paint", "")) and ai_car_indices[slot] == selected_car_index
		for o in range(slot):
			taken = taken or (ai_car_indices[o] == ai_car_indices[slot] and str(ai_builds[o].get("paint", "")) == paint)
		if not taken:
			return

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
	var pool := CarCatalogScript.rival_pool(selected_car_index)
	ai_car_indices[slot] = pool[(pool.find(ai_car_indices[slot]) + 1) % pool.size()]
	_dress_rival(slot)
	sound.play_click()
	if hud:
		hud.set_ai_cars(ai_car_indices)
	if state == GameState.MENU:
		_spawn_cars(true)

## The vehicles of the Wüstentour only drive there, and no others do.
func _fit_car() -> void:
	var is_desert: bool = mode == GameMode.DESERT
	if (CarCatalogScript.class_of(selected_car_index) == CarCatalogScript.DESERT) == is_desert:
		return
	var idx: int = Career.favourite(CarCatalogScript.DESERT if is_desert else save.last_class, save)
	_on_car_selected(idx if idx >= 0 else (CarCatalogScript.in_class(CarCatalogScript.DESERT)[0] if is_desert else 1))

func _on_car_selected(idx: int) -> void:
	if (CarCatalogScript.class_of(idx) == CarCatalogScript.DESERT) != (mode == GameMode.DESERT):
		save.choose_car(CarCatalogScript.class_of(idx), CarCatalogScript.get_car_resource(idx).id) # for the next time in the other mode
		sound.play_click()
		return
	selected_car_index = idx if CarCatalogScript.is_listed(idx) else 1
	if Career.is_open("car_" + _car_id(), save):
		save.choose_car(CarCatalogScript.class_of(selected_car_index), _car_id())
	if not CarCatalogScript.rival_pool(selected_car_index).has(ai_car_indices[0]):
		_randomize_ai_cars() # rivals come from the same class
		hud.set_ai_cars(ai_car_indices)
	sound.play_click()
	hud.set_selected_car(selected_car_index)
	_build_ghost_visual()
	if state == GameState.MENU:
		_spawn_cars(true)
		_sync_menu_track(false) # target times depend on the class

func _clear_cars() -> void:
	for c in cars:
		c.queue_free()
	cars.clear()
	player_car = null
	skidmarks.clear_all()
	ghost_visual.visible = false

func _spawn_cars(attract: bool) -> void:
	_clear_cars()
	var solo: bool = not attract and not _is_circuit()
	var count := 1 if solo else 4
	for i in range(count):
		var c := CarController.new()
		var is_p := (not attract and i == 0)
		var is_ai := (attract or i > 0)
		var spec: Dictionary = CarCatalogScript.get_car(selected_car_index) if i == 0 else CarCatalogScript.get_car_in_class_of(ai_car_indices[i - 1], selected_car_index)
		spec["build"] = save.build(str(spec["id"])) if i == 0 else ai_builds[i - 1]
		if i > 0 and not CarParts.can_rebuild(str(spec["id"])):
			spec["build"] = {}
			spec["body"] = BauhausPalette.RACER_CONFIGS[i]["body"]
			spec["accent"] = BauhausPalette.RACER_CONFIGS[i]["accent"]
		add_child(c)
		c.show_marker = _is_circuit()
		c.setup(i, track, skidmarks, is_p, is_ai, int(track.spec.get("laps", 1)), spec)
		c.ai_joker_lap = [1 if c.pony == "" else 2, 2, 1, 3][i] if not attract else 999
		c.controls_enabled = attract
		if is_p:
			player_car = c
			if champ_active:
				c.damage = champ_damage.copy()
				c.wear.restore(champ_dents)
			c.boosted.connect(_on_player_boosted)
			c.jumped.connect(_on_player_jumped)
			c.hoofbeat.connect(_on_hoofbeat)
			c.landed.connect(_on_player_landed)
			c.backfired.connect(func(_car: CarController, strength: float): sound.play_backfire(strength))
			c.drift_tier_reached.connect(_on_player_drift_tier)
			c.lap_completed.connect(_on_player_lap)
			c.finished_race.connect(_on_player_finished)
			c.crashed.connect(_on_player_crashed)
			c.respawned.connect(_on_player_respawned)
			c.joker_taken.connect(_on_player_joker)
			c.checkpoint_passed.connect(_on_player_checkpoint)
			c.water_splashed.connect(_on_player_splashed)
			c.water_entered.connect(_on_player_water_entered)
			c.water_exited.connect(_on_player_water_exited)
			sound.set_engine(c.car_id)
		elif not attract:
			c.finished_race.connect(_on_ai_finished)
			c.ai_mistake.connect(_on_ai_mistake)
		cars.append(c)
	track.cars = cars
	if count > 1:
		for c in cars:
			c.rivals = cars.duplicate()
	_sync_headlights()
	if attract and not _lamps_warm: # lamps and beams of the night, so that the switch in the menu does not stutter
		_warm_lamps(false)

func _warm_lamps(one_by_one: bool) -> void:
	_lamps_warm = true
	Prewarm.run(self, [cars[0]._headlights_root], [camera.global_position - camera.global_basis.z * 30.0], one_by_one)

func _enter_attract_menu() -> void:
	state = GameState.MENU
	sound.stop_loops()
	if touch_controls:
		touch_controls.set_active_allowed(false)
	_rebuild_track(_menu_spec())
	_spawn_cars(true)
	hud.set_selected_car(selected_car_index)
	hud.set_ai_cars(ai_car_indices)
	_sync_menu_track()
	hud.show_menu()

func _enter_attract_menu_async() -> void:
	if _is_loading:
		return
	state = GameState.MENU
	sound.stop_loops()
	if touch_controls:
		touch_controls.set_active_allowed(false)
	await _rebuild_track_async(_menu_spec(), "HAUPTMENÜ")
	_randomize_ai_cars() # new rivals after every race
	_spawn_cars(true)
	hud.set_selected_car(selected_car_index)
	hud.set_ai_cars(ai_car_indices)
	_sync_menu_track()
	hud.show_menu()

func _start_mode() -> void:
	if _is_loading:
		return
	sound.play_start()
	sound.jukebox.preview = ""
	sound.jukebox.pick()
	champ_active = _is_champ_selected()
	_reset_champ()
	if champ_active:
		_apply_track_conditions(true)
	if mode == GameMode.ENDURANCE:
		active_endurance_seed = randi_range(1000, 9999)
		_sync_active_endurance_best()
	_begin_session_async()

## Championship: "again" on the result screen means next stage (or a new championship after the last one),
## a running stage can only be restarted a few times in the whole championship.
func _restart_current() -> void:
	if _is_loading:
		return
	if testing:
		if state == GameState.PAUSED:
			_toggle_pause()
		_enter_test_area(TestGround.START)
		return
	var on_the_way: bool = champ_active and state != GameState.FINISHED and player_car != null and player_car.race_time > 0.0
	if on_the_way and champ_restarts <= 0:
		sound.play_back()
		return
	sound.play_start()
	if champ_active:
		if state == GameState.FINISHED:
			if champ_times.size() >= _menu_tracks().size():
				_reset_champ()
			elif champ_damage.needs_service():
				_open_service()
				return
			else:
				champ_damage.repair([] as Array[int])
			track_id = _menu_tracks()[champ_times.size()]["id"]
			sound.jukebox.pick()
			_apply_track_conditions(true) # same conditions for everyone
		elif on_the_way:
			champ_restarts -= 1
	_begin_session_async()

func _reset_champ() -> void:
	champ_times.clear()
	champ_restarts = RallyProgress.CHAMP_RESTARTS
	champ_damage = CarDamage.new()
	champ_dents.clear()
	champ_repairs = 0.0

func _open_service() -> void:
	var n: int = champ_times.size()
	var stages := _menu_tracks()
	hud.service_page.open(champ_damage, _champ_total(), RallyProgress.champ_targets(_champ_key(), _car_class(), n), str(stages[n]["name"]), stages.size() - n)

func _on_service_done(chosen: Array[int]) -> void:
	for i: int in chosen:
		champ_repairs += champ_damage.cost(i)
	champ_damage.repair(chosen)
	if not champ_damage.needs_service():
		champ_dents.clear()
	_restart_current()

## What comes after the track just driven: the next one of the list, after the last stage of a country the first one
## of the next open country. Empty when there is nothing left or a championship is running.
func _next_choice() -> Dictionary:
	if champ_active or mode == GameMode.ENDURANCE:
		return {}
	if menu_index[mode] + 1 < _menu_tracks().size():
		return { "biome": menu_biome, "index": menu_index[mode] + 1 }
	if mode == GameMode.RALLY:
		for b in range(menu_biome + 1, TrackCatalog.BIOMES.size()):
			if Career.is_open("biome_" + TrackCatalog.BIOMES[b], save):
				return { "biome": b, "index": 0 }
	return {}

func _choose_next() -> bool:
	var next := _next_choice()
	if next.is_empty():
		return false
	menu_biome = next["biome"]
	menu_index[mode] = next["index"]
	return true

func _start_next() -> void:
	if _is_loading or state != GameState.FINISHED or not _choose_next():
		return
	_sync_menu_track()
	_start_mode()

func _return_to_menu() -> void:
	if _is_loading:
		return
	sound.play_back()
	if state == GameState.FINISHED:
		_choose_next() # mostly the next stage is what one wants to drive now
	champ_active = false
	get_tree().paused = false
	if testing:
		var driven: int = selected_car_index
		testing = false
		mode = _test_back[0]
		selected_car_index = _test_back[1]
		_build_ghost_visual()
		await _enter_attract_menu_async()
		hud.open_workshop(driven)
		return
	_enter_attract_menu_async()

## --- Test track ---

func _start_test_drive(car_idx: int) -> void:
	if _is_loading:
		return
	sound.play_start()
	sound.jukebox.preview = ""
	sound.jukebox.pick()
	# A car of one's own stays chosen afterwards, a locked one is only lent
	if car_idx != selected_car_index and Career.is_open("car_" + CarCatalogScript.get_car_resource(car_idx).id, save):
		_on_car_selected(car_idx)
	_test_back = [mode, selected_car_index]
	testing = true
	mode = GameMode.RALLY
	champ_active = false
	selected_car_index = car_idx
	await _begin_session_async()
	_waiting_for_start_press = false
	_launch_evaluated = true
	_reveal_t = -1.0
	state = GameState.RACING
	hud.hide_countdown()
	_enter_test_area(TestGround.START)

func _enter_test_area(area: int) -> void:
	_test_area = area
	_test_lane = 0
	_test_top = 0
	player_car.teleport_to_s(TestGround.span(area, track).x + (5.5 if area == TestGround.START else 2.0))
	player_car.race_time = 0.0
	skidmarks.clear_all()
	_cam_zoom_smooth = 0.0
	_rally_cam_target = player_car.global_position
	_cam_yaw = _cam_yaw_target(_is_portrait())
	camera.position = _rally_cam_target + Vector3(0.0, cam_height_override, cam_dist_override).rotated(Vector3.UP, _cam_yaw)
	camera.reset_physics_interpolation()
	sound.play_respawn()
	hud.show_banner("WÄHLE EINE SPUR" if area == TestGround.START else TestGround.AREAS[area]["name"], BauhausPalette.YELLOW, 1.6)

## The lanes of the start square lead into the areas, both ends of an area lead back.
func _update_test_drive() -> void:
	var s: float = player_car.current_s
	_test_top = maxi(_test_top, player_car.get_speed_kmh())
	hud.update_test(TestGround.AREAS[_test_area]["name"], _test_top)
	hud.update_pacenote({ "active": false })
	var span := TestGround.span(_test_area, track)
	if _test_area == TestGround.START:
		var lane: int = TestGround.area_at(player_car.lane_lat)
		if s >= TestGround.GATE_AT:
			_enter_test_area(lane)
		elif s > 48.0 and lane != _test_lane:
			_test_lane = lane
			hud.show_banner(TestGround.AREAS[lane]["name"], TestGround.COLORS[lane - 1], 1.2)
	elif s > span.y - 12.0 or s < span.x - 25.0:
		_enter_test_area(TestGround.START)

func _on_menu_mode_opened(for_mode: int) -> void:
	sound.play_click()
	mode = for_mode as GameMode
	_fit_car()
	_sync_menu_track()

func _begin_session_async() -> void:
	get_tree().paused = false
	if is_instance_valid(_soft_start):
		_soft_start.finish()
	_apply_track_conditions()
	var spec := _current_spec()
	active_endurance_seed = int(spec.get("seed", active_endurance_seed))
	var title: String = str(spec["name"]).to_upper()
	if daily_active and mode == GameMode.ENDURANCE:
		title = "TAGESSTRECKE · " + _german_date()
	elif mode == GameMode.ENDURANCE:
		title = "ZUFALL · %s · #%d" % [TrackBuilder.ENDURANCE_DIFFICULTIES[selected_endurance_diff]["label"], active_endurance_seed]
	if champ_active:
		title = "ETAPPE %d/%d · %s" % [champ_times.size() + 1, _menu_tracks().size(), title]
	_is_warming = false
	await _rebuild_track_async(spec, title)
	_begin_session_after_track()
	if not _is_warming:
		return
	# The first frames take browsers a while, keep the loading screen until they are through
	_is_loading = true
	_start_press_guard = 9.0
	hud.show_loading(title, "Licht und Effekte werden vorbereitet…")
	hud.update_loading(1.0, "Licht und Effekte…")
	for i in range(Prewarm.FRAMES + 2):
		await get_tree().process_frame
	hud.hide_loading()
	_is_loading = false
	_start_press_guard = 0.22

## Draws everything that can show up in the race once, so that no shader has to be built while driving.
func _prewarm() -> void:
	var key := "%s|%d|%s|%s|%s" % [_built_id, selected_car_index, active_scenario, player_car.build, time_of_day == "night"]
	if key == _warm_key:
		return
	_warm_key = key
	_is_warming = true
	var fwd := -player_car.global_basis.z
	var at := player_car.global_position + Vector3.UP * 0.6
	Prewarm.run(self, [self], [at + fwd * 7.0, at - fwd * 5.0])

func _begin_session_after_track() -> void:
	if mode == GameMode.HILL:
		_apply_atmosphere()
		_light_mountain()
	elif track.is_open_field:
		_apply_atmosphere()
		_light_desert()
	_sync_puddle_sky()
	hud.set_menu_label("WERKSTATT" if testing else "MENÜ")
	hud.set_restart_label("ZUM START" if testing else ("ETAPPE NEU  (NOCH %d)" % champ_restarts if champ_restarts > 0 else "KEIN NEUSTART MEHR") if champ_active else "NEUSTART", not champ_active or champ_restarts > 0)
	if mode == GameMode.ENDURANCE:
		endurance_times = track.compute_endurance_times(CarCatalogScript.get_car_resource(selected_car_index))
		endurance_time_left = endurance_times[0]
	track.update_checkpoint_visuals(0)
	track.reset_knockables()
	co_pilot = CoPilot.new()
	_spawn_cars(false)
	_build_ghost_visual()
	_cam_zoom_smooth = 0.0
	_rally_cam_target = player_car.global_position
	_cam_yaw = _cam_yaw_target(_is_portrait())
	camera.position = _rally_cam_target + Vector3(0.0, 44.0, 48.0).rotated(Vector3.UP, _cam_yaw)
	camera.look_at(_rally_cam_target, Vector3.UP)
	camera.v_offset = 0.0
	camera.reset_physics_interpolation()
	_prewarm()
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
	_sync_headlights() # the cars were made while the menu was still on: now with light on the road
	var spec_p: Dictionary = CarCatalogScript.get_car(selected_car_index)
	_launch_sweet_min = float(spec_p.get("sweet_min", 0.66))
	_launch_sweet_max = float(spec_p.get("sweet_max", 0.85))
	hud.set_launch_rpm_style(str(spec_p.get("gauge_style", "analog_italy")))
	hud.show_hud(not _is_circuit(), _laps())
	hud.show_surface(player_car.offtrack_level)
	hud.damage_view.show_damage(player_car.damage)
	hud.set_climb_profile(track.points if mode == GameMode.HILL else [])
	hud.guide.set_track(track)
	hud.show_countdown_lights(0, false, "BEREIT")
	hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "BELIEBIGE TASTE / TIPPEN", BauhausPalette.CREAM)
	if touch_controls:
		touch_controls.set_without_gas(player_car.pony != "")
		touch_controls.set_active_allowed(true)
	for c in cars:
		c.controls_enabled = false
	hints.clear()
	_reveal_t = -1.0
	var land: String = str(track.spec["biome"])
	if not testing and not save.seen_lands.has(land):
		save.seen_lands.append(land)
		save.store()
		_reveal_t = 0.0
		hud.set_reveal(true)
		if touch_controls:
			touch_controls.set_active_allowed(false)
		_reveal_wait = Prewarm.FRAMES + 3
		hud.cards.show_land(land, 0.0)

func _reveal_spot() -> Vector3:
	if _reveal_wait > 0:
		return player_car.global_position
	var far: float = minf(170.0, track.total_length * 0.3)
	return track.sample_at_s(player_car.current_s + far * (1.0 - smoothstep(0.0, 1.0, _reveal_t / (TitleCards.REVEAL_TIME - 0.4))))["pos"]

func _update_reveal(delta: float) -> void:
	if _reveal_wait > 0:
		_reveal_wait -= 1
		if _reveal_wait == 0: # still behind black
			_rally_cam_target = _reveal_spot()
			camera.position += _rally_cam_target - player_car.global_position
			camera.reset_physics_interpolation()
		return
	_reveal_t += delta
	hud.cards.show_land(str(track.spec["biome"]), _reveal_t)
	if _reveal_t < TitleCards.REVEAL_TIME:
		return
	_reveal_t = -1.0
	_start_press_guard = 0.22
	hud.set_reveal(false)
	if touch_controls:
		touch_controls.set_active_allowed(true)

func _toggle_pause() -> void:
	if state == GameState.RACING or state == GameState.COUNTDOWN:
		pre_pause_state = state
		state = GameState.PAUSED
		hud.cards.hide_land() # comes back with the clock of the race
		sound.stop_loops()
		if touch_controls:
			touch_controls.set_active_allowed(false)
		hud.set_paused(true)
		sound.play_back()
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
	if triggered and _reveal_t >= 0.0: # skip the title card
		_reveal_t = maxf(_reveal_t, TitleCards.REVEAL_TIME - 0.45)
		return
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
	var climbed: float = 0.0
	if state != GameState.MENU and mode == GameMode.HILL and player_car != null and track != null:
		climbed = clampf(player_car.ground_y / maxf(track.points[-1].y, 1.0), 0.0, 1.0)
	var quiet := -9.0 if state == GameState.PAUSED else (-5.0 if state == GameState.MENU else 0.0)
	sound.set_ambience(active_scenario.id if active_scenario != null else "sonnenwald", weather, time_of_day == "night", climbed, quiet)
	var crowd: Crowd = track.crowd if track != null else null
	if crowd != null and is_instance_valid(crowd) and (state == GameState.RACING or state == GameState.FINISHED):
		# After the finish they greet once, but do not go on behind the results
		sound.set_crowd(crowd.closeness if state == GameState.RACING else minf(crowd.closeness, 0.5), crowd.arrived, crowd.scared)
		crowd.arrived = false
		crowd.scared = false
	else:
		sound.set_crowd(0.0, false, false)
	if state == GameState.MENU:
		sound.set_music("menu", -9.0 if hud.car_reveal.is_on() else 0.0)
	else:
		var duck := -9.0 if state == GameState.PAUSED else (-5.0 if state == GameState.COUNTDOWN else -2.0)
		sound.set_music("race" if _is_circuit() else "rally", duck)

## Tells the player that a rival close by just overshot a corner.
func _on_ai_mistake(car: CarController) -> void:
	if state == GameState.RACING and player_car != null and car.global_position.distance_to(player_car.global_position) < 40.0:
		hud.show_banner(car.racer_name + " VERBREMST SICH!", BauhausPalette.BLUE, 1.3)

const HORN_RANGE := 24.0 # m, rivals this close may answer
var _answer_t: float = 0.0
var _answer_car: CarController

func _update_horn(delta: float) -> void:
	if state == GameState.MENU:
		return # the workshop plays there
	var driving: bool = player_car != null and not player_car.finished and (state == GameState.RACING or state == GameState.COUNTDOWN)
	if sound.update_horn(driving and Input.is_action_pressed("horn"), player_car.car_id if driving else "", str(player_car.build.get("horn", "")) if driving else "") and _answer_t <= 0.0 and randf() < 0.4:
		_answer_car = null
		for c: CarController in cars:
			if c != player_car and c.global_position.distance_to(player_car.global_position) < HORN_RANGE and (_answer_car == null or randf() < 0.5):
				_answer_car = c
		_answer_t = randf_range(0.5, 1.1)
	if _answer_t > 0.0 and state != GameState.PAUSED:
		_answer_t -= delta
		if _answer_t <= 0.0 and driving and _answer_car != null and is_instance_valid(_answer_car):
			sound.horn_of_rival(_answer_car.car_id, str(_answer_car.build.get("horn", "")), _answer_car.global_position.distance_to(player_car.global_position))

func _process(delta: float) -> void:
	_update_horn(delta)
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
		if _reveal_t >= 0.0:
			_update_reveal(delta)
			sound.update_car_audio(0.0, false, false, false, true)
			return
		if track.is_open_field and player_car != null:
			hud.guide.update(player_car, _cam_yaw)
		if _waiting_for_start_press:
			_start_press_guard = maxf(_start_press_guard - delta, 0.0)
			if player_car != null:
				sound.update_car_audio(0.0, false, false, false, true) # idling
			hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "BELIEBIGE TASTE / TIPPEN", BauhausPalette.CREAM)
			if player_car != null and player_car.pony == "":
				hints.at_line(save)
			return
		countdown_timer -= delta
		# Start RPM mini-game: HOLD forward to rev up, TAP repeatedly to keep needle in Sweet Spot!
		var thr_cd: float = Input.get_action_strength("accelerate")
		if thr_cd > 0.25:
			var push_rate: float = 0.62 if _launch_rpm > _launch_sweet_max else 1.24
			_launch_rpm = minf(_launch_rpm + push_rate * thr_cd * delta, 1.0)
		else:
			_launch_rpm = maxf(_launch_rpm - 0.72 * delta, 0.08)

		if player_car.pony != "":
			_launch_rpm = 0.08
			sound.update_car_audio(0.0, false, false, false, true)
			hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "LÄUFT VON ALLEIN  ·  NUR LENKEN", BauhausPalette.CREAM)
		else:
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
			if mode != GameMode.ENDURANCE:
				feedback.count_start(track_id, _car_id())
				run_share.count_start(track_id)
			_launch_rpm_at_go = _launch_rpm
			_launch_evaluated = false
			_launch_timeout = LAUNCH_TIME
			# Player MUST press forward FRESH on Green to launch!
			_waiting_for_fresh_gas = (thr_cd > 0.30)
			if player_car.pony != "": # off it goes, no starting trick needed
				_waiting_for_fresh_gas = false
				_launch_evaluated = true
				for c in cars:
					c.controls_enabled = true
				hud.show_countdown_lights(3, true, "HOPP!")
				sound.try_horn(player_car.car_id, "")
				get_tree().create_timer(0.80).timeout.connect(hud.fade_out_countdown)
				return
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
		if not testing:
			hints.step(save, player_car, track, delta)
		# Await fresh forward press after GREEN to release player car & score the RPM launch!
		if not _launch_evaluated and player_car != null:
			_launch_timeout -= delta
			var thr_go: float = Input.get_action_strength("accelerate")
			if _waiting_for_fresh_gas:
				# Hold line revving until they release & press forward anew!
				_launch_rpm = maxf(_launch_rpm - 0.38 * delta, 0.08)
				player_car.set_revving_at_line(_launch_rpm, delta)
				hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "LOSLASSEN & NEU GAS!", BauhausPalette.YELLOW)
				if _launch_timeout <= LAUNCH_HELD_GO: # gas simply held: off it goes, only without the boost
					_waiting_for_fresh_gas = false
					_launch_evaluated = true
					player_car.controls_enabled = true
					hud.show_countdown_lights(3, true, "LOS!")
					hud.update_launch_rpm(_launch_rpm, _launch_sweet_min, _launch_sweet_max, "OHNE EXTRA-SCHUB", BauhausPalette.CREAM)
					get_tree().create_timer(0.80).timeout.connect(func():
						if state == GameState.RACING:
							hud.fade_out_countdown()
					)
				elif thr_go < 0.18:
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
					hud.update_launch_rpm(score_rpm, _launch_sweet_min, _launch_sweet_max, "RÄDER DREHEN DURCH!", Color("#FF7566"))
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
				sound.update_car_audio(audio_spd, player_car.drifting or player_car.wheelspin > 0.22, player_car.boost_timer > 0.0, player_car.airborne, true, false, player_car.throttle_now, player_car.offtrack_level, player_car.grade, player_car.steer_inertia)
			hud.update_hud(
				_get_player_rank(),
				cars.size(),
				player_car.lap,
				player_car.total_laps,
				player_car.race_time,
				player_car.best_lap_time,
				player_car.get_speed_kmh(),
				player_car.drift_charge,
				player_car.drift_tier,
				player_car.boost_timer > 0.0,
				player_car.wrong_way,
				false,
				save.time(track_id),
				player_car.offtrack_level,
				not _is_circuit(),
				player_car.next_checkpoint,
				track.checkpoints.size(),
				_medal_goal_text(),
				player_car.grade
			)
			hud.damage_view.show_damage(player_car.damage)
			if mode == GameMode.ENDURANCE:
				if _launch_evaluated:
					endurance_time_left -= delta
					var sec_left := ceili(endurance_time_left)
					if sec_left != _time_tick and sec_left >= 1 and sec_left <= 3:
						sound.play_tick(sec_left)
					_time_tick = sec_left
					if endurance_time_left <= 0.0:
						endurance_time_left = 0.0
						_on_endurance_timeout()
						return
				hud.update_endurance_hud(endurance_time_left, player_car.current_s, float(_random_record()), player_car.next_checkpoint, track.checkpoints.size(), active_endurance_seed)
			if mode == GameMode.HILL:
				hud.update_climb(player_car.current_s / track.total_length, player_car.ground_y - track.points[0].y)
			if testing:
				_update_test_drive()
			elif track.is_open_field:
				hud.guide.update(player_car, _cam_yaw)
			elif _is_circuit():
				var note: Dictionary = _joker_note()
				hud.update_pacenote(note)
				if not sound.is_talking():
					sound.say(co_pilot.joker_call(note, player_car.lap))
			else:
				hud.update_pacenote(track.query_upcoming_pacenote(player_car.current_s, player_car.speed))
				sound.say(co_pilot.next_call(track.pacenotes, player_car.current_s, player_car.speed, sound.is_talking()))
			_update_height_weather()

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
					a.hit_kind = "car"
					b.hit_kind = "car"
					a.apply_impact(-dir * imp, clampf(closing / 16.0, 0.2, 1.2), heavy and a.is_ai, false)
					b.apply_impact( dir * imp, clampf(closing / 16.0, 0.2, 1.2), heavy and b.is_ai, false)
					if a.is_player or b.is_player:
						shake_amount = maxf(shake_amount, clampf(closing * 0.032, 0.12, 0.52))
						Haptics.pulse(closing / 20.0, 0.14)
						sound.play_hit("car", closing / 18.0)

	if _is_circuit() and state == GameState.RACING and player_car != null:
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
	if not GhostRecorder.is_shown():
		ghost_visual.visible = false # still recorded above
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

func _is_portrait() -> bool:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	return vp.y > vp.x * 1.02

## Camera turn for the road ahead. Follows the road instead of the car, drifts would make it wobble.
## Circuits lead back towards the viewer, so there the camera makes the full turn and always stays behind the car.
## Stages from A to B run north: landscape needs no turn, portrait shows little to the sides and turns a bit.
func _cam_yaw_target(portrait: bool) -> float:
	if track.is_open_field: # between the way the car drives and the next gate; close to a gate already the one after it
		var dunes := track as DuneTrack
		var to: Vector3 = dunes.aim_at(player_car.global_position, player_car.next_checkpoint) - player_car.global_position
		return lerp_angle(atan2(-to.x, -to.z), player_car.heading, 0.5)
	var lead: float = 8.0 + player_car.speed * 0.3 if track.is_rally_stage else 2.0 + player_car.speed * 0.22
	var t: Vector3 = track.sample_path(player_car.current_s, lead, player_car.on_joker)["tan"]
	if not track.is_rally_stage or mode == GameMode.HILL or testing: # uphill always means up the screen
		return lerp_angle(atan2(-t.x, -t.z), player_car.heading, 0.35)
	if not portrait:
		return 0.0
	# Beyond a right angle it catches up, so that it ends up behind the car as well
	var ang: float = atan2(-t.x, -t.z)
	if absf(ang) <= PI * 0.5:
		return sin(ang) * portrait_cam_turn
	return signf(ang) * lerpf(portrait_cam_turn, PI, (absf(ang) - PI * 0.5) / (PI * 0.5))

## Mountain weather: fog thins out with height, above the snow line it starts to snow.
func _update_height_weather() -> void:
	if mode != GameMode.HILL:
		return
	var up: float = clampf(player_car.ground_y / maxf(track.points[-1].y, 1.0), 0.0, 1.0)
	if weather == "fog":
		world_env.fog_density = lerpf(0.0155, 0.0022, up)
		if track.mountain_view != null:
			track.mountain_view.set_fog(world_env.fog_density)
	if track.spec.has("snow_line"):
		snow_particles.emitting = weather == "snow" or player_car.ground_y > float(track.spec["snow_line"])

## Reminder before the split as long as the joker lap has not been driven.
func _joker_note() -> Dictionary:
	if player_car.joker_count > 0 or player_car.on_joker:
		return { "active": false }
	var gap: float = track.joker_from - player_car.current_s
	if gap < 0.0 or gap > 90.0:
		return { "active": false }
	var right: bool = track.joker_side > 0.0
	var last: bool = player_car.lap >= player_car.total_laps
	return { "active": true, "kind": "JOKER", "dir": 1 if right else -1, "grade": 1 if last else 5, "label": "JOKER " + ("RECHTS" if right else "LINKS") + ("!" if last else ""), "dist": int(gap) }

func _on_player_joker(_car: CarController) -> void:
	if state == GameState.RACING and player_car.joker_count == 1:
		sound.play_checkpoint()
		hud.show_banner("JOKER-RUNDE ERLEDIGT", BauhausPalette.YELLOW, 1.6)

func _relief_zoom() -> float:
	var around := 0.0
	for ds: float in [-90.0, -45.0, 45.0, 90.0]:
		around += (track.sample_path(player_car.current_s, ds, player_car.on_joker and ds > 0.0)["pos"] as Vector3).y * 0.25
	return clampf((player_car.ground_y - around) * 0.018, -0.10, 0.18)

## Best medal that is still possible in the running attempt.
func _champ_total() -> float:
	return champ_times.reduce(func(sum: float, t: float) -> float: return sum + t, champ_repairs)

func _medal_goal_text() -> String:
	if _is_circuit():
		return "JOKER OK" if player_car.joker_count > 0 else "JOKER OFFEN"
	if mode == GameMode.ENDURANCE or testing:
		return ""
	var targets: Array = RallyProgress.targets(track_id, _car_class())
	if champ_active: # the time for this stage that keeps the total on course for the medal
		targets = RallyProgress.champ_targets(_champ_key(), _car_class(), champ_times.size() + 1).map(func(t: float) -> float: return t - _champ_total())
	var m: int = RallyProgress.medal_for(player_car.race_time, targets)
	return "" if m == RallyProgress.NONE else "%s  %s" % [RallyProgress.MEDAL_NAMES[m], hud.format_time(float(targets[m - 1]))]

func _update_camera(delta: float) -> void:
	shake_amount = lerpf(shake_amount, 0.0, clampf(delta * 9.0, 0.0, 1.0))
	var shake := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake_amount

	var is_portrait_view := _is_portrait()
	camera.v_offset = 0.0
	if state != GameState.MENU and player_car != null:
		# Calm, rock-steady scrolling telephoto camera (follows true 3D hill elevation!)
		var car_xyz := Vector3(player_car.global_position.x, player_car.global_position.y, player_car.global_position.z)
		var vel_xz := Vector3(player_car.velocity.x, 0.0, player_car.velocity.z)
		var lead: Vector3 = vel_xz * 0.14
		if lead.length() > 4.5:
			lead = lead.normalized() * 4.5
		var raw_target: Vector3 = car_xyz + lead
		if is_portrait_view:
			raw_target += Vector3(0.0, 0.0, -portrait_cam_lead).rotated(Vector3.UP, _cam_yaw) + Vector3(0.0, 3.0 if mode == GameMode.HILL or track.is_open_field else 0.0, 0.0) # car sits lower, more road above it
		elif mode == GameMode.HILL or track.is_open_field:
			raw_target += Vector3(0.0, 1.0 if mode == GameMode.HILL else 2.5, -7.0).rotated(Vector3.UP, _cam_yaw)
		_rally_cam_target = _rally_cam_target.lerp(raw_target, 1.0 - exp(-5.0 * delta)) if _reveal_t < 0.0 else _reveal_spot() + raw_target - car_xyz

		# Minimal, ultra-smooth speed-based zoom out (no FOV warping!)
		var target_zoom: float = clampf(player_car.speed / maxf(player_car.car_max_speed, 1.0), 0.0, 1.15)
		_cam_zoom_smooth = lerpf(_cam_zoom_smooth, target_zoom, 1.0 - exp(-2.8 * delta))
		# Hilltops open the view, valleys bring the camera closer: makes the heights readable from above
		_cam_relief = lerpf(_cam_relief, _relief_zoom(), 1.0 - exp(-1.6 * delta))
		var zoom_mult: float = 1.0 + _cam_zoom_smooth * cam_zoom_strength + _cam_relief

		var climb: bool = mode == GameMode.HILL
		var wide: bool = track.is_open_field
		_cam_yaw = lerp_angle(_cam_yaw, _cam_yaw_target(is_portrait_view), 1.0 - exp(-(2.2 if wide else 3.4 if climb else (portrait_cam_speed if track.is_rally_stage else 4.6)) * delta))
		var base_off := Vector3(0.0, cam_height_override, cam_dist_override)
		if climb: # lower and further back: the road rises in front of the car instead of lying flat below it
			# The steeper, the lower the camera: ramps stand up in front of the car and the road reaches above the horizon
			_cam_grade = lerpf(_cam_grade, clampf(player_car.grade, 0.0, 0.45), 1.0 - exp(-2.0 * delta))
			base_off = Vector3(0.0, 13.0 - 11.0 * _cam_grade, 33.0) if is_portrait_view else Vector3(0.0, 12.5 - 11.0 * _cam_grade, 29.0)
		elif wide: # far view over the dunes, the way is not marked
			base_off = Vector3(0.0, 17.0, 36.0) if is_portrait_view else Vector3(0.0, 14.0, 31.0)
		var desired_pos: Vector3 = _rally_cam_target + base_off.rotated(Vector3.UP, _cam_yaw) * zoom_mult + shake
		if climb or wide:
			_sight_i = (_sight_i + 1) % _sight.size()
			var part: float = 0.25 + 0.1875 * float(_sight_i)
			var spot: Vector3 = _rally_cam_target.lerp(desired_pos, part)
			_sight[_sight_i] = (track.terrain_height(spot.x, spot.z) + 5.0 - spot.y) / part
			var lift: float = clampf(Array(_sight).max(), 0.0, 32.0)
			_cam_lift = lerpf(_cam_lift, lift, 1.0 - exp(-(8.0 if lift > _cam_lift else 3.0) * delta))
			desired_pos.y += _cam_lift
		camera.position = camera.position.lerp(desired_pos, 1.0 - exp(-5.8 * delta))
		if climb or wide:
			camera.position.y = maxf(camera.position.y, track.terrain_height(camera.position.x, camera.position.z) + 3.0)
		camera.fov = CLIMB_FOV + CLIMB_FOV_SPEED * smoothstep(0.35, 1.0, _cam_zoom_smooth) if climb else (CLIMB_FOV if wide else cam_fov_override)
		camera.far = 1700.0 if climb else 900.0 if wide else 520.0
		camera.near = 2.5 if climb or wide else 1.0 # keeps thin layers on the road apart despite the long view
		camera.look_at(_rally_cam_target, Vector3.UP)
		if ambient_motes:
			ambient_motes.position = Vector3(_rally_cam_target.x, _rally_cam_target.y + 8.0, _rally_cam_target.z)
		if rain_particles:
			rain_particles.position = Vector3(_rally_cam_target.x, _rally_cam_target.y + 34.0, _rally_cam_target.z)
		if snow_particles:
			snow_particles.position = Vector3(_rally_cam_target.x, _rally_cam_target.y + 28.0, _rally_cam_target.z)
		sand_particles.position = _rally_cam_target + Vector3(-26.0, 6.0, 0.0)
		if key_sun:
			key_sun.directional_shadow_max_distance = minf(155.0, _shadow_distance)
		return

	# Menu: calm view over the circuit in the background
	var mid: Vector2 = track._bounds.get_center()
	var t: float = Time.get_ticks_msec() * 0.00018
	var look := Vector3(mid.x + sin(t) * 9.0, 0.0, mid.y + 6.0 + cos(t) * 3.0)
	camera.position = camera.position.lerp(look + Vector3(0.0, BASE_CAM_POS.y, BASE_CAM_POS.z) * 1.3, clampf(delta * 6.5, 0.0, 1.0))
	camera.fov = cam_fov_override
	camera.look_at(look, Vector3.UP)
	sand_particles.position = Vector3(-26.0, 8.0, 0.0)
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
	if track.is_open_field and _car.jump_len >= 24.0:
		hud.show_banner("SPRUNG  ·  %d m" % int(_car.jump_len), BauhausPalette.TEAL if _car.jump_len < 45.0 else BauhausPalette.YELLOW, 1.2)
	sound.play_land()
	Haptics.pulse(0.30 + strength * 0.5, 0.10)
	shake_amount = maxf(shake_amount, 0.24 + strength * 0.40)
	_tell_damage()

func _on_player_drift_tier(_car: CarController, tier: int) -> void:
	if state == GameState.RACING:
		sound.play_drift_tier(tier)

func _on_player_crashed(_car: CarController, intensity: float, out_of_bounds: bool) -> void:
	if state != GameState.RACING:
		return
	if _car.hit_kind != "car": # contacts between cars are played where they are resolved
		sound.play_hit(_car.hit_kind, _car.hit_force, _car.crashing)
	Haptics.pulse(0.45 + intensity * 0.55, 0.28)
	shake_amount = maxf(shake_amount, clampf(0.28 + intensity * 0.42, 0.25, 0.85))
	if out_of_bounds:
		hud.show_banner("ABFLUG  ·  RESPAWN", BauhausPalette.RED, 1.1)
	elif intensity >= 0.95:
		hud.show_banner("UNFALL!", BauhausPalette.ORANGE, 0.95)
	_tell_damage()

func _tell_damage() -> void:
	if player_car.damage != null and player_car.damage.news != "":
		hud.show_banner(player_car.damage.news, BauhausPalette.ORANGE, 1.6)
		player_car.damage.news = ""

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

func _random_record() -> int:
	if not daily_active:
		return int(roundf(best_endurance_distance))
	return int(save.daily["metres"]) if str(save.daily.get("date", "")) == today() else 0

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
	var dist_m: float = player_car.current_s if player_car != null else 0.0
	var cps: int = player_car.next_checkpoint if player_car != null else 0
	var is_rec: bool = _save_endurance_best(dist_m, cps)
	var rows: Array[Dictionary] = [
		{ "label": "DISTANZ", "time_str": "%d m" % int(roundf(dist_m)), "color": BauhausPalette.YELLOW, "is_player": true },
		{ "label": "CHECKPOINTS", "time_str": "%d / %d" % [cps, track.checkpoints.size()], "color": BauhausPalette.TEAL, "is_player": false },
		{ "label": "REKORD", "time_str": "%d m" % _random_record(), "color": BauhausPalette.BLUE, "is_player": false },
	]
	var medal: int = Career.random_medal(dist_m, track.total_length)
	var coins: Array[int] = _pay(_medal_key(), medal) if medal > RallyProgress.NONE else ([] as Array[int])
	if medal > RallyProgress.NONE:
		sound.play_medal(medal)
	else:
		sound.play_result("record" if is_rec else "lose")
	var title := "NEUER REKORD!" if is_rec else "ZEIT ABGELAUFEN"
	var sub := "WEITESTE DISTANZ: %d m" % _random_record()
	hud.set_next("" if _next_choice().is_empty() else ("NÄCHSTE ETAPPE" if _has_champ() else "NÄCHSTE STRECKE"))
	hud.show_finish(title, sub, rows, true, medal)
	hud.show_coins(coins, save)

func _on_hoofbeat(car: CarController) -> void:
	if state == GameState.RACING or state == GameState.FINISHED:
		sound.play_hoof(car.offtrack_level, car.speed / car.car_max_speed)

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
	if new_lap == player_car.total_laps:
		sound.say(["letzte_runde"])
		hud.show_banner(("LETZTE RUNDE  ·  " if player_car.joker_count > 0 else "LETZTE RUNDE  ·  JOKER FEHLT  ·  ") + hud.format_time(lap_time), BauhausPalette.RED, 2.0)
	else:
		hud.show_banner("RUNDE %d  ·  %s" % [new_lap, hud.format_time(lap_time)], BauhausPalette.BLUE, 1.8)

## Rivals that arrive after the player complete the table.
func _on_ai_finished(_car: CarController, _t: float) -> void:
	if state == GameState.FINISHED and player_car != null and player_car.finished:
		hud.fill_finish_rows(_cross_rows(), false)

func _on_player_finished(car: CarController, total_time: float) -> void:
	if state != GameState.RACING:
		return # back in the menu the old car is still on the line until the new track is built
	state = GameState.FINISHED
	if touch_controls:
		touch_controls.set_active_allowed(false)
	hud.update_pacenote({ "active": false })
	if mode == GameMode.ENDURANCE:
		sound.play_medal(RallyProgress.GOLD)
		var dist_m_fin: float = track.total_length
		var is_rec_e: bool = _save_endurance_best(dist_m_fin, track.checkpoints.size())
		var rows_e: Array[Dictionary] = [
			{ "label": "DISTANZ", "time_str": "%d m" % int(roundf(dist_m_fin)), "color": BauhausPalette.YELLOW, "is_player": true },
			{ "label": "RESTZEIT", "time_str": "%.1f s" % maxf(endurance_time_left, 0.0), "color": BauhausPalette.TEAL, "is_player": false },
			{ "label": "REKORD", "time_str": "%d m" % _random_record(), "color": BauhausPalette.BLUE, "is_player": false },
		]
		hud.set_next("" if _next_choice().is_empty() else ("NÄCHSTE ETAPPE" if _has_champ() else "NÄCHSTE STRECKE"))
		hud.show_finish(("TAGESSTRECKE GESCHAFFT!" if daily_active else "NEUER REKORD!") if is_rec_e else "ZIEL ERREICHT!", "DISTANZ: %d m  ·  REST: %.1f s" % [int(roundf(dist_m_fin)), maxf(endurance_time_left, 0.0)], rows_e, true, RallyProgress.GOLD)
		hud.show_coins(_pay(_medal_key(), RallyProgress.GOLD), save)
	elif not _is_circuit():
		_show_rally_finish(car, total_time)
	else:
		_show_cross_finish(car)

## Race time including the penalty for a missing joker lap; rivals still on the road are extrapolated.
func _cross_result(c: CarController) -> float:
	var t: float = c.race_time
	if not c.finished:
		t *= float(c.total_laps) * track.total_length / maxf(c.total_progress, 1.0)
	return t + (RallyProgress.JOKER_PENALTY if c.joker_count == 0 else 0.0)

func _cross_rows() -> Array[Dictionary]:
	var sorted: Array[CarController] = cars.duplicate()
	sorted.sort_custom(func(a: CarController, b: CarController) -> bool: return _cross_result(a) < _cross_result(b))
	var rows: Array[Dictionary] = []
	for idx in range(sorted.size()):
		var rc: CarController = sorted[idx]
		rows.append({
			"label": "%d." % (idx + 1),
			"name": rc.racer_name,
			"time_str": (hud.format_time(_cross_result(rc)) + (" *" if rc.joker_count == 0 else "")) if rc.finished else "FÄHRT...",
			"color": rc.body_color,
			"is_player": rc.is_player,
		})
	return rows

func _show_cross_finish(car: CarController) -> void:
	var rows := _cross_rows()
	var place: int = rows.find_custom(func(r: Dictionary) -> bool: return r["is_player"]) + 1
	if not _for_fun():
		save.add_place(track_id, place)
	if place <= 3:
		sound.play_medal(4 - place)
	else:
		sound.play_result("lose")
	var title := "SIEG · 1. PLATZ" if place == 1 else "%d. PLATZ" % place
	var sub := "BESTE RUNDE  " + hud.format_time(car.best_lap_time)
	if car.joker_count == 0:
		sub = "* JOKER-RUNDE VERGESSEN: +%d SEKUNDEN" % int(RallyProgress.JOKER_PENALTY)
	var medal: int = RallyProgress.medal_for_place(place)
	_log_run(_cross_result(car), medal, place)
	hud.set_next("" if _next_choice().is_empty() else ("NÄCHSTE ETAPPE" if _has_champ() else "NÄCHSTE STRECKE"))
	hud.show_finish(title, sub, rows, false, medal)
	hud.show_coins(_pay(_medal_key(), medal), save)

func _show_rally_finish(car: CarController, total_time: float) -> void:
	var targets: Array = RallyProgress.targets(track_id, _car_class())
	var medal: int = RallyProgress.medal_for(total_time, targets)
	var is_rec: bool = not _for_fun() and save.add_time(track_id, total_time)
	_log_run(total_time, medal)
	var coins: Array[int] = _pay(_medal_key(), medal)
	if _active_ghost() != null:
		_active_ghost().save_if_better(total_time, INF, selected_car_index, car.checkpoint_splits)
	var title := ("GIPFEL-REKORD!" if is_rec else "GIPFEL ERREICHT") if mode == GameMode.HILL else ("ETAPPEN-REKORD!" if is_rec else "RALLYE BEENDET")
	var sub := _rally_result_text(total_time, targets, medal, is_rec, save.time(track_id))
	var rows: Array[Dictionary] = []
	var again := "NOCHMAL"
	if champ_active:
		var stages := _menu_tracks()
		var stage_n: int = stages.size()
		var champ_key: String = _champ_key()
		champ_times.append(total_time)
		champ_damage = car.damage.copy()
		champ_dents = car.wear.dents.duplicate()
		var total := _champ_total()
		for i in range(champ_times.size()):
			rows.append({
				"label": "%d · %s" % [i + 1, str(stages[i]["name"]).to_upper()],
				"time_str": hud.format_time(champ_times[i]),
				"color": RallyProgress.MEDAL_COLORS[RallyProgress.medal_for(champ_times[i], RallyProgress.targets(str(stages[i]["id"]), _car_class()))],
				"is_player": false,
			})
		rows.append({ "label": "GESAMT" if champ_repairs == 0.0 else "GESAMT MIT %s s SERVICE" % ServicePage.secs(champ_repairs), "time_str": hud.format_time(total), "color": BauhausPalette.YELLOW, "is_player": true })
		if champ_times.size() < stage_n:
			title = "ETAPPE %d / %d GESCHAFFT" % [champ_times.size(), stage_n]
			again = "NÄCHSTE ETAPPE"
			rows.append({ "label": "NEUSTARTS", "time_str": "NOCH %d" % champ_restarts, "color": BauhausPalette.TEAL if champ_restarts > 0 else BauhausPalette.RED, "is_player": false })
			# Only the total counts here, the medal of the stage shows as the color of its row
			var so_far: Array = RallyProgress.champ_targets(champ_key, _car_class(), champ_times.size())
			var course: int = RallyProgress.medal_for(total, so_far)
			medal = RallyProgress.NONE
			is_rec = false
			sub = "GESAMT AUF KURS: " + RallyProgress.MEDAL_NAMES[course] if course > RallyProgress.NONE else "GESAMT NOCH OHNE MEDAILLE"
			if course < RallyProgress.GOLD:
				sub += "  ·  %.2f s BIS %s" % [total - float(so_far[course]), RallyProgress.MEDAL_NAMES[course + 1]]
			if _for_fun():
				sub = "TOLL GERITTEN!"
		else:
			var champ_t: Array = RallyProgress.champ_targets(champ_key, _car_class())
			medal = RallyProgress.medal_for(total, champ_t)
			is_rec = not _for_fun() and save.add_champ(champ_key, total)
			var extra: Array[int] = _pay("champ_" + champ_key, medal, Career.CHAMP_COINS)
			for m in range(coins.size()):
				coins[m] += extra[m]
			title = "MEISTERSCHAFT BEENDET"
			sub = _rally_result_text(total, champ_t, medal, is_rec, save.champ(champ_key))
	else:
		for i in range(car.checkpoint_splits.size()):
			rows.append({
				"label": "CHECKPOINT %d" % (i + 1),
				"time_str": hud.format_time(car.checkpoint_splits[i]),
				"color": BauhausPalette.TEAL if i % 2 == 0 else BauhausPalette.BLUE,
				"is_player": false,
			})
		rows.append({ "label": "ZIEL B", "time_str": hud.format_time(total_time), "color": BauhausPalette.YELLOW, "is_player": true })
	if medal > RallyProgress.NONE:
		sound.play_medal(medal)
	else:
		sound.play_result("record" if is_rec else "done")
	hud.set_next("" if _next_choice().is_empty() else ("NÄCHSTE ETAPPE" if _has_champ() else "NÄCHSTE STRECKE"))
	hud.show_finish(title, sub, rows, true, medal, again)
	hud.show_coins(coins, save)

func _rally_result_text(t: float, targets: Array, medal: int, is_rec: bool, best: float) -> String:
	if _for_fun():
		return "TOLL GERITTEN!  ·  " + hud.format_time(t)
	var out := "NEUE BESTZEIT" if is_rec else "REKORD " + hud.format_time(best)
	if medal < RallyProgress.GOLD:
		out += "  ·  NOCH %.2f s BIS %s" % [t - float(targets[medal]), RallyProgress.MEDAL_NAMES[medal + 1]]
	return out
