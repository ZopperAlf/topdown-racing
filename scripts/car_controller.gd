class_name CarController
extends Node3D

## Snappy Bauhaus Arcade-Drift car with spline guardrail slide, 2-tier drift boost,
## jump ramps, contact shadow, wheel spin/steering, smoke/sparks/boost particles,
## skidmarks, and optional smart AI driver.

signal lap_completed(car: CarController, lap: int, lap_time: float)
signal finished_race(car: CarController, total_time: float)
signal boosted(car: CarController, strength: float)
signal joker_taken(car: CarController)
signal jumped(car: CarController)
signal hoofbeat(car: CarController)
signal landed(car: CarController, strength: float)
signal drift_tier_reached(car: CarController, tier: int)
signal crashed(car: CarController, intensity: float, out_of_bounds: bool)
signal respawned(car: CarController)
signal checkpoint_passed(car: CarController, cp_index: int, total_cps: int, split_time: float)
signal water_splashed(car: CarController, intensity: float)
signal water_entered(car: CarController, intensity: float)
signal water_exited(car: CarController, intensity: float)
signal ai_mistake(car: CarController)
signal backfired(car: CarController, strength: float)

const MAX_SPEED := 36.2
const ACCEL := 24.0
const BRAKE_FORCE := 29.5
const REVERSE_SPEED := 12.0
const STEER_RATE := 2.82
const DRIFT_STEER_MULT := 1.48
const GRAVITY := 29.5
const SLIP_GRIP := 0.55 # share of the side grip that is lost on a steep dune
const SLIP_TAIL := 2.6
const SLIP_STEER := 3.4
## Lights of what is not in CarDims, measured from the models
const LAMPS := {
	"e_scooter": { "lamp": [0.0, 1.67], "back": [0.0, 0.41], "nose": -0.84, "tail": 1.28 },
	"sandfloh": { "lamp": [0.24, 0.70], "back": [0.33, 0.98], "nose": -1.95, "tail": 1.92 },
	"kolibri_450": { "lamp": [0.0, 1.31], "back": [0.0, 1.32], "nose": -1.04, "tail": 1.28 },
	"bison_1000": { "lamp": [0.0, 1.42], "back": [0.0, 1.32], "nose": -1.20, "tail": 1.56 },
	"karawan_v8": { "lamp": [0.60, 0.88], "back": [0.68, 0.98], "nose": -2.10, "tail": 2.10 },
	"koloss_4x4": { "lamp": [0.78, 0.86], "back": [0.90, 0.88], "nose": -2.80, "tail": 2.60 },
}
const CAR_RADIUS := 1.55
## Pull along the road per unit of slope (stronger than in reality, so hills are felt at arcade speeds)
const SLOPE_PULL := 19.0
## The tail comes round by itself once the car slides under power and has to be caught by countersteering
const TAIL_YAW := 0.95
const TAIL_FROM := 3.5 # sideways speed in m/s where it starts
const CLIMB_PUNCH := 1.35 # pull out of hairpins on mountain roads, fades out with speed
const COOL_DOWN_SPEED := 19.0
const CLIMB_LOSS := 0.7 # share of that on mountain roads
const TIER1_TIME := 0.72
## Drift without the brake: lift the gas for a moment and press it again while steering. The car can then be steered freely,
## to both sides. The same short lift ends the drift and pays the push; every other end pays nothing.
const LIFT_MAX := 0.35 # s without gas that still count as a short lift, longer is just slowing down
const LIFT_ARMED := 0.35 # s after it in which the steering may follow
const LIFT_MIN := 0.30 # s a drift lasts at least, a hasty double tap does not end it at once
const LIFT_END := 8.5 # m/s forwards, slower than this it is over
const LIFT_STRAIGHT := 1.5 # s of driving straight on after which the drift is over
## Push after a drift of the player, [seconds, kick in m/s] per step: a small reward, not a second engine.
const DRIFT_PUSH: Array[Array] = [[0.30, 0.5], [0.50, 1.0]]
const DRIFT_SHARE := 0.15
const LIFT_FROM := 12.0 # m/s, about 60 km/h
const TIER2_TIME := 1.60

var car_index: int = 0
var car_id: String = "monza_b4"
var car_model_path: String = CarModel.FALLBACK_PATH
var car_max_speed: float = MAX_SPEED
var car_accel: float = ACCEL
var car_brake: float = BRAKE_FORCE
var car_steer_rate: float = STEER_RATE
var car_drift_steer_mult: float = DRIFT_STEER_MULT
var car_offroad_grip: float = 1.0
var car_boost_mult: float = 1.0
var car_hop: float = 1.0
var slip: float = 0.0 # 0..1: how much the sand on a dune gives way under the wheels
var jump_len: float = 0.0 # m, last jump in the open desert
var _took_off := Vector3.ZERO
var car_wheelspin_factor: float = 1.0
var wheelspin: float = 0.0
var car_wheel_x: float = 0.96
var wheel_out_x: float = 0.96 # where the wheels are drawn, further out with the wide body
var car_front_z: float = -1.15
var car_rear_z: float = 1.10
var car_wheel_scale: float = 1.0
var two_wheels: bool = false
var pony: String = "" # look of the pony, empty for cars
var _brain: PonyBrain
var _rig: PonyRig
var _fire: FireTrail
var _lean: float = 1.0 # cars roll outwards, two wheels lean into the bend
var racer_name: String = "DU"
var racer_number: String = "01"
var body_color: Color = BauhausPalette.RED
var accent_color: Color = BauhausPalette.CREAM
var look: Dictionary = {} # spec of the car
var build: Dictionary = {} # parts from the workshop, looks only
var is_player: bool = false
var is_ai: bool = false
var controls_enabled: bool = false
var total_laps: int = 3

var track: TrackBuilder
var skidmarks: SkidmarkManager

# Motion state
var velocity: Vector3 = Vector3.ZERO
var heading: float = 0.0 # Godot yaw where forward is (-sin(heading), 0, -cos(heading))
var speed: float = 0.0
var ground_y: float = 0.06
var height_y: float = 0.06
var vert_vel: float = 0.0
var airborne: bool = false
var grade: float = 0.0 # slope in driving direction: + uphill, - downhill
var wheel_load: float = 1.0 # 1 = level road, less on crests, more in dips
var on_ramp_prev: bool = false
var last_ramp_u: float = 0.0

# Drift & boost state
var drifting: bool = false
var drift_dir: float = 0.0
var drift_charge: float = 0.0
var drift_tier: int = 0
var brake_drift_hold: float = 0.0
var lift_drift: bool = false
var _lift_t: float = 0.0
var _lift_armed: float = 0.0
var _lift_loose: float = 0.0
var _lift_age: float = 0.0
var _lift_exit: int = 0 # until the grip is back: 1 = ended with the push, 2 = without
var drift_blend: float = 0.0
var visual_slip: float = 0.0
var boost_timer: float = 0.0
var boost_share: float = 1.0 # 1 = the full push of a boost pad, the drift of the player gives far less
var boost_power: float = 0.0
var boost_pad_cooldown: float = 0.0
var steer_visual: float = 0.0
var steer_inertia: float = 0.0
var wheel_spin: float = 0.0
var squash_y: float = 1.0
var body_pitch: float = 0.0
var body_roll: float = 0.0
var braking_visual: bool = false

# Race progression state
var current_s: float = 0.0
var _safe_pos := Vector3.ZERO # open country: where the car last stood well, and the place before that
var _safe_next := Vector3.ZERO
var _safe_t: float = 0.0
var prev_s: float = 0.0
var lap: int = 1
var max_sector_reached: int = 0
var total_progress: float = 0.0
var race_time: float = 0.0
var lap_start_time: float = 0.0
var best_lap_time: float = INF
var lap_times: Array[float] = []
var finished: bool = false
const ROLL_OUT := 26.0 # m behind the finish of a stage
var _tail_yaw: float = 0.0
var _cool_speed: float = 0.0 # after the finish of a circuit: easy lap, slows down gently
var wrong_way: bool = false

# AI tuning
var ai_lane_offset: float = 0.0
var ai_lane_target: float = 0.0
var ai_lane_timer: float = 1.5
var ai_skill: float = 1.0
var _assist := DriveAssist.new()
var ai_rubber_band: float = 1.0
var ai_style: Dictionary = AiStyle.NEUTRAL
var rivals: Array[CarController] = []
var lane_lat: float = 0.0 # sideways position on the road, kept for the other drivers
var _ai_pass_side: float = 0.0
var _ai_mistake_t: float = 0.0
var _ai_lost_t: float = 0.0
var _ai_rejoin_t: float = 0.0 # > 0 shortly after leaving the joker road
var _ai_in_corner: bool = false

# Visual nodes
var _visual_root: Node3D
var _body_node: Node3D
var _wheels: Array[Node3D] = []
var _front_pivots: Array[Node3D] = []
var _shadow_disc: MeshInstance3D
var show_marker: bool = false # set before setup(): only useful among rivals
var _label_marker: MeshInstance3D
var _smoke_l: CPUParticles3D
var _smoke_r: CPUParticles3D
var _gpu_smoke_l: GPUParticles3D
var _gpu_smoke_r: GPUParticles3D
var _use_gpu_dust: bool = false
static var _beam_shader: Shader
var _headlights_root: Node3D
var _headlights_on: bool = false
var _splash_l: CPUParticles3D
var _splash_r: CPUParticles3D
var _spark_l: CPUParticles3D
var _spark_r: CPUParticles3D
var _crash_sparks: CPUParticles3D
var _boost_flame: CPUParticles3D
var _exhaust: ExhaustFx

var _prev_rear_l := Vector3.ZERO
var _prev_rear_r := Vector3.ZERO
var _has_prev_rear := false
var throttle_now: float = 0.0 # accelerator as last applied, for the engine sound
var wear := CarWear.new()
var damage: CarDamage # only in a championship
var _engine_smoke: CPUParticles3D
var offtrack_level: int = 0 # surface id, see SurfaceCatalog
var on_joker: bool = false # on the detour of a rallycross circuit
var joker_s: float = -1.0 # distance on that detour, -1 on the main road
var joker_count: int = 0
var ai_joker_lap: int = 1 # lap in which a rival takes the joker
var _joker_counted: bool = false

# Crash & rollover physics state
var crashing: bool = false
var crash_timer: float = 0.0
var crash_out_of_bounds: bool = false
var spin_vel: float = 0.0
var tumble_pitch_vel: float = 0.0
var tumble_roll_vel: float = 0.0
var respawn_blink_timer: float = 0.0
var wall_bump_cooldown: float = 0.0
var hit_kind: String = "wall" # what was hit last, chooses the sound
var hit_force: float = 0.0 # 0..1
var over_wall: bool = false
var next_checkpoint: int = 0
var checkpoint_splits: Array[float] = []
var splash_cooldown: float = 0.0
var smooth_speed_mult: float = 1.0
var smooth_drag_add: float = 0.0
var smooth_grip_mult: float = 1.0
var smooth_accel_mult: float = 1.0
var prev_in_stream: bool = false
var stream_exit_grace: float = 0.0
var water_enter_cd: float = 0.0
var water_exit_cd: float = 0.0
var current_dust_col: Color = Color(0.82, 0.81, 0.78, 0.42)
var prev_ramp_normal: Vector3 = Vector3.UP
var _on_3d_ramp: bool = false
var _last_ramp_slope_vy: float = 0.0
var _active_ramp: Dictionary = {}
var _prev_pos_xz: Vector2 = Vector2.ZERO
var _shadow_slope_pitch: float = 0.0
var _road_pitch: float = 0.0
var _road_roll: float = 0.0
const ROAD_SURFACE_OFFSET := TrackBuilder.ROAD_Y + 0.022 # Exact top face of asphalt mesh!

func setup(p_index: int, p_track: TrackBuilder, p_skid: SkidmarkManager, p_player: bool, p_ai: bool, p_laps: int = 3, p_spec: Dictionary = {}) -> void:
	car_index = p_index
	track = p_track
	skidmarks = p_skid
	is_player = p_player
	is_ai = p_ai
	total_laps = p_laps

	var cfg: Dictionary = BauhausPalette.RACER_CONFIGS[p_index % BauhausPalette.RACER_CONFIGS.size()]
	racer_name = str(cfg["name"])
	racer_number = str(cfg["number"])
	body_color = cfg["body"] as Color
	accent_color = cfg["accent"] as Color

	if not p_spec.is_empty():
		car_id = str(p_spec.get("id", "monza_b4"))
		car_model_path = str(p_spec.get("model", CarModel.FALLBACK_PATH))
		car_max_speed = float(p_spec.get("max_speed", MAX_SPEED))
		car_accel = float(p_spec.get("accel", ACCEL))
		car_brake = float(p_spec.get("brake", BRAKE_FORCE))
		car_steer_rate = float(p_spec.get("steer_rate", STEER_RATE))
		car_drift_steer_mult = float(p_spec.get("drift_steer_mult", DRIFT_STEER_MULT))
		car_offroad_grip = float(p_spec.get("offroad_grip", 1.0))
		car_boost_mult = float(p_spec.get("boost_mult", 1.0))
		car_wheelspin_factor = float(p_spec.get("wheelspin", 1.0))
		car_hop = float(p_spec.get("hop", 1.0))
		car_wheel_x = float(p_spec.get("wheel_x", 0.96))
		car_front_z = float(p_spec.get("front_z", -1.15))
		car_rear_z = float(p_spec.get("rear_z", 1.10))
		car_wheel_scale = float(p_spec.get("wheel_scale", 1.0))
		two_wheels = bool(p_spec.get("two_wheels", false))
		pony = str(p_spec.get("pony", ""))
		_brain = PonyBrain.new() if pony != "" else null
		body_color = p_spec.get("body", body_color) as Color
		look = p_spec
		build = p_spec.get("build", {})
		var paint := CarParts.colors(p_spec, build)
		body_color = paint[0]
		accent_color = paint[1]

	ai_style = AiStyle.for_slot(p_index)
	ai_skill = float(ai_style["pace"][0])
	ai_lane_offset = [-2.5, 2.2, -1.2, 1.8][p_index % 4]
	ai_lane_target = ai_lane_offset

	_build_visuals()
	reset_to_grid(p_index)

func apply_tuning(res: CarTuning) -> void:
	if res == null:
		return
	car_max_speed = res.max_speed
	car_accel = res.accel
	car_brake = res.brake
	car_steer_rate = res.steer_rate
	car_drift_steer_mult = res.drift_steer_mult
	car_offroad_grip = res.offroad_grip
	car_boost_mult = res.boost_mult
	car_wheelspin_factor = res.wheelspin
	car_hop = res.hop

func teleport_to_s(target_s: float, p_next_cp: int = -1) -> void:
	if track == null:
		return
	var clamped_s: float = clampf(target_s, 0.0, maxf(track.total_length - 1.0, 0.0))
	_set_safe(track.sample_at_s(clamped_s)["pos"])
	current_s = clamped_s
	prev_s = clamped_s
	if track.is_rally_stage and p_next_cp >= 0:
		next_checkpoint = clampi(p_next_cp, 0, track.checkpoints.size())
		for i in range(track.checkpoints.size()):
			track.checkpoints[i]["passed"] = (i < next_checkpoint)
		track.update_checkpoint_visuals(next_checkpoint)
	reset_to_track(true)
	respawn_blink_timer = 0.0
	finished = false
	controls_enabled = true

func _build_visuals() -> void:
	# Contact shadow anchored to road surface (always readable even mid-air!)
	var sh_mesh := CylinderMesh.new()
	sh_mesh.top_radius = 1.45
	sh_mesh.bottom_radius = 1.45
	sh_mesh.height = 0.02
	sh_mesh.radial_segments = 24
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.03, 0.035, 0.045, 0.42)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mesh.material = sh_mat
	_shadow_disc = MeshInstance3D.new()
	_shadow_disc.mesh = sh_mesh
	_shadow_disc.scale = Vector3(0.95, 1.0, 1.55)
	_shadow_disc.rotation_order = EULER_ORDER_YXZ
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_disc)

	_visual_root = Node3D.new()
	_visual_root.rotation_order = EULER_ORDER_YXZ
	add_child(_visual_root)

	_body_node = Node3D.new()
	_visual_root.add_child(_body_node)

	if pony != "":
		_rig = PonyRig.create(pony)
		_rig.scale = Vector3.ONE * 1.12
		_rig.stepped.connect(func(): hoofbeat.emit(self))
		_body_node.add_child(_rig)
		if pony == "macki":
			_fire = FireTrail.new()
			add_child(_fire)
			var glow := OmniLight3D.new()
			glow.light_color = Color("#FF6A22")
			glow.light_energy = 1.6
			glow.omni_range = 7.0
			glow.position = Vector3(0.0, 0.9, 2.4)
			_visual_root.add_child(glow)
	var body := CarModel.create_custom(look, build) if pony == "" else null
	if body != null:
		_body_node.add_child(body)
		wear.add_part(body, false)

	# rotating wheels placed per-car model (front ones inside steer pivots)
	wheel_out_x = 0.05 if two_wheels else car_wheel_x + CarParts.wheel_out(car_id, build)
	var wx := wheel_out_x
	var w_positions: Array[Vector3] = [
		Vector3(-wx, 0.35 * car_wheel_scale, car_front_z), # FL
		Vector3( wx, 0.35 * car_wheel_scale, car_front_z), # FR
		Vector3(-wx, 0.35 * car_wheel_scale, car_rear_z),  # RL
		Vector3( wx, 0.35 * car_wheel_scale, car_rear_z),  # RR
	]
	if two_wheels:
		w_positions = [Vector3(0, 0.35 * car_wheel_scale, car_front_z), Vector3(0, 0.35 * car_wheel_scale, car_rear_z)]
	if pony != "":
		w_positions.clear()
	for i in range(w_positions.size()):
		var pivot := Node3D.new()
		pivot.position = w_positions[i]
		_body_node.add_child(pivot)
		if i < w_positions.size() / 2:
			_front_pivots.append(pivot)
		var wheel := CarModel.create_wheel(body_color, accent_color, str(build.get("rims", "")), str(look.get("wheel_path", CarModel.WHEEL_PATH)))
		if wheel != null:
			wheel.scale = Vector3.ONE * car_wheel_scale
			pivot.add_child(wheel)
			wear.add_part(wheel, true)
			_wheels.append(wheel)

	# Subtle crisp player overhead diamond/ring marker for instant readability from the wide camera
	if is_player and show_marker:
		var mk := CylinderMesh.new()
		mk.top_radius = 0.0
		mk.bottom_radius = 0.65
		mk.height = 0.85
		mk.radial_segments = 4
		_label_marker = MeshInstance3D.new()
		_label_marker.mesh = mk
		_label_marker.material_override = BauhausPalette.make_emissive(BauhausPalette.YELLOW, 1.8, 0.25)
		_label_marker.position = Vector3(0, 3.3, 0)
		_label_marker.rotation.x = PI
		_label_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(_label_marker)

	# Billowing warm dust clouds: GPUParticles3D on Desktop Forward+, CPUParticles3D fallback on Web/Mobile!
	_use_gpu_dust = not (OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"))
	_smoke_l = _make_particle_emitter(Vector3(-0.92, 0.25, 1.35), 0.72, Color(0.84, 0.76, 0.62, 0.48), 3.4, 0.68)
	_smoke_r = _make_particle_emitter(Vector3( 0.92, 0.25, 1.35), 0.72, Color(0.84, 0.76, 0.62, 0.48), 3.4, 0.68)
	_smoke_l.amount = 24
	_smoke_r.amount = 24
	if _use_gpu_dust:
		_gpu_smoke_l = _make_gpu_dust_emitter(Vector3(-0.92, 0.25, 1.35))
		_gpu_smoke_r = _make_gpu_dust_emitter(Vector3( 0.92, 0.25, 1.35))

	# Night headlights: twin bright SpotLight3D + forward-oriented volumetric cones + taillights!
	_headlights_root = Node3D.new()
	_headlights_root.visible = false
	_visual_root.add_child(_headlights_root)
	var lens_m := SphereMesh.new()
	lens_m.radius = 0.11
	lens_m.height = 0.18
	var lens_mat := BauhausPalette.make_emissive(Color("#FFF4D4"), 5.0, 0.08)
	var tail_m := BoxMesh.new()
	tail_m.size = Vector3(0.28, 0.10, 0.10)
	var tail_mat := BauhausPalette.make_emissive(Color("#FF3024"), 4.0, 0.12)
	var cone_m := CylinderMesh.new()
	cone_m.top_radius = 0.18    # +Y tip -> rotated +90 deg X sits at bumper (z = -2.05)!
	cone_m.bottom_radius = 3.25 # -Y base -> rotated +90 deg X fans wide forward (z = -15.55)!
	cone_m.height = 13.5
	cone_m.cap_top = false
	cone_m.cap_bottom = false
	cone_m.radial_segments = 16
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = _get_beam_shader()
	cone_m.material = cone_mat
	var at: Dictionary = CarDims.ALL.get(car_id, LAMPS.get(car_id, LAMPS["e_scooter"]))
	for side: float in ([0.0] if two_wheels else [-1.0, 1.0]):
		var sx_hl: float = side * float(at["lamp"][0])
		var lens := MeshInstance3D.new()
		lens.mesh = lens_m
		lens.material_override = lens_mat
		lens.position = Vector3(sx_hl, float(at["lamp"][1]), float(at["nose"]) + 0.03)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_headlights_root.add_child(lens)

		var tail := MeshInstance3D.new()
		tail.mesh = tail_m
		tail.material_override = tail_mat
		tail.position = Vector3(side * float(at["back"][0]), float(at["back"][1]), float(at["tail"]) - 0.03)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_headlights_root.add_child(tail)

		var cone := MeshInstance3D.new()
		cone.mesh = cone_m
		cone.position = Vector3(sx_hl, 0.44, -8.80)
		cone.rotation_degrees = Vector3(90.0, 0.0, 0.0) # +90° puts narrow tip at bumper & fans forward!
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_headlights_root.add_child(cone)

		var spot := SpotLight3D.new()
		spot.position = Vector3(sx_hl, 0.92, -2.12)
		spot.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		spot.light_color = Color("#FFF0C4")
		spot.light_energy = 9.0
		spot.light_specular = 0.1 # no blown-out glare patch on the asphalt
		spot.spot_range = 44.0
		spot.spot_angle = 36.0
		spot.spot_attenuation = 0.85
		spot.shadow_enabled = false
		_headlights_root.add_child(spot)

	# Dedicated crisp water splash emitters (only emit while tires are INSIDE a puddle or stream!)
	_splash_l = _make_particle_emitter(Vector3(-0.96, 0.26, 0.95), 0.48, Color(0.82, 0.95, 1.0, 0.78), 5.6, 0.34)
	_splash_r = _make_particle_emitter(Vector3( 0.96, 0.26, 0.95), 0.48, Color(0.82, 0.95, 1.0, 0.78), 5.6, 0.34)
	_splash_l.direction = Vector3(-0.55, 1.1, 0.4)
	_splash_r.direction = Vector3( 0.55, 1.1, 0.4)
	_splash_l.gravity = Vector3(0, -14.0, 0)
	_splash_r.gravity = Vector3(0, -14.0, 0)
	_splash_l.amount = 28
	_splash_r.amount = 28

	# Drift charge sparks (color updated live: warm amber -> crisp sky cyan!)
	_spark_l = _make_spark_emitter(Vector3(-0.95, 0.26, 1.38))
	_spark_r = _make_spark_emitter(Vector3( 0.95, 0.26, 1.38))

	# Boost exhaust jet
	_boost_flame = _make_particle_emitter(Vector3(0.0, 0.34, 2.08), 0.42, BauhausPalette.YELLOW, 8.0, 0.26)
	_boost_flame.direction = Vector3(0, 0.12, 1.0)
	_boost_flame.spread = 18.0
	_boost_flame.amount = 28

	_engine_smoke = _make_particle_emitter(Vector3(0.0, 0.95, -1.25), 0.5, Color(0.30, 0.30, 0.32, 0.24), 1.6, 1.1)
	_engine_smoke.gravity = Vector3(0, 2.6, 0)
	_engine_smoke.amount = 14

	_exhaust = ExhaustFx.new()
	_exhaust.setup(car_id, CarParts.recipe(car_id, build)["outlets"])
	_exhaust.popped.connect(func(strength: float): backfired.emit(self, strength))
	_body_node.add_child(_exhaust)

	if two_wheels or pony != "": # everything above is placed for a car
		for em: Node3D in [_smoke_l, _smoke_r, _gpu_smoke_l, _gpu_smoke_r, _splash_l, _splash_r, _spark_l, _spark_r, _boost_flame]:
			if em != null:
				em.position *= Vector3(0.14 if two_wheels else 0.36, 1.0, 0.72)
		for part: Node3D in _headlights_root.get_children():
			if pony != "" and part is MeshInstance3D:
				part.visible = false # a pony has no lamps, but its way is lit all the same
			elif part is MeshInstance3D and (part as MeshInstance3D).mesh == lens_m:
				part.scale = Vector3.ONE * 0.93
			elif part is MeshInstance3D and (part as MeshInstance3D).mesh == tail_m:
				part.scale = Vector3.ONE * 0.6
			else:
				part.position.z += 1.2

	# One-shot impact spark burst for wall/car crashes!
	_crash_sparks = CPUParticles3D.new()
	_crash_sparks.position = Vector3(0, 0.55, 0)
	_crash_sparks.emitting = false
	_crash_sparks.one_shot = true
	_crash_sparks.explosiveness = 0.92
	_crash_sparks.amount = 26
	_crash_sparks.lifetime = 0.42
	_crash_sparks.local_coords = false
	var csm := BoxMesh.new()
	csm.size = Vector3(0.18, 0.18, 0.42)
	var csmat := StandardMaterial3D.new()
	csmat.albedo_color = Color("#FFAE33")
	csmat.emission_enabled = true
	csmat.emission = Color("#FF8822")
	csmat.emission_energy_multiplier = 4.0
	csmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	csm.material = csmat
	_crash_sparks.mesh = csm
	_crash_sparks.direction = Vector3(0, 1.0, 0)
	_crash_sparks.spread = 78.0
	_crash_sparks.initial_velocity_min = 6.5
	_crash_sparks.initial_velocity_max = 15.0
	_crash_sparks.gravity = Vector3(0, -22.0, 0)
	_visual_root.add_child(_crash_sparks)

## Soft light beam: fades out along its length and towards its silhouette, so it never looks solid.
static func _get_beam_shader() -> Shader:
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying float along;

void vertex() {
	along = clamp(0.5 - VERTEX.y / 13.5, 0.0, 1.0); // 0 = bumper, 1 = far end
}

void fragment() {
	float rim = pow(max(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0001), 1.6);
	ALBEDO = vec3(1.0, 0.92, 0.70);
	ALPHA = 0.16 * pow(max(1.0 - along, 0.0001), 1.8) * rim;
}
"""
	return _beam_shader

func set_headlights_enabled(on: bool, lights_up: bool = true) -> void:
	_headlights_on = on
	if _headlights_root != null:
		_headlights_root.visible = on
		for part: Node in _headlights_root.get_children():
			if part is SpotLight3D:
				(part as SpotLight3D).visible = lights_up

func _make_gpu_dust_emitter(local_pos: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.position = local_pos
	gp.emitting = false
	gp.amount = 36
	gp.lifetime = 0.72
	gp.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.85, 0.45)
	pm.spread = 48.0
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0.0, 1.5, 0.0)
	pm.damping_min = 1.2
	pm.damping_max = 2.6
	pm.scale_min = 0.45
	pm.scale_max = 1.65
	pm.color = Color(0.84, 0.76, 0.62, 0.48)
	gp.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.68
	sm.radial_segments = 8
	sm.rings = 5
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color.WHITE
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.roughness = 0.95
	sm.material = smat
	gp.draw_pass_1 = sm
	_visual_root.add_child(gp)
	return gp

func _make_particle_emitter(local_pos: Vector3, sz: float, col: Color, vel: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = local_pos
	p.emitting = false
	p.amount = 18
	p.lifetime = life
	p.explosiveness = 0.06
	p.local_coords = false
	var mesh := SphereMesh.new()
	mesh.radius = sz * 0.5
	mesh.height = sz
	mesh.radial_segments = 8
	mesh.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mesh.material = mat
	p.mesh = mesh
	p.color = col
	p.direction = Vector3(0, 0.85, 0.45)
	p.spread = 52.0
	p.initial_velocity_min = vel * 0.45
	p.initial_velocity_max = vel * 1.15
	p.gravity = Vector3(0, 1.6, 0)
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.65
	_visual_root.add_child(p)
	return p

func _make_spark_emitter(local_pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = local_pos
	p.emitting = false
	p.amount = 16
	p.lifetime = 0.24
	p.local_coords = false
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.22, 0.22, 0.42)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BauhausPalette.YELLOW
	mat.emission_enabled = true
	mat.emission = BauhausPalette.YELLOW
	mat.emission_energy_multiplier = 3.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	p.mesh = mesh
	p.direction = Vector3(0, 0.65, 1.0)
	p.spread = 42.0
	p.initial_velocity_min = 4.5
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -14.0, 0)
	_visual_root.add_child(p)
	return p

func _set_spark_color(col: Color) -> void:
	for em in [_spark_l, _spark_r]:
		var bm := em.mesh as BoxMesh
		var mat := bm.material as StandardMaterial3D
		mat.albedo_color = col
		mat.emission = col

func reset_to_grid(slot_index: int) -> void:
	var slot := track.get_grid_transform(slot_index)
	var pos: Vector3 = slot["pos"]
	global_position = Vector3(pos.x, pos.y + ROAD_SURFACE_OFFSET, pos.z)
	heading = float(slot["yaw"])
	velocity = Vector3.ZERO
	speed = 0.0
	var gp_start := _sample_ground_plane(pos, heading, false)
	var sy: float = float(gp_start["y"])
	global_position = Vector3(pos.x, sy, pos.z)
	height_y = sy
	ground_y = sy
	_road_pitch = float(gp_start["pitch"])
	_road_roll = float(gp_start["roll"])
	_shadow_slope_pitch = _road_pitch
	vert_vel = 0.0
	airborne = false
	on_ramp_prev = false
	_on_3d_ramp = false
	prev_ramp_normal = Vector3.UP
	_last_ramp_slope_vy = 0.0
	_active_ramp = {}
	_prev_pos_xz = Vector2(global_position.x, global_position.z)
	drifting = false
	drift_dir = 0.0
	drift_charge = 0.0
	drift_tier = 0
	brake_drift_hold = 0.0
	lift_drift = false
	_lift_exit = 0
	_lift_t = 0.0
	_lift_armed = 0.0
	drift_blend = 0.0
	wheelspin = 0.0
	visual_slip = 0.0
	boost_timer = 0.0
	boost_power = 0.0
	boost_pad_cooldown = 0.0
	steer_visual = 0.0
	steer_inertia = 0.0
	squash_y = 1.0
	body_pitch = 0.0
	body_roll = 0.0
	current_s = float(slot["s"])
	_set_safe(slot["pos"])
	prev_s = current_s
	lap = 1
	on_joker = false
	joker_count = 0
	_joker_counted = false
	max_sector_reached = 0
	total_progress = current_s - track.total_length
	race_time = 0.0
	lap_start_time = 0.0
	best_lap_time = INF
	lap_times.clear()
	finished = false
	wrong_way = false
	_has_prev_rear = false
	crashing = false
	crash_timer = 0.0
	crash_out_of_bounds = false
	spin_vel = 0.0
	tumble_pitch_vel = 0.0
	tumble_roll_vel = 0.0
	respawn_blink_timer = 0.0
	wall_bump_cooldown = 0.0
	over_wall = false
	next_checkpoint = 0
	checkpoint_splits.clear()
	splash_cooldown = 0.0
	offtrack_level = track.query_surface_at(global_position, track.query_ground(global_position, Vector3.ZERO, get_forward_vec())) # shown before the start
	smooth_speed_mult = 1.0
	smooth_drag_add = 0.0
	smooth_grip_mult = 1.0
	smooth_accel_mult = 1.0
	prev_in_stream = false
	stream_exit_grace = 0.0
	water_enter_cd = 0.0
	water_exit_cd = 0.0
	current_dust_col = Color(0.82, 0.81, 0.78, 0.42)
	_visual_root.visible = true
	_update_visuals(0.016)
	reset_physics_interpolation()

func _set_safe(pos: Vector3) -> void:
	_safe_pos = pos
	_safe_next = pos
	_safe_t = 0.0

func reset_to_track(silent: bool = false) -> void:
	if _exhaust != null:
		_exhaust.clear()
	var sp: Dictionary = (track as DuneTrack).spot_at(_safe_pos, next_checkpoint) if track.is_open_field else track.sample_path(current_s, 0.0, on_joker)
	var pos: Vector3 = sp["pos"]
	global_position = Vector3(pos.x, pos.y + ROAD_SURFACE_OFFSET, pos.z)
	heading = atan2(-(sp["tan"] as Vector3).x, -(sp["tan"] as Vector3).z)
	velocity = Vector3.ZERO
	speed = 0.0
	var gp_rst := _sample_ground_plane(pos, heading, false)
	var ry: float = float(gp_rst["y"])
	global_position = Vector3(pos.x, ry, pos.z)
	height_y = ry
	ground_y = ry
	_road_pitch = float(gp_rst["pitch"])
	_road_roll = float(gp_rst["roll"])
	_shadow_slope_pitch = _road_pitch
	vert_vel = 0.0
	airborne = false
	on_ramp_prev = false
	_on_3d_ramp = false
	prev_ramp_normal = Vector3.UP
	_last_ramp_slope_vy = 0.0
	_active_ramp = {}
	_prev_pos_xz = Vector2(global_position.x, global_position.z)
	drifting = false
	drift_charge = 0.0
	drift_tier = 0
	brake_drift_hold = 0.0
	lift_drift = false
	_lift_exit = 0
	_lift_t = 0.0
	_lift_armed = 0.0
	drift_blend = 0.0
	wheelspin = 0.0
	crashing = false
	crash_timer = 0.0
	crash_out_of_bounds = false
	spin_vel = 0.0
	tumble_pitch_vel = 0.0
	tumble_roll_vel = 0.0
	body_pitch = 0.0
	body_roll = 0.0
	visual_slip = 0.0
	over_wall = false
	if _brain != null:
		_brain.reset()
	respawn_blink_timer = 1.25
	_has_prev_rear = false
	_update_visuals(0.0)
	reset_physics_interpolation() # teleport: do not glide across the map
	if not silent:
		respawned.emit(self)

func apply_impact(impulse_vec: Vector3, intensity: float, trigger_tumble: bool, out_bounds: bool = false) -> void:
	if pony != "" and not out_bounds:
		return # nothing throws it off its feet
	velocity += impulse_vec
	var hit_from: Vector3 = -(global_transform.basis.inverse() * impulse_vec).rotated(Vector3.UP, -heading)
	wear.hit(hit_from, intensity)
	if damage != null and not finished:
		damage.hit(hit_from, intensity, hit_kind)
	var clamped_i: float = clampf(intensity, 0.15, 1.5)
	if _crash_sparks:
		_crash_sparks.restart()
		_crash_sparks.emitting = true
	squash_y = clampf(1.0 - clamped_i * 0.22, 0.68, 0.96)
	# Lateral yaw kick & suspension jolt on any hard hit
	var side_hit: float = clampf(impulse_vec.dot(get_right_vec()) * 0.22, -4.5, 4.5)
	spin_vel += side_hit * (1.2 if trigger_tumble else 0.55)
	body_roll += clampf(-side_hit * 0.08, -0.35, 0.35)

	if trigger_tumble and not crashing:
		crashing = true
		if lift_drift:
			_end_lift(2)
		crash_out_of_bounds = out_bounds
		crash_timer = 1.15 if out_bounds else 0.95
		drifting = false
		drift_charge = 0.0
		drift_tier = 0
		boost_timer = 0.0
		vert_vel = maxf(vert_vel, 3.8 + clamped_i * 3.6)
		airborne = true
		tumble_pitch_vel = (randf_range(5.5, 9.0) * (-1.0 if randf() < 0.5 else 1.0))
		tumble_roll_vel = (randf_range(6.5, 10.5) * (1.0 if side_hit >= 0.0 else -1.0))
		crashed.emit(self, clamped_i, out_bounds)
	elif wall_bump_cooldown <= 0.0:
		wall_bump_cooldown = 0.20
		crashed.emit(self, clamped_i * 0.55, false)

func _sample_ground_plane(pos_xz: Vector3, yaw: float, use_terrain: bool) -> Dictionary:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var f_off: float = absf(car_front_z)
	var r_off: float = absf(car_rear_z)
	var wx: float = car_wheel_x
	var p_fl := Vector3(pos_xz.x + fwd.x * f_off - right.x * wx, 0.0, pos_xz.z + fwd.z * f_off - right.z * wx)
	var p_fr := Vector3(pos_xz.x + fwd.x * f_off + right.x * wx, 0.0, pos_xz.z + fwd.z * f_off + right.z * wx)
	var p_rl := Vector3(pos_xz.x - fwd.x * r_off - right.x * wx, 0.0, pos_xz.z - fwd.z * r_off - right.z * wx)
	var p_rr := Vector3(pos_xz.x - fwd.x * r_off + right.x * wx, 0.0, pos_xz.z - fwd.z * r_off + right.z * wx)
	var h_fl: float = track.terrain_height(p_fl.x, p_fl.z) if use_terrain else ((track.query_closest(p_fl)["pos"] as Vector3).y + ROAD_SURFACE_OFFSET)
	var h_fr: float = track.terrain_height(p_fr.x, p_fr.z) if use_terrain else ((track.query_closest(p_fr)["pos"] as Vector3).y + ROAD_SURFACE_OFFSET)
	var h_rl: float = track.terrain_height(p_rl.x, p_rl.z) if use_terrain else ((track.query_closest(p_rl)["pos"] as Vector3).y + ROAD_SURFACE_OFFSET)
	var h_rr: float = track.terrain_height(p_rr.x, p_rr.z) if use_terrain else ((track.query_closest(p_rr)["pos"] as Vector3).y + ROAD_SURFACE_OFFSET)
	var front_avg: float = (h_fl + h_fr) * 0.5
	var rear_avg: float = (h_rl + h_rr) * 0.5
	var left_avg: float = (h_fl + h_rl) * 0.5
	var right_avg: float = (h_fr + h_rr) * 0.5
	var wb: float = maxf(f_off + r_off, 0.5)
	var tw: float = maxf(wx * 2.0, 0.5)
	return {
		"y": (h_fl + h_fr + h_rl + h_rr) * 0.25,
		"pitch": clampf(atan2(front_avg - rear_avg, wb), -0.55, 0.55),
		"roll": clampf(atan2(right_avg - left_avg, tw), -0.45, 0.45),
	}

func get_forward_vec() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))

func get_right_vec() -> Vector3:
	return Vector3(cos(heading), 0.0, -sin(heading))

func _physics_process(delta: float) -> void:
	if track == null:
		return
	if boost_pad_cooldown > 0.0:
		boost_pad_cooldown -= delta
	if wall_bump_cooldown > 0.0:
		wall_bump_cooldown -= delta
	if respawn_blink_timer > 0.0:
		respawn_blink_timer = maxf(respawn_blink_timer - delta, 0.0)
	if splash_cooldown > 0.0:
		splash_cooldown -= delta
	if water_enter_cd > 0.0:
		water_enter_cd -= delta
	if water_exit_cd > 0.0:
		water_exit_cd -= delta

	var throttle := 0.0
	var steer := 0.0
	var want_brake := false

	if controls_enabled and not finished:
		race_time += delta
		if not crashing:
			if pony != "":
				want_brake = is_player and Input.is_action_pressed("brake")
				throttle = 0.0 if want_brake else 1.0
				_run_pony(Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right") if is_player else 0.0, delta)
			elif is_ai:
				var ai_in := _compute_ai_input(delta)
				throttle = ai_in["throttle"]
				steer = ai_in["steer"]
				want_brake = ai_in["brake"]
			elif is_player:
				throttle = Input.get_action_strength("accelerate")
				want_brake = Input.is_action_pressed("brake")
				steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
				_watch_lift(throttle, steer, want_brake, delta)
				_help_straighten(steer, delta)
	elif finished and not track.is_rally_stage:
		_cool_speed = move_toward(_cool_speed, COOL_DOWN_SPEED, 6.0 * delta)
		if pony != "":
			throttle = 1.0
			_run_pony(0.0, delta)
		elif not crashing:
			var easy := _compute_ai_input(delta)
			throttle = easy["throttle"]
			steer = easy["steer"]
			want_brake = easy["brake"]
	elif finished:
		# Roll on towards the yard behind the finish
		throttle = 0.0
		var past: float = (global_position - track.points[-1]).dot(track.tangents[-1])
		want_brake = speed > maxf(sqrt(18.0 * maxf(ROLL_OUT - past, 0.0)), 1.5)

	if crashing:
		crash_timer -= delta
		if crash_timer <= 0.0:
			reset_to_track(false)
			return

	throttle_now = 0.0 if want_brake else throttle
	_simulate(delta, throttle, want_brake, steer)
	if controls_enabled and not crashing:
		_exhaust.update(delta, 0.0 if want_brake or finished else throttle, maxf(speed, wheelspin * 12.0) / maxf(car_max_speed, 1.0))
	_update_progress(delta)
	_update_visuals(delta)

func _run_pony(steer: float, delta: float) -> void:
	if _brain.think(self, steer, delta):
		airborne = true
		vert_vel = PonyBrain.JUMP_UP + speed * grade # the road may rise faster than it jumps
		jumped.emit(self)
	if finished:
		_brain.limit = minf(_brain.limit, _cool_speed)
	velocity = get_forward_vec() * velocity.length() # never slides
	spin_vel = 0.0

func _watch_lift(throttle: float, steer: float, want_brake: bool, delta: float) -> void:
	_lift_armed = maxf(_lift_armed - delta, 0.0)
	var tapped: bool = Input.is_action_just_pressed("drift") # the key does the same at once
	if throttle < 0.25:
		_lift_t += delta
	else:
		tapped = tapped or (_lift_t > 0.0 and _lift_t <= LIFT_MAX)
		_lift_t = 0.0
	if lift_drift:
		_lift_loose = _lift_loose + delta if absf(steer) < 0.15 and absf(_drift_angle()) < 0.12 else 0.0
		_lift_age += delta
		if tapped and _lift_age > LIFT_MIN:
			_end_lift(1)
		elif _lift_t > LIFT_MAX or _lift_loose > LIFT_STRAIGHT or want_brake or airborne or velocity.dot(get_forward_vec()) < LIFT_END:
			_end_lift(2)
		elif absf(steer) > 0.28:
			drift_dir = signf(steer)
		return
	if tapped:
		_lift_armed = LIFT_ARMED
	if _lift_armed > 0.0 and absf(steer) > 0.28 and not airborne and not want_brake and velocity.length() > LIFT_FROM and velocity.dot(get_forward_vec()) > LIFT_END:
		lift_drift = true
		drift_dir = signf(steer)
		_lift_exit = 0
		_lift_armed = 0.0
		_lift_loose = 0.0
		_lift_age = 0.0

func _end_lift(how: int) -> void:
	lift_drift = false
	_lift_exit = how

## How far the nose points away from where the car is going, positive = to the left.
func _drift_angle() -> float:
	return atan2(velocity.dot(get_right_vec()), maxf(velocity.dot(get_forward_vec()), 0.1))

func _help_straighten(steer: float, delta: float) -> void:
	if not DriveAssist.is_enabled() or track.is_open_field or airborne or drifting or Input.is_action_pressed("drift") or speed < 6.0:
		return
	var road: Dictionary = track.sample_path(current_s, 2.0 + speed * 0.10, on_joker)
	if absf(float(road["curvature"])) > 0.022:
		return
	var t: Vector3 = road["tan"]
	var a: float = _assist.turn(steer, wrapf(atan2(-t.x, -t.z) - heading, -PI, PI), delta)
	heading += a
	velocity = velocity.rotated(Vector3.UP, a) # the car follows its nose instead of sliding

func _compute_ai_input(delta: float) -> Dictionary:
	# Character: pace drifts over the race (fast starter vs. strong finish)
	if total_laps > 0 and ai_style["label"] != "":
		var done := clampf(total_progress / maxf(track.total_length * total_laps, 1.0), 0.0, 1.0)
		ai_skill = lerpf(float(ai_style["pace"][0]), float(ai_style["pace"][1]), done)

	ai_lane_timer -= delta
	if ai_lane_timer <= 0.0:
		ai_lane_timer = randf_range(1.6, 3.4)
		ai_lane_target = randf_range(-1.0, 1.0) * float(ai_style["wander"])

	var look_dist := clampf(9.0 + speed * 0.32, 9.0, 22.0)
	var js: float = joker_s if joker_s >= 0.0 else maxf(current_s - track.joker_from, 0.0)
	var take_joker := on_joker
	if not finished and not on_joker and joker_count == 0 and lap >= ai_joker_lap and track.joker != null and current_s < track.joker_to:
		take_joker = current_s < track.joker_from or track.joker.sample_at_s(js)["pos"].distance_to(global_position) < 11.0
	var ahead := track.sample_path(current_s, look_dist, take_joker, js)
	var far_ahead := track.sample_path(current_s, look_dist * 1.65, take_joker, js)
	var curv := maxf(absf(float(ahead["curvature"])), absf(float(far_ahead["curvature"])))

	# Closest rivals in front and behind
	var front: CarController = null
	var front_gap := INF
	var chaser: CarController = null
	var chaser_gap := INF
	var make_room := 0.0
	for r: CarController in rivals:
		if r == self or r.crashing or r.airborne or r.on_joker != on_joker:
			continue
		var gap := wrapf(r.current_s - current_s, -track.total_length * 0.5, track.total_length * 0.5)
		if gap > 0.0 and gap < front_gap:
			front = r
			front_gap = gap
		elif gap <= 0.0 and -gap < chaser_gap:
			chaser = r
			chaser_gap = -gap
		# Side by side: leave the other car its own half of the road
		var side_gap := lane_lat - r.lane_lat
		if absf(gap) < 7.0 and absf(side_gap) < 4.4:
			make_room += (signf(side_gap) if absf(side_gap) > 0.05 else (1.0 if car_index > r.car_index else -1.0)) * (4.4 - absf(side_gap)) * 1.3

	var lane := ai_lane_target
	var hold_lane := false
	var lift := false
	if finished: # everybody on a lane of their own, nobody overtakes any more
		lane = [-1.3, 3.6, -3.6, 1.3][car_index % 4]
		_ai_pass_side = 0.0
	elif front != null and front_gap < (45.0 if front.finished else float(ai_style["attack"])) and speed > front.speed - 2.0:
		# Pull out to the side with more room and stay there until past
		if _ai_pass_side == 0.0:
			_ai_pass_side = -1.0 if front.lane_lat > 0.0 else 1.0
		lane = front.lane_lat + _ai_pass_side * 3.3
		hold_lane = true
		lift = front_gap < (8.0 if ai_style["patient"] else 6.0) and absf(front.lane_lat - lane_lat) < 2.4 and speed > front.speed - 0.5
	else:
		_ai_pass_side = 0.0
		if chaser != null and chaser.is_player and chaser_gap < 12.0:
			lane = lerpf(lane, chaser.lane_lat, float(ai_style["defend"]))
	ai_lane_offset = lerpf(ai_lane_offset, clampf(lane, -4.2, 4.2), clampf(delta * (2.6 if hold_lane else 1.4), 0.0, 1.0))

	# Corner entry: now and then somebody brakes too late, more often with the player right behind
	var in_corner := curv > 0.038
	if in_corner and not finished and not _ai_in_corner and speed > 20.0 and _ai_mistake_t <= 0.0 and controls_enabled:
		var pressure := 2.0 if chaser != null and chaser.is_player and chaser_gap < 12.0 else 1.0
		if randf() < float(ai_style["error"]) * pressure:
			_ai_mistake_t = 1.5
			ai_mistake.emit(self)
	_ai_in_corner = in_corner

	# Aim slightly inside sharp corners for slick racing lines!
	var inside := -signf(float(ahead["curvature"]))
	var aim := ai_lane_offset
	if curv > 0.025:
		aim = inside * float(ai_style["apex"])
		if hold_lane:
			aim = lerpf(aim, ai_lane_offset, 0.6)
	# Without a guard rail on the inside a tight line ends in the ditch
	var open_inside := curv > 0.02 and not on_joker and (track.is_open_near(current_s + look_dist, inside, 6.0) or track.is_open_near(current_s, inside, 6.0))
	if open_inside:
		aim = clampf(aim, -1.5, 1.5)
	aim += clampf(make_room, -5.0, 5.0)
	for b: Dictionary in track.blocks:
		var to_block := wrapf(float(b["s"]) - current_s, -track.total_length * 0.5, track.total_length * 0.5)
		if to_block > -3.0 and to_block < 20.0 + speed * 0.5 and not on_joker:
			aim = -float(b["side"]) * 3.4 + clampf(make_room, -1.0, 1.0)
			break
	# Staying on the main road: keep clear of both open junctions, else a slide ends in the joker lap
	_ai_rejoin_t = 1.6 if on_joker else maxf(_ai_rejoin_t - delta, 0.0)
	var passing_split := false
	if track.joker != null and not take_joker and _ai_rejoin_t <= 0.0:
		for junction: float in [track.joker_from, track.joker_to]:
			passing_split = passing_split or (current_s > junction - 50.0 and current_s < junction + 24.0)
	if passing_split:
		aim = -track.joker_side * 3.4 + clampf(make_room, -1.5, 1.5)
	elif _ai_rejoin_t > 0.0 and not on_joker:
		aim = clampf(lane_lat * 0.7, -4.0, 4.0) # settle first, no swerve across the road
	if _ai_mistake_t > 0.0 and not passing_split:
		_ai_mistake_t -= delta
		aim = -inside * 3.6
	var reach_lat: float = minf(float(ahead["hw"]), TrackBuilder.ROAD_HALF_WIDTH) - 1.2
	var target_pos: Vector3 = (ahead["pos"] as Vector3) + (ahead["normal"] as Vector3) * clampf(aim, -reach_lat, reach_lat)
	var to_t := target_pos - global_position
	to_t.y = 0.0
	var desired_heading := atan2(-to_t.x, -to_t.z)
	var angle_err := wrapf(desired_heading - heading, -PI, PI)

	var steer := clampf(angle_err * 2.4, -1.0, 1.0)
	var throttle := 1.0
	var want_brake := false
	var entry := float(ai_style["brake"])
	var hairpin := 0.0
	for reach: float in [0.55, 0.95]:
		hairpin = maxf(hairpin, absf(float(track.sample_path(current_s, 12.0 + speed * reach, take_joker, js)["curvature"])))
	if maxf(hairpin, curv) > (0.045 if offtrack_level in [7, 8] else 0.062) and speed > 18.0 * entry:
		throttle = 0.2
		want_brake = true
	elif maxf(hairpin, curv) > 0.045 and speed > 24.0 * entry:
		throttle = 0.3
		want_brake = true
	elif curv > 0.055 and speed > 29.0 * entry:
		throttle = 0.65
		want_brake = true
	elif (curv > 0.038 or absf(angle_err) > 0.50) and speed > 21.0 * entry:
		# Tap brake into sharp corners to trigger authentic sideways drift
		want_brake = true
		throttle = 0.85
	elif absf(angle_err) > 0.95:
		throttle = 0.5
		want_brake = velocity.dot(get_forward_vec()) > 7.0 # braking at a standstill would be reverse gear
	# Narrow, or no guard rail on the inside that would stop a short cut: lift off in time
	if curv > 0.02 and not on_joker:
		var room := minf(float(ahead["hw"]), float(far_ahead["hw"]))
		if (room < 5.9 or open_inside) and speed > (4.2 if offtrack_level in [7, 8] else 4.9) / sqrt(curv):
			throttle = 0.2
			want_brake = absf(steer) < 0.28 # braking while steering would start a slide
	if passing_split and curv > 0.02 and speed > 24.0:
		throttle = 0.0
		want_brake = absf(steer) < 0.28 or speed > 28.0 # braking while steering would start a slide
	if on_joker and curv > 0.03 and speed > 25.0:
		throttle = 0.0
		want_brake = absf(steer) < 0.28
	if on_joker and joker_s > track.joker.total_length - 45.0 and speed > 20.0:
		throttle = 0.0
		want_brake = absf(steer) < 0.35 # rejoin under control, above all on mud
	if take_joker and not on_joker and current_s > track.joker_from - 42.0 and speed > 19.0:
		throttle = 0.0
		want_brake = true # the turn-off is sharp
	# The boost after a slide can carry a car straight to the outer rail: brake before that, not after it
	if boost_timer > 0.0 and speed > 24.0 and not airborne and not on_joker:
		var here := track.sample_path(current_s, 0.0, take_joker, js)
		var side_speed := velocity.dot(here["normal"])
		if lane_lat * side_speed > -2.0 * absf(side_speed) and absf(lane_lat + side_speed * 0.6) > float(here["hw"]) + 1.5:
			throttle = 0.0
			want_brake = true
	# Facing the wrong way or stuck: back onto the road
	_ai_lost_t = _ai_lost_t + delta if controls_enabled and (speed < 2.5 or absf(angle_err) > 1.9) else 0.0
	if _ai_lost_t > 1.8:
		_ai_lost_t = 0.0
		if not on_joker:
			current_s = maxf(current_s - 25.0, 0.0)
		reset_to_track()
	if _ai_mistake_t > 1.05:
		want_brake = false
	elif _ai_mistake_t > 0.0:
		want_brake = speed > 12.0
		throttle = 0.25
	elif lift:
		throttle = minf(throttle, 0.3)

	if finished:
		var easy_speed := _cool_speed
		if front != null and front_gap < 18.0 and absf(front.lane_lat - lane_lat) < 3.0:
			easy_speed = clampf(front.speed + (front_gap - 10.0) * 0.7, 5.0, easy_speed)
		if maxf(hairpin, curv) > 0.045:
			easy_speed = minf(easy_speed, 15.0)
		want_brake = speed > easy_speed + 7.0
		throttle = clampf(0.42 * easy_speed / car_accel + (easy_speed - speed) * 0.3, 0.02, 1.0)
		return { "throttle": throttle, "steer": steer, "brake": want_brake }

	# Slight AI pace shaping via rubber_band
	if speed > car_max_speed * ai_skill * ai_rubber_band and boost_timer <= 0.0:
		throttle = minf(throttle, 0.35)

	return { "throttle": throttle, "steer": steer, "brake": want_brake }

## Top speed on a slope: strong engines lose less uphill, everybody gains downhill.
static func grade_speed_factor(slope: float, accel: float) -> float:
	return 1.0 - slope * (clampf(0.55 * 24.0 / accel, 0.4, 0.8) if slope > 0.0 else 0.5)

func _simulate(delta: float, throttle: float, want_brake: bool, steer: float) -> void:
	braking_visual = want_brake
	if pony != "" and want_brake and speed < 2.5:
		want_brake = false # stands instead of walking backwards
		velocity = Vector3.ZERO
	# Balanced steering inertia: responsive turn-in with natural rally weight
	steer_inertia = lerpf(steer_inertia, steer, clampf(delta * 9.5, 0.0, 1.0))
	steer_visual = lerpf(steer_visual, steer_inertia, clampf(delta * 11.5, 0.0, 1.0))

	# Handle boost decay
	if boost_timer > 0.0:
		boost_timer -= delta
	else:
		boost_power = lerpf(boost_power, 0.0, delta * 5.0)

	# Natural steering slides + PROGRESSIVE brake-initiated drift (no sudden sideways snap!)
	var fwd := get_forward_vec()
	var fwd_speed := velocity.dot(fwd)
	var lat_speed_now := absf(velocity.dot(get_right_vec()))
	var steer_load := clampf((absf(steer_inertia) - 0.22) / 0.78, 0.0, 1.0) * clampf((fwd_speed - 9.5) / 16.0, 0.0, 1.0)

	var braking_in_turn: bool = (not airborne and want_brake and absf(steer) > 0.28 and fwd_speed > 12.5)
	if lift_drift:
		brake_drift_hold = 0.0
		drift_blend = move_toward(drift_blend, 0.9, delta * 4.0)
	elif braking_in_turn:
		if _lift_exit == 2: # braked out of it: a brake drift fills its own bar from zero
			drift_charge = 0.0
			drift_tier = 0
		_lift_exit = 0
		brake_drift_hold = 0.36
		drift_dir = signf(steer)
		drift_blend = move_toward(drift_blend, 1.0, delta * 2.2)
	elif brake_drift_hold > 0.0:
		brake_drift_hold = maxf(brake_drift_hold - delta, 0.0)
		if airborne or fwd_speed < 9.5:
			brake_drift_hold = 0.0
			drift_blend = move_toward(drift_blend, 0.0, delta * 3.5)
		elif absf(steer) > 0.18:
			# Gentle fade while still steering through the corner after releasing brake
			drift_blend = move_toward(drift_blend, 0.65, delta * 1.1)
		else:
			drift_blend = move_toward(drift_blend, 0.0, delta * 2.4)
	else:
		# Smoothly recover grip when off brake (unless still sliding hard from momentum)
		var target_rec: float = 0.28 if (not airborne and fwd_speed > 13.0 and lat_speed_now > 5.5 and absf(steer) > 0.25) else 0.0
		drift_blend = move_toward(drift_blend, target_rec, delta * 1.9)

	var natural_slide: bool = (not airborne and fwd_speed > 11.5 and (lat_speed_now > 4.6 or steer_load > 0.62))
	if drift_blend <= 0.34 and not lift_drift and not drifting:
		_lift_exit = 0
	var keep_drift: bool = not airborne and fwd_speed > (LIFT_END if lift_drift else 10.0) and drift_blend > 0.34 and _lift_exit == 0
	if keep_drift:
		if not drifting:
			drifting = true
			drift_dir = signf(steer) if absf(steer) > 0.1 else drift_dir
		if lift_drift: # only a car that really slides fills the bar
			drift_charge += delta * 1.15 * clampf(absf(_drift_angle()) / 0.30, 0.0, 1.0)
		else:
			drift_charge += delta * (0.70 + 0.55 * absf(steer)) * drift_blend
		var new_tier := 0
		if drift_charge >= TIER2_TIME:
			new_tier = 2
		elif drift_charge >= TIER1_TIME:
			new_tier = 1
		if new_tier > drift_tier:
			drift_tier = new_tier
			drift_tier_reached.emit(self, drift_tier)
	else:
		if drifting:
			if _lift_exit == 2:
				pass # not ended by the player
			elif drift_tier > 0 and is_player and not is_ai:
				var push: Array = DRIFT_PUSH[drift_tier - 1]
				if boost_timer <= 0.0:
					boost_share = DRIFT_SHARE
				boost_timer = maxf(boost_timer, push[0])
				velocity += get_forward_vec() * float(push[1])
			elif drift_tier == 2:
				trigger_boost(1.05, 1.34 * car_boost_mult)
			elif drift_tier == 1:
				trigger_boost(0.70, 1.22 * car_boost_mult)
			drifting = false
			drift_charge = 0.0
			drift_tier = 0
		elif natural_slide:
			drift_charge = minf(drift_charge + delta * 0.42, TIER1_TIME * 0.90)
		else:
			drift_charge = maxf(drift_charge - delta * 1.4, 0.0)

	# Progressive steering yaw (ZERO instant forced sideways kick on a light brake tap!)
	var speed_factor := clampf(absf(fwd_speed) / 16.0, 0.22, 1.0)
	var drift_turn_target := drift_dir * 0.18 + steer_inertia * 0.88
	var turn_input := lerpf(steer_inertia, drift_turn_target, drift_blend)
	var rev_sign := -1.0 if fwd_speed < -1.0 else 1.0
	var base_steer_mult := lerpf(1.0, 1.14, steer_load)
	var peak_drift_mult := lerpf(1.0, car_drift_steer_mult, 0.72)
	var air_steer_mult := 0.22 if airborne else lerpf(base_steer_mult, peak_drift_mult, drift_blend)
	if lift_drift: # the angle follows the steering and stops before the car spins round
		turn_input = steer_inertia
		turn_input *= clampf((0.26 + 0.38 * absf(steer_inertia) - _drift_angle() * signf(steer_inertia)) / 0.22, 0.0, 1.0)
	if damage != null and not airborne and not finished:
		turn_input = turn_input * damage.steer() + damage.drift_off()
	if not crashing:
		heading += turn_input * car_steer_rate * speed_factor * air_steer_mult * rev_sign * lerpf(1.0, wheel_load, 0.4) * delta
	if not airborne and not crashing and not finished and fwd_speed > 9.0 and not lift_drift:
		var slide: float = velocity.dot(get_right_vec())
		var tail: float = clampf((absf(slide) - TAIL_FROM) / 9.0, 0.0, 1.0) * lerpf(0.35, 1.0, throttle) * (0.5 + 0.55 * car_wheelspin_factor)
		if is_player and DriveAssist.is_enabled():
			tail *= 0.7
		_tail_yaw = lerpf(_tail_yaw, signf(slide) * tail * TAIL_YAW, clampf(delta * 5.0, 0.0, 1.0))
	else:
		_tail_yaw = move_toward(_tail_yaw, 0.0, delta * 4.0)
	heading += _tail_yaw * delta
	heading += spin_vel * delta
	spin_vel = lerpf(spin_vel, 0.0, clampf((2.2 if crashing else 6.2) * delta, 0.0, 1.0))

	fwd = get_forward_vec()
	var right := get_right_vec()

	# Surface zone detection driven by SurfaceTuning .tres resources (smooth blending, zero jitter!)
	var q_pre := track.query_ground(global_position, velocity, get_forward_vec())
	offtrack_level = track.query_surface_at(global_position, q_pre)
	var surf: SurfaceTuning = SurfaceCatalog.get_surface(offtrack_level)
	var target_spd_mult := surf.speed_mult
	var target_drag_add := surf.drag_add
	var target_grip_mult := surf.grip_mult
	var target_accel_mult := surf.accel_mult
	if offtrack_level == 4:
		if not airborne and speed > 9.0 and splash_cooldown <= 0.0:
			splash_cooldown = 0.28
			water_splashed.emit(self, clampf(speed / 30.0, 0.35, 1.0))
	elif offtrack_level == 5:
		if not airborne and speed > 6.5 and splash_cooldown <= 0.0 and prev_in_stream:
			splash_cooldown = 0.34
			water_splashed.emit(self, clampf(speed / 24.0, 0.45, 0.95))

	# Clean hysteretic river ENTER / EXIT sound events (zero repeating after leaving!)
	var in_stream_raw: bool = (offtrack_level == 5)
	if in_stream_raw:
		stream_exit_grace = 0.22
		if not prev_in_stream:
			prev_in_stream = true
			if not airborne and water_enter_cd <= 0.0:
				water_enter_cd = 1.1
				splash_cooldown = 0.42
				water_entered.emit(self, clampf(speed / 24.0, 0.45, 1.15))
	elif prev_in_stream:
		stream_exit_grace -= delta
		if stream_exit_grace <= 0.0:
			prev_in_stream = false
			if water_exit_cd <= 0.0:
				water_exit_cd = 1.1
				water_exited.emit(self, clampf(speed / 24.0, 0.40, 1.05))

	# Per-car offroad capability (Impreza 22B shines on gravel/sand/mud/water; Escort slides wilder!)
	if offtrack_level > 0:
		target_grip_mult *= car_offroad_grip
		target_spd_mult = minf(1.0, target_spd_mult * lerpf(1.0, car_offroad_grip, 0.28))

	if absf(float(q_pre["lateral"])) > float(q_pre["hw"]) + TrackBuilder.SHOULDER + 0.3: # off into the meadow
		target_spd_mult = minf(target_spd_mult, 0.5)
		target_drag_add += 0.5
		target_grip_mult *= 0.8

	if pony != "": # mud, ice and water are no trouble for it
		target_spd_mult = 1.0
		target_drag_add = 0.0
		target_grip_mult = 1.0
		target_accel_mult = 1.0
	var blend_r: float = clampf(delta * 6.5, 0.0, 1.0)
	if damage != null:
		target_grip_mult *= damage.grip()
		target_accel_mult *= damage.accel()
		target_spd_mult *= damage.top_speed()
		target_drag_add += damage.drag()
	smooth_speed_mult = lerpf(smooth_speed_mult, target_spd_mult, blend_r)
	smooth_drag_add = lerpf(smooth_drag_add, target_drag_add, blend_r)
	smooth_grip_mult = lerpf(smooth_grip_mult, target_grip_mult, blend_r)
	smooth_accel_mult = lerpf(smooth_accel_mult, target_accel_mult, blend_r)

	# Acceleration & top speed
	# Mountain roads climb all the time: there the car is geared for it, ramps are felt but do not choke it
	var max_spd := car_max_speed * (ai_skill * ai_rubber_band if is_ai else 1.0) * grade_speed_factor(grade * (CLIMB_LOSS if track.is_climb() else 1.0), car_accel)
	if boost_timer > 0.0:
		max_spd *= lerpf(1.0, maxf(boost_power, 1.25), boost_share)
		if boost_share >= 1.0:
			smooth_speed_mult = maxf(smooth_speed_mult, 0.88)
	else:
		max_spd *= smooth_speed_mult
	if pony != "":
		max_spd = minf(car_max_speed * (1.25 if boost_timer > 0.0 else 1.0), _brain.limit)

	if not airborne:
		var accel_val := car_accel * (1.0 + 0.55 * boost_share if boost_timer > 0.0 else 1.0) * smooth_accel_mult * clampf(wheel_load, 0.5, 1.0)
		if track.is_climb():
			accel_val *= lerpf(CLIMB_PUNCH, 1.0, clampf(fwd_speed / 24.0, 0.0, 1.0))
		if throttle > 0.01:
			velocity += fwd * (throttle * accel_val * delta)
		if want_brake:
			if fwd_speed > 2.5:
				# Smoothly ease braking force only as drift builds up (so short taps slow cleanly!)
				var brk_mult := lerpf(1.0, 0.56, drift_blend)
				velocity -= fwd * (car_brake * brk_mult * clampf(wheel_load, 0.35, 1.2) * delta)
			else:
				velocity -= fwd * (car_accel * 0.72 * delta)
		if boost_timer > 0.0:
			velocity += fwd * (24.0 * car_boost_mult * boost_share * delta)

		# Launch wheelspin (scaled per car: wild Escort RWD / Quattro turbo chirp vs grippy Impreza AWD!)
		var target_ws := 0.0
		if controls_enabled and not want_brake and throttle > 0.35 and fwd_speed < 14.0 and fwd_speed > -1.0:
			var loose_mult := surf.wheelspin_mult
			target_ws = clampf(1.0 - fwd_speed / 13.5, 0.0, 1.0) * throttle * car_wheelspin_factor * loose_mult
		wheelspin = lerpf(wheelspin, target_ws, clampf(delta * 13.0, 0.0, 1.0))
		if wheelspin > 0.35 and fwd_speed < 8.5 and car_wheelspin_factor >= 0.95 and not crashing:
			spin_vel += sin(Time.get_ticks_msec() * 0.021 + float(car_index) * 1.9) * wheelspin * 0.95 * delta

		# Smooth progressive grip curve (no abrupt snap from asphalt grip to deep slide!)
		var lat_spd := velocity.dot(right)
		var base_grip := lerpf(lerpf(3.9, 1.85, steer_load), 1.45, drift_blend)
		var grip := base_grip * smooth_grip_mult * wheel_load * (1.0 - SLIP_GRIP * slip)
		var cur_fwd := velocity.dot(fwd)
		if lift_drift:
			grip = 2.5 * smooth_grip_mult * wheel_load
			var keep: float = lat_spd * lat_spd * (1.0 - exp(-2.0 * grip * delta)) * 0.75 # sliding round the bend costs little speed
			cur_fwd = sqrt(cur_fwd * cur_fwd + keep) if cur_fwd > 0.0 else cur_fwd
		lat_spd *= exp(-grip * delta)
		var drag := (0.42 if throttle > 0.01 else 1.85) + smooth_drag_add + drift_blend * 0.14
		if steer_load > 0.35 and drift_blend < 0.2:
			drag += steer_load * 0.10
		cur_fwd *= exp(-drag * delta)
		cur_fwd = clampf(cur_fwd, -REVERSE_SPEED * smooth_speed_mult, max_spd)
		velocity = fwd * cur_fwd + right * lat_spd
	else:
		# Subtle air control drag
		wheelspin = lerpf(wheelspin, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity = velocity.lerp(velocity * 0.99, delta)

	# Hold car rock-solid on the start line (wait/lights) so it NEVER rolls backward on hills!
	if not controls_enabled and not finished and not crashing and not airborne:
		velocity = Vector3.ZERO
		speed = 0.0
		wheelspin = lerpf(wheelspin, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	# Integrate horizontal motion (remember exact previous XZ for deterministic ramp face checks!)
	_prev_pos_xz = Vector2(global_position.x, global_position.z)
	global_position.x += velocity.x * delta
	global_position.z += velocity.z * delta
	speed = Vector2(velocity.x, velocity.z).length()

	# Solid wall physics (you CAN jump clean over the 1.05m wall, then crash & respawn!)
	var q := track.query_ground(global_position, velocity, get_forward_vec())
	var q_pos := q["pos"] as Vector3
	var q_nor := q["normal"] as Vector3
	var q_lat := float(q["lateral"])
	lane_lat = q_lat
	var q_slope := float(q.get("slope", 0.0))
	var barrier := float(q["barrier"])
	var max_lat := barrier - 1.15
	var wall_top_y := q_pos.y + 1.15

	# Slopes: gravity pulls along the road, crests take weight off the wheels, dips press the car down.
	# Never roll away at the start or while parked off-throttle (only minimal creep on steep grades).
	var q_tan := q["tan"] as Vector3
	var road_speed: float = velocity.dot(q_tan)
	grade = q_slope * get_forward_vec().dot(q_tan)
	var load_now: float = 1.0 + road_speed * road_speed * float(q["vcurv"]) / GRAVITY
	wheel_load = lerpf(wheel_load, clampf(load_now, 0.35, 1.35), clampf(delta * 14.0, 0.0, 1.0))
	slip = lerpf(slip, clampf(float(q.get("slip", 0.0)) * (1.7 - 0.55 * car_offroad_grip), 0.0, 1.0), clampf(delta * 7.0, 0.0, 1.0))
	if pony == "" and controls_enabled and not finished and not airborne and not crashing and absf(q_slope) > 0.004:
		if throttle > 0.01 or speed > 2.2:
			velocity -= q_tan * (q_slope * SLOPE_PULL * (CLIMB_LOSS if track.is_climb() else 1.0) * delta)
		elif absf(grade) > 0.16:
			velocity -= q_tan * (q_slope * 2.2 * delta)
		else:
			velocity *= exp(-8.0 * delta)
		if slip > 0.01 and speed > 6.0: # the tail goes down the slope, and out of the bend when steering
			spin_vel += slip * (steer_visual * SLIP_STEER - clampf(float(q.get("tilt", 0.0)) * 3.0, -1.0, 1.0) * SLIP_TAIL) * clampf(speed / 24.0, 0.0, 1.0) * delta
		if float(q["bank"]) != 0.0:
			velocity -= q_nor * (float(q["bank"]) * GRAVITY * 1.4 * delta) # banked bends carry the car

	if absf(q_lat) > barrier + 0.35:
		over_wall = true
	elif absf(q_lat) < max_lat - 0.5:
		over_wall = false

	if absf(q_lat) > max_lat and not over_wall and float(q["open"]) < TrackBuilder.OPEN_FROM:
		if height_y > wall_top_y and airborne:
			# Cleared the retaining wall in mid-air -> keep flying over instead of snagging!
			over_wall = true
		else:
			var sign_l := signf(q_lat)
			var clamped_pos: Vector3 = (q["pos"] as Vector3) + q_nor * (sign_l * max_lat)
			global_position.x = clamped_pos.x
			global_position.z = clamped_pos.z
			var vn := velocity.dot(q_nor) * sign_l
			if vn > 0.0:
				var impact_spd: float = vn
				# Elastic recoil + realistic energy loss along the concrete barrier
				velocity -= q_nor * (sign_l * vn * 1.42)
				velocity *= clampf(0.94 - impact_spd * 0.015, 0.56, 0.92)
				if impact_spd > 5.5 and wall_bump_cooldown <= 0.0:
					var severe: bool = impact_spd >= 16.5 and not crashing
					var bounce_imp := -q_nor * (sign_l * minf(impact_spd * 0.28, 6.0))
					hit_kind = "wall"
					hit_force = impact_spd / 16.0
					apply_impact(bounce_imp, clampf(impact_spd / 14.0, 0.25, 1.3), severe, false)
				if drifting and impact_spd > 7.5:
					drifting = false
					_end_lift(2)
					drift_charge = 0.0
					drift_tier = 0

	# Solid checkpoint post collisions (exact world XZ matching TrackBuilder.collision_posts!)
	if pony == "" and not over_wall and not track.collision_posts.is_empty():
		var car_col_r: float = 1.08
		for post_d: Dictionary in track.collision_posts:
			var pp: Vector3 = post_d["pos"]
			var pr: float = float(post_d["radius"])
			var ph: float = float(post_d["height"])
			if (height_y - pp.y) > ph + 0.3:
				continue
			var dx_p: float = global_position.x - pp.x
			var dz_p: float = global_position.z - pp.z
			var min_d: float = car_col_r + pr
			var dist_sq_p: float = dx_p * dx_p + dz_p * dz_p
			if dist_sq_p < min_d * min_d:
				var dist_p: float = sqrt(maxf(dist_sq_p, 0.0001))
				var push_n := Vector3(dx_p / dist_p, 0.0, dz_p / dist_p)
				global_position.x = pp.x + push_n.x * min_d
				global_position.z = pp.z + push_n.z * min_d
				var vn_p: float = velocity.dot(push_n)
				if vn_p < 0.0:
					var imp_p: float = -vn_p
					velocity -= push_n * (vn_p * 1.48)
					velocity *= clampf(0.86 - imp_p * 0.015, 0.45, 0.85)
					if imp_p > 3.5 and wall_bump_cooldown <= 0.0:
						var severe_p: bool = imp_p >= 14.0 and not crashing
						hit_kind = str(post_d.get("hit", "wall"))
						hit_force = imp_p / 14.0
						apply_impact(push_n * minf(imp_p * 0.38, 8.0), clampf(imp_p / 11.0, 0.35, 1.45), severe_p, false)
					if drifting and imp_p > 6.5:
						drifting = false
						_end_lift(2)
						drift_charge = 0.0
						drift_tier = 0

	# Knockable barrels & tire stacks (scatter dramatically on hit with tiny car bump!)
	if not over_wall and not track.knockables.is_empty():
		var car_kp_r: float = 1.18
		for k_d: Dictionary in track.knockables:
			if bool(k_d["hit"]):
				continue
			var kp: Vector3 = k_d["pos"]
			var kr: float = float(k_d["radius"])
			var dx_k: float = kp.x - global_position.x
			var dz_k: float = kp.z - global_position.z
			var md_k: float = car_kp_r + kr
			if dx_k * dx_k + dz_k * dz_k < md_k * md_k:
				k_d["hit"] = true
				var pdir := Vector3(dx_k, 0.0, dz_k).normalized()
				var hit_spd: float = maxf(speed, 7.0)
				k_d["vel"] = (pdir * 0.55 + (velocity.normalized() if speed > 1.0 else pdir) * 0.75) * (hit_spd * 0.85) + Vector3(0.0, randf_range(3.6, 6.4), 0.0)
				k_d["ang_vel"] = Vector3(randf_range(-9.0, 9.0), randf_range(-8.0, 8.0), randf_range(-9.0, 9.0))
				if pony == "":
					velocity *= 0.985 if k_d["light"] else 0.94
				if wall_bump_cooldown <= 0.0:
					hit_kind = str(k_d["kind"])
					hit_force = speed / 28.0
					apply_impact(-pdir * 0.8, 0.22, false, false)

	# Boost pads (only inside the track!)
	if not airborne and not over_wall and not crashing and not finished and boost_pad_cooldown <= 0.0:
		var bp := track.query_boost_pad(global_position)
		if bp["hit"]:
			boost_pad_cooldown = 0.65
			trigger_boost(1.05, 1.46)
			velocity += (bp["dir"] as Vector3) * 10.0

	# ==========================================================================
	# RAMP PHYSICS: Speed-proportional concave kicker + SOLID vertical side/rear walls!
	# Uses exact analytical previous->current ramp-local coordinates (zero jitter/snags!)
	# synced millimeter-exact with the Jolt 3D StaticBody3D concave mesh on Layer 2.
	# ==========================================================================
	# Sample EXACT 4-wheel ground plane so pitch, roll & height match EVERY slope, crest, dip & drift!
	var gp_now := _sample_ground_plane(global_position, heading + visual_slip, over_wall)
	var terrain_floor: float = float(gp_now["y"])
	var gp_blend: float = 1.0 - exp(-18.0 * delta)
	_shadow_slope_pitch = lerpf(_shadow_slope_pitch, float(gp_now["pitch"]), gp_blend)
	if not airborne:
		_road_pitch = lerpf(_road_pitch, float(gp_now["pitch"]), gp_blend)
		_road_roll = lerpf(_road_roll, float(gp_now["roll"]), gp_blend)
	else:
		_road_pitch = lerpf(_road_pitch, 0.0, 1.0 - exp(-4.0 * delta))
		_road_roll = lerpf(_road_roll, 0.0, 1.0 - exp(-4.0 * delta))
	var on_deck_now := false
	var deck_y_now: float = terrain_floor
	var deck_normal_now: Vector3 = Vector3.UP
	var launched_this_frame := false
	var launch_vy: float = 0.0
	var pad_lat := 0.96
	var pad_rear := 1.02

	if not over_wall:
		for ramp_d: Dictionary in track.ramps:
			var rpos: Vector3 = ramp_d["pos"]
			var rtan: Vector3 = ramp_d["tan"]
			var rnor: Vector3 = ramp_d["normal"]
			var rlen: float = float(ramp_d["length"])
			var rh: float = float(ramp_d["height"])
			var half_l: float = rlen * 0.5
			var half_w: float = float(ramp_d["width"]) * 0.5

			var cur_rel := Vector3(global_position.x - rpos.x, 0.0, global_position.z - rpos.z)
			var prev_rel := Vector3(_prev_pos_xz.x - rpos.x, 0.0, _prev_pos_xz.y - rpos.z)
			var cur_along: float = cur_rel.dot(rtan)
			var cur_lat: float = cur_rel.dot(rnor)
			var prev_along: float = prev_rel.dot(rtan)
			var prev_lat: float = prev_rel.dot(rnor)

			var u_here: float = clampf((cur_along + half_l) / rlen, 0.0, 1.0)
			var deck_h_here: float = rh * u_here * u_here
			var deck_world_y: float = TrackBuilder.ROAD_Y + deck_h_here

			var was_on_this_ramp: bool = (_on_3d_ramp and _active_ramp.get("s", -1.0) == ramp_d.get("s", -2.0))

			# 1. Already riding on the curved deck -> check forward launch lip OR sideways drop-off!
			if was_on_this_ramp and not airborne:
				if cur_along > half_l:
					# Crossed the launch lip! Vertical launch speed strictly proportional to forward approach speed!
					var v_along: float = maxf(velocity.dot(rtan), 0.0)
					var exit_slope: float = (2.0 * rh) / rlen # exact derivative of h(u)=H*u^2 at u=1 (~0.305)
					launch_vy = v_along * exit_slope
					launched_this_frame = true
					_on_3d_ramp = false
					on_ramp_prev = false
					_active_ramp = {}
					break
				elif absf(cur_lat) > half_w + 0.12:
					# Drove sideways off the elevated deck edge -> drop naturally with gravity
					airborne = true
					vert_vel = 0.0
					_on_3d_ramp = false
					on_ramp_prev = false
					_active_ramp = {}
					break
				elif cur_along < -half_l:
					# Rolled cleanly back off the 0° entry toe
					_on_3d_ramp = false
					on_ramp_prev = false
					_active_ramp = {}
					break
				else:
					on_deck_now = true
					deck_y_now = deck_world_y
					var slope_tan: float = (2.0 * rh * u_here) / rlen
					deck_normal_now = (Vector3.UP - rtan * slope_tan).normalized()
					_active_ramp = ramp_d
					break

			# 2. Check solid VERTICAL side walls & VERTICAL rear wall collision when below the deck!
			var in_solid_box: bool = (cur_along >= -half_l + 0.25 and cur_along <= half_l + pad_rear and absf(cur_lat) <= half_w + pad_lat)
			if in_solid_box:
				var is_above_deck: bool = (height_y >= deck_world_y - 0.16)
				# Low smooth front entry toe (never blocks driving straight onto the ramp!)
				var crossed_front_entry: bool = (prev_along <= -half_l + 0.35 and absf(cur_lat) <= half_w + 0.05)
				if is_above_deck or crossed_front_entry:
					if cur_along <= half_l and absf(cur_lat) <= half_w:
						# Landed on top of or smoothly entered onto the curved deck!
						on_deck_now = true
						deck_y_now = deck_world_y
						var slope_tan_e: float = (2.0 * rh * u_here) / rlen
						deck_normal_now = (Vector3.UP - rtan * slope_tan_e).normalized()
						_active_ramp = ramp_d
						break
				else:
					# Below deck height -> SOLID VERTICAL WALL COLLISION! Determine exact face hit:
					var hit_rear: bool = (prev_along > half_l + pad_rear - 0.25)
					var hit_left: bool = (prev_lat < -(half_w + pad_lat - 0.25))
					var hit_right: bool = (prev_lat > (half_w + pad_lat - 0.25))

					# Fallback if somehow spawned/pushed deep inside: eject to nearest vertical face!
					if not hit_rear and not hit_left and not hit_right:
						var d_rear: float = absf((half_l + pad_rear) - cur_along)
						var d_left: float = absf(cur_lat - (-(half_w + pad_lat)))
						var d_right: float = absf((half_w + pad_lat) - cur_lat)
						if d_rear <= d_left and d_rear <= d_right:
							hit_rear = true
						elif d_left <= d_right:
							hit_left = true
						else:
							hit_right = true

					if hit_rear:
						var out_r: Vector3 = rpos + rtan * (half_l + pad_rear + 0.02) + rnor * cur_lat
						global_position.x = out_r.x
						global_position.z = out_r.z
						var vr: float = velocity.dot(rtan)
						if vr < 0.0:
							var imp_r: float = absf(vr)
							velocity -= rtan * (vr * 1.42)
							velocity *= clampf(0.92 - imp_r * 0.015, 0.56, 0.90)
							if imp_r > 4.5 and wall_bump_cooldown <= 0.0:
								hit_kind = "wood"
								hit_force = imp_r / 16.0
								apply_impact(rtan * minf(imp_r * 0.30, 5.5), clampf(imp_r / 14.0, 0.28, 1.25), imp_r >= 16.5 and not crashing, false)
					elif hit_left:
						var out_l: Vector3 = rpos + rtan * cur_along + rnor * (-(half_w + pad_lat + 0.02))
						global_position.x = out_l.x
						global_position.z = out_l.z
						var vl: float = velocity.dot(-rnor)
						if vl < 0.0:
							var imp_l: float = absf(vl)
							velocity += rnor * (vl * 1.42)
							velocity *= clampf(0.92 - imp_l * 0.015, 0.58, 0.92)
							if imp_l > 4.5 and wall_bump_cooldown <= 0.0:
								hit_kind = "wood"
								hit_force = imp_l / 16.0
								apply_impact(-rnor * minf(imp_l * 0.30, 5.5), clampf(imp_l / 14.0, 0.28, 1.25), imp_l >= 16.5 and not crashing, false)
					elif hit_right:
						var out_ri: Vector3 = rpos + rtan * cur_along + rnor * (half_w + pad_lat + 0.02)
						global_position.x = out_ri.x
						global_position.z = out_ri.z
						var vri: float = velocity.dot(rnor)
						if vri < 0.0:
							var imp_ri: float = absf(vri)
							velocity -= rnor * (vri * 1.42)
							velocity *= clampf(0.92 - imp_ri * 0.015, 0.58, 0.92)
							if imp_ri > 4.5 and wall_bump_cooldown <= 0.0:
								hit_kind = "wood"
								hit_force = imp_ri / 16.0
								apply_impact(rnor * minf(imp_ri * 0.30, 5.5), clampf(imp_ri / 14.0, 0.28, 1.25), imp_ri >= 16.5 and not crashing, false)
					break

	var target_ground: float = terrain_floor
	if launched_this_frame:
		airborne = true
		vert_vel = launch_vy
		prev_ramp_normal = Vector3.UP
		# Subtle satisfying jump cue only when fast enough for real air!
		if launch_vy >= 2.8:
			jumped.emit(self)
	elif not over_wall and on_deck_now and not airborne:
		target_ground = maxf(terrain_floor, deck_y_now)
		height_y = target_ground
		vert_vel = 0.0
		_on_3d_ramp = true
		on_ramp_prev = true
		prev_ramp_normal = deck_normal_now
	elif not airborne and not over_wall and not crashing and load_now < -0.08 and road_speed > 20.0:
		# Too fast over a crest: the road falls away quicker than the car
		airborne = true
		vert_vel = road_speed * q_slope
		_took_off = global_position
		if q.has("rise"): # open dunes: the last metres of the ramp count, and light vehicles fly higher
			vert_vel = road_speed * maxf(q_slope, float(q["rise"])) * (car_hop if float(q["rise"]) > 0.0 else 1.0)
		if load_now < -0.3 and pony == "":
			jumped.emit(self)
	elif airborne:
		vert_vel -= GRAVITY * delta
		height_y += vert_vel * delta
		var floor_h: float = maxf(terrain_floor, deck_y_now) if (not over_wall and on_deck_now) else terrain_floor
		if height_y <= floor_h:
			height_y = floor_h
			var hit_speed: float = absf(vert_vel - road_speed * q_slope) # landing on a descent is softer
			var impact := clampf(hit_speed / 14.0, 0.1, 1.0)
			if crashing and absf(vert_vel) > 5.0:
				vert_vel = absf(vert_vel) * 0.36
				velocity *= 0.72
				tumble_pitch_vel *= 0.55
				tumble_roll_vel *= 0.55
				if _crash_sparks:
					_crash_sparks.restart()
					_crash_sparks.emitting = true
				landed.emit(self, impact)
			else:
				vert_vel = 0.0
				airborne = false
				jump_len = Vector2(global_position.x - _took_off.x, global_position.z - _took_off.z).length()
				_on_3d_ramp = on_deck_now
				on_ramp_prev = on_deck_now
				prev_ramp_normal = deck_normal_now if on_deck_now else Vector3.UP
				squash_y = 1.0 - impact * 0.26
				if damage != null and not finished:
					damage.land(impact, track.is_open_field)
				if impact > 0.28:
					landed.emit(self, impact)
				if over_wall:
					hit_kind = "fall"
					apply_impact(Vector3.ZERO, 0.95, true, true)
	else:
		_on_3d_ramp = false
		_active_ramp = {}
		prev_ramp_normal = Vector3.UP
		if not over_wall:
			height_y += road_speed * q_slope * delta # keep up with steep roads instead of lagging behind
		height_y = lerpf(height_y, target_ground, 1.0 - exp(-18.0 * delta))
		if over_wall and not crashing:
			hit_kind = "fall"
			apply_impact(Vector3.ZERO, 0.85, true, true)

	ground_y = maxf(terrain_floor, deck_y_now) if (not over_wall and on_deck_now) else terrain_floor
	global_position.y = height_y

	# Visual slip / body roll / pitch (or dramatic tumbling during a crash!)
	if crashing:
		body_pitch += tumble_pitch_vel * delta
		body_roll += tumble_roll_vel * delta
		tumble_pitch_vel = lerpf(tumble_pitch_vel, 0.0, clampf(delta * 2.1, 0.0, 1.0))
		tumble_roll_vel = lerpf(tumble_roll_vel, 0.0, clampf(delta * 2.1, 0.0, 1.0))
		velocity *= clampf(1.0 - delta * 2.4, 0.0, 1.0)
	else:
		# Smoothly damped slip angle scaling proportionally with real drift_blend (zero snap!)
		var lat_v_vis: float = velocity.dot(get_right_vec())
		var target_slip := 0.0
		if absf(lat_v_vis) > 0.75:
			target_slip = clampf(-lat_v_vis * 0.020, -0.36, 0.36)
		target_slip = clampf(target_slip + drift_dir * 0.14 * drift_blend, -0.42, 0.42)
		visual_slip = lerpf(visual_slip, target_slip, 1.0 - exp(-6.8 * delta))

		var target_pitch := 0.0
		if airborne:
			target_pitch = clampf(vert_vel * 0.042, -0.35, 0.38)
		elif _on_3d_ramp:
			# Real signed slope pitch from hit normal projected onto car forward vector!
			var slope_fwd_proj: float = -prev_ramp_normal.dot(get_forward_vec())
			target_pitch = clampf(asin(clampf(slope_fwd_proj, -0.7, 0.7)), -0.35, 0.35)
		else:
			if throttle > 0.1 and not want_brake:
				target_pitch = 0.048 if boost_timer > 0.0 else (0.026 + wheelspin * 0.028)
			elif want_brake:
				target_pitch = -0.048
		body_pitch = lerpf(body_pitch, target_pitch, 1.0 - exp(-8.0 * delta))

		var target_roll := clampf(-turn_input * (speed / MAX_SPEED) * 0.165, -0.18, 0.18)
		if airborne:
			target_roll *= 0.25
		body_roll = lerpf(body_roll, target_roll, clampf(delta * 7.6, 0.0, 1.0))
	squash_y = lerpf(squash_y, 1.0, clampf(delta * 9.8, 0.0, 1.0))

func set_revving_at_line(throttle_amt: float, delta: float) -> void:
	# Subtle authentic launch-line engine rev tremble + exhaust/tire puffs during red lights!
	var thr: float = clampf(throttle_amt, 0.0, 1.0)
	_exhaust.update_at_line(thr)
	var vib: float = sin(Time.get_ticks_msec() * 0.055) * 0.012 * thr
	body_pitch = lerpf(body_pitch, thr * 0.032 + vib, clampf(delta * 14.0, 0.0, 1.0))
	squash_y = lerpf(squash_y, 1.0 - thr * 0.025 + vib * 0.5, clampf(delta * 14.0, 0.0, 1.0))
	if _body_node:
		_body_node.rotation.x = body_pitch
		var inv_sq: float = 1.0 / sqrt(maxf(squash_y, 0.5))
		_body_node.scale = Vector3(inv_sq, squash_y, inv_sq)
	if _smoke_l and _smoke_r:
		var puff: bool = thr > 0.35
		_smoke_l.emitting = puff
		_smoke_r.emitting = puff
		if puff:
			_smoke_l.color = Color(0.84, 0.82, 0.78, 0.32 * thr)
			_smoke_r.color = Color(0.84, 0.82, 0.78, 0.32 * thr)

func trigger_boost(duration: float, power: float, impulse_kick: float = 8.5) -> void:
	boost_timer = maxf(boost_timer, duration)
	boost_share = 1.0
	boost_power = maxf(boost_power, power)
	velocity += get_forward_vec() * impulse_kick
	squash_y = 0.88
	boosted.emit(self, power)

func _pass_checkpoint() -> void:
	track.checkpoints[next_checkpoint]["passed"] = true
	checkpoint_splits.append(race_time)
	next_checkpoint += 1
	track.update_checkpoint_visuals(next_checkpoint)
	checkpoint_passed.emit(self, next_checkpoint, track.checkpoints.size(), race_time)

## Open country: only the gates count, in their order. The way in between is free, so there is no wrong way either.
func _update_open_field(delta: float) -> void:
	var dunes := track as DuneTrack
	prev_s = current_s
	wrong_way = false
	_safe_t += delta
	if _safe_t > 1.2 and not airborne and not crashing and not over_wall and speed > 4.0:
		_safe_t = 0.0
		_safe_pos = _safe_next
		_safe_next = global_position
	if not finished and controls_enabled and dunes.is_through(global_position, next_checkpoint):
		if next_checkpoint < track.checkpoints.size():
			_pass_checkpoint()
		else:
			finished = true
			finished_race.emit(self, race_time)
	if is_ai and not finished and float(track._query_line(global_position)["s"]) > dunes.gate_s[next_checkpoint if next_checkpoint < dunes.gates.size() else -1] + 14.0:
		_set_safe(track.sample_at_s(dunes.gate_s[next_checkpoint] - 30.0)["pos"]) # missed a gate
		reset_to_track(true)
	current_s = float(track._query_line(global_position)["s"]) if is_ai else dunes.field_progress(global_position, next_checkpoint)
	total_progress = current_s

func _update_progress(delta: float) -> void:
	if track.is_open_field:
		_update_open_field(delta)
		return
	var q := track.query_closest(global_position)
	prev_s = current_s
	current_s = float(q["s"])
	joker_s = float(q.get("js", -1.0))
	# At the split and where the roads meet again both still overlap
	on_joker = q.has("js") and float(q["main_d2"]) > 100.0
	if on_joker and not _joker_counted and absf(float(q["js"]) / track.joker.total_length - 0.5) < 0.12:
		_joker_counted = true
		joker_count += 1
		joker_taken.emit(self)
	elif not on_joker and (current_s < track.joker_from or current_s > track.joker_to):
		_joker_counted = false

	if track.is_rally_stage:
		# Sequential A -> B Checkpoint progression!
		if next_checkpoint < track.checkpoints.size():
			var cp: Dictionary = track.checkpoints[next_checkpoint]
			var cp_s: float = float(cp["s"])
			if current_s >= cp_s and not finished:
				_pass_checkpoint()
		elif current_s >= track.total_length - 3.5 and not finished and controls_enabled:
			finished = true
			finished_race.emit(self, race_time)
		total_progress = current_s
		var fwd_r := get_forward_vec()
		wrong_way = (fwd_r.dot(q["tan"] as Vector3) < -0.45 and speed > 4.0 and not finished and controls_enabled)
		return

	if finished:
		wrong_way = false
		return

	var frac := current_s / track.total_length

	# Sector checkpoint tracking prevents reverse-crossing exploits
	if frac > 0.22 and frac < 0.45 and max_sector_reached == 0:
		max_sector_reached = 1
	elif frac > 0.48 and frac < 0.72 and max_sector_reached == 1:
		max_sector_reached = 2
	elif frac > 0.74 and frac < 0.96 and max_sector_reached == 2:
		max_sector_reached = 3

	# Detect forward Start/Finish crossing
	if prev_s > track.total_length * 0.78 and current_s < track.total_length * 0.22 and max_sector_reached >= 2:
		var lt := race_time - lap_start_time
		lap_times.append(lt)
		if lt < best_lap_time:
			best_lap_time = lt
		lap_start_time = race_time
		max_sector_reached = 0
		var completed_lap := lap
		lap += 1
		if completed_lap >= total_laps:
			finished = true
			_cool_speed = speed
			finished_race.emit(self, race_time)
		else:
			lap_completed.emit(self, lap, lt)

	# Continuous total progress metric for real-time race standings
	var effective_s := current_s
	if lap == 1 and max_sector_reached == 0 and current_s > track.total_length * 0.65:
		effective_s = current_s - track.total_length
	total_progress = float(lap - 1) * track.total_length + effective_s

	# Wrong way indicator
	var fwd := get_forward_vec()
	var align := fwd.dot(q["tan"] as Vector3)
	wrong_way = (align < -0.35 and speed > 4.0 and not finished and controls_enabled)

func _update_visuals(delta: float) -> void:
	# Subtle blink while briefly protected after respawning
	if respawn_blink_timer > 0.0:
		_visual_root.visible = int(respawn_blink_timer * 14.0) % 2 == 0
	else:
		_visual_root.visible = true

	_visual_root.rotation = Vector3(_road_pitch, heading + visual_slip, _road_roll)
	_body_node.rotation.x = body_pitch
	if pony != "":
		_rig.animate(delta, speed, airborne)
		_body_node.rotation.x = 0.0 if not airborne else body_pitch
		if _fire != null:
			if speed > 5.0 and not airborne and not SurfaceCatalog.get_surface(offtrack_level).is_water:
				_fire.burn(Vector3(global_position.x, ground_y, global_position.z) - get_forward_vec() * 0.9, get_right_vec(), clampf(speed / 30.0, 0.45, 1.1))
			else:
				_fire.lift()
	if two_wheels:
		_lean = lerpf(_lean, 1.0 if crashing else -5.0, 1.0 - exp(-9.0 * delta))
	_body_node.rotation.z = body_roll * _lean if crashing else clampf(body_roll * _lean, -0.62, 0.62)
	if pony != "" and not crashing:
		_body_node.rotation.z = _brain.lean
	var inv_sq := 1.0 / sqrt(maxf(squash_y, 0.5))
	_body_node.scale = Vector3(inv_sq, squash_y, inv_sq)

	# Keep shadow FULLY grounded & aligned to true 3D road slope plane beneath all 4 wheels!
	var air_h := maxf(height_y - ground_y, 0.0)
	_shadow_disc.global_position = Vector3(global_position.x, ground_y + 0.026, global_position.z)
	_shadow_disc.rotation = Vector3(_shadow_slope_pitch, heading + visual_slip, _road_roll)
	var sh_scale := clampf(1.0 - air_h * 0.08, 0.55, 1.0)
	_shadow_disc.scale = Vector3((0.45 if two_wheels else (0.50 if pony != "" else 0.98)) * sh_scale, 1.0, (1.05 if two_wheels else (0.95 if pony != "" else 1.62 * maxf(1.0, (car_rear_z - car_front_z) / 2.7))) * sh_scale)

	if _label_marker:
		_label_marker.position.y = 3.25 + sin(Time.get_ticks_msec() * 0.006) * 0.25
		_label_marker.rotation.y += delta * 2.4

	# Wheel spin & front steering (tires spin rapidly faster than road speed during launch wheelspin!)
	var eff_spin_spd: float = speed + wheelspin * 22.0
	wheel_spin -= (eff_spin_spd / 0.35) * delta
	for i in range(_wheels.size()):
		_wheels[i].rotation.x = wheel_spin
	for p in _front_pivots:
		p.rotation.y = steer_visual * 0.35

	# Dedicated dust vs speed-dependent lateral water spray emitters (puddles AND streams!)
	var vis_surf: SurfaceTuning = SurfaceCatalog.get_surface(offtrack_level)
	var in_water: bool = vis_surf.is_water and not airborne and (speed > 4.0 or wheelspin > 0.25)
	_splash_l.emitting = in_water
	_splash_r.emitting = in_water
	if in_water:
		var spd_f: float = clampf(speed / 26.0, 0.30, 1.45)
		var stream_boost: float = 1.25 if offtrack_level == 5 else 1.0
		var v_scale: float = spd_f * stream_boost
		_splash_l.direction = Vector3(-0.98 - spd_f * 0.42, 0.68 + spd_f * 0.38, 0.20)
		_splash_r.direction = Vector3( 0.98 + spd_f * 0.42, 0.68 + spd_f * 0.38, 0.20)
		_splash_l.initial_velocity_min = 3.2 * v_scale
		_splash_l.initial_velocity_max = 6.4 * v_scale
		_splash_r.initial_velocity_min = 3.2 * v_scale
		_splash_r.initial_velocity_max = 6.4 * v_scale
		_splash_l.scale_amount_min = 0.40 + spd_f * 0.22
		_splash_l.scale_amount_max = 1.05 + spd_f * 0.55
		_splash_r.scale_amount_min = 0.40 + spd_f * 0.22
		_splash_r.scale_amount_max = 1.05 + spd_f * 0.55

	var is_spinning: bool = wheelspin > 0.16 and not airborne
	var is_sliding: bool = drifting or absf(velocity.dot(get_right_vec())) > 3.6
	var show_smoke := (is_sliding or is_spinning or (offtrack_level in [1, 2, 3, 6, 7, 10, 11, 12, 13, 14] and speed > 6.5) or crashing) and (not in_water) and (not airborne or crashing) and (speed > 6.5 or is_spinning)
	var target_dust_col := vis_surf.dust_color
	# Smoothly blend new dust puff color over time (old puffs keep the color they spawned with!)
	current_dust_col = current_dust_col.lerp(target_dust_col, 1.0 - exp(-2.6 * delta))
	if _use_gpu_dust and _gpu_smoke_l != null and _gpu_smoke_r != null:
		_smoke_l.emitting = false
		_smoke_r.emitting = false
		_gpu_smoke_l.emitting = show_smoke
		_gpu_smoke_r.emitting = show_smoke
		(_gpu_smoke_l.process_material as ParticleProcessMaterial).color = current_dust_col
		(_gpu_smoke_r.process_material as ParticleProcessMaterial).color = current_dust_col
	else:
		_smoke_l.emitting = show_smoke
		_smoke_r.emitting = show_smoke
		_smoke_l.color = current_dust_col
		_smoke_r.color = current_dust_col
	var show_sparks := drifting and not airborne and drift_tier >= 1
	_spark_l.emitting = show_sparks
	_spark_r.emitting = show_sparks
	if drift_tier >= 2:
		_set_spark_color(BauhausPalette.BOOST_CYAN)
	elif drift_tier >= 1:
		_set_spark_color(BauhausPalette.YELLOW)

	_boost_flame.emitting = boost_timer > 0.0
	if not airborne:
		wear.drive(delta, offtrack_level, speed, is_sliding)
	_engine_smoke.emitting = wear.is_smoking() if damage == null else damage.parts[CarDamage.ENGINE] > 0.5

	# Persistent surface-colored tire marks (burnout launch / rubber / golden sand rut / dark mud track!)
	if skidmarks != null and pony == "" and not airborne and (is_sliding or wheelspin > 0.22 or offtrack_level > 0 or (braking_visual and speed > 18.0)):
		var rear_l := _visual_root.to_global(Vector3(-wheel_out_x, 0.0, car_rear_z))
		var rear_r := _visual_root.to_global(Vector3( wheel_out_x, 0.0, car_rear_z))
		if _has_prev_rear:
			var tint := vis_surf.skid_color
			if offtrack_level == 0:
				if drift_tier >= 2:
					tint = Color(0.18, 0.72, 0.88, 0.46)
				elif boost_timer > 0.0:
					tint = Color(0.82, 0.52, 0.14, 0.38)
			skidmarks.add_mark(_prev_rear_l, rear_l, tint, vis_surf.skid_width)
			skidmarks.add_mark(_prev_rear_r, rear_r, tint, vis_surf.skid_width)
		_prev_rear_l = rear_l
		_prev_rear_r = rear_r
		_has_prev_rear = true
	else:
		_has_prev_rear = false

func get_speed_kmh() -> int:
	return int(round(speed * 4.9))
