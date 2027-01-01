class_name SoundManager
extends Node

## Engine, backfires and gravel come from real recordings (assets/sfx/QUELLEN.md);
## signals, water and impacts are generated as AudioStreamWAV clips at startup.

const SAMPLE_RATE := 22050
const SETTINGS_PATH := "user://bauhaus_gp_audio.cfg"
## Seamless loops rendered by tools/make_music.mjs
const MUSIC := {
	"menu": preload("res://assets/music/menu.wav"),
	"race": preload("res://assets/music/race.wav"),
	"rally": preload("res://assets/music/rally.wav"),
}
const MUSIC_LABELS := ["MUSIK: AUS", "MUSIK: LEISE", "MUSIK: AN"]
const MUSIC_DB := [-80.0, -20.0, -11.0]

var music_level: int = 2
var _music_player: AudioStreamPlayer
var _music_track: String = ""
var _music_want: String = ""
var _music_duck: float = 0.0
var _music_db: float = -40.0
var _engine_profile: Dictionary = EngineSound.profile("")
var _gear: int = 0
var _shift_t: float = 0.0
var _clip_blowoff: AudioStreamWAV
const CLIPS_BANG: Array[AudioStreamWAV] = [ # 0-2 loud, 3-5 small, made by tools/make_engine.mjs
	preload("res://assets/sfx/backfire_0.wav"), preload("res://assets/sfx/backfire_1.wav"), preload("res://assets/sfx/backfire_2.wav"),
	preload("res://assets/sfx/backfire_3.wav"), preload("res://assets/sfx/backfire_4.wav"), preload("res://assets/sfx/backfire_5.wav"),
]
var _last_bang: int = -1

var _engine_players: Array[AudioStreamPlayer] = [] # one per layer of EngineSound, always started together
var _engine_player: AudioStreamPlayer # the first of them, watched by the log
var _layer_db: PackedFloat32Array = [-80.0, -80.0, -80.0, -80.0, -80.0]
var _load: float = 0.0
var _roll_player: AudioStreamPlayer
var _last_roll_db: float = -80.0
var _last_roll_pitch: float = 1.0
## Loudness of the gravel loop per surface id, see SurfaceCatalog
const ROLL_DB := { 1: -15.0, 2: -21.0, 3: -18.5, 6: -23.0, 7: -23.0, 10: -21.0, 11: -22.0 }
var _drift_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx := 0

var _clip_beep: AudioStreamWAV
var _clip_go: AudioStreamWAV
var _clip_boost: AudioStreamWAV
var _clip_tier1: AudioStreamWAV
var _clip_tier2: AudioStreamWAV
var _clip_jump: AudioStreamWAV
var _clip_land: AudioStreamWAV
var _clip_lap: AudioStreamWAV
var _clip_finish: AudioStreamWAV
var _clip_bump: AudioStreamWAV
var _clip_crash: AudioStreamWAV
var _clip_respawn: AudioStreamWAV
var _clip_splash: AudioStreamWAV
var _clip_water_enter: AudioStreamWAV
var _clip_water_exit: AudioStreamWAV
var _clip_thunder: AudioStreamWAV
var _clip_checkpoint: AudioStreamWAV
var _clip_click: AudioStreamWAV

var muted: bool = false
var _loops_active: bool = false
var _app_suspended: bool = false
var _last_eng_db: float = -80.0
var _last_eng_pitch: float = 1.0
var _last_drf_db: float = -80.0
var _last_drf_pitch: float = 1.0

# Lightweight anomaly / lifecycle logging state
var _log_timer: float = 0.0
var _log_sfx_total: int = 0
var _log_last_eng_playing: bool = false
var _log_last_drf_playing: bool = false
var _log_last_bus_mute: bool = false
var _log_last_bus_db: float = 0.0
var _log_last_eng_pos: float = -1.0
var _log_stuck_count: int = 0
var _log_nan_count: int = 0

func _ready() -> void:
	for loop: AudioStream in EngineSound.loops_for("valenza_hf"):
		var ep := AudioStreamPlayer.new()
		ep.stream = loop
		ep.volume_db = -80.0
		add_child(ep)
		_engine_players.append(ep)
	_engine_player = _engine_players[0]
	_roll_player = AudioStreamPlayer.new()
	_roll_player.stream = preload("res://assets/sfx/gravel_loop.wav")
	_roll_player.volume_db = -80.0
	add_child(_roll_player)

	_drift_player = AudioStreamPlayer.new()
	_drift_player.stream = _make_drift_loop()
	_drift_player.volume_db = -80.0
	_drift_player.bus = "Master"
	add_child(_drift_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = _music_db
	add_child(_music_player)
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		music_level = clampi(int(cf.get_value("audio", "music", 2)), 0, 2)

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	_clip_beep   = _make_tone(523.25, 0.16, "triangle", 0.35, 0.0)
	_clip_go     = _make_chord([523.25, 783.99, 1046.5], 0.38, 0.36)
	_clip_boost  = _make_sweep(160.0, 980.0, 0.38, 0.42, true)
	_clip_tier1  = _make_tone(659.25, 0.11, "sine", 0.28, 120.0)
	_clip_tier2  = _make_chord([783.99, 1174.66], 0.18, 0.30)
	_clip_jump   = _make_sweep(210.0, 620.0, 0.22, 0.26, false)
	_clip_land   = _make_thump(130.0, 46.0, 0.16, 0.48)
	_clip_lap    = _make_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.075, 0.30)
	_clip_finish = _make_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.10, 0.34)
	_clip_bump       = _make_thump(190.0, 58.0, 0.09, 0.34)
	_clip_crash      = _make_crash_crunch()
	_clip_respawn    = _make_arpeggio([440.0, 659.25], 0.06, 0.24)
	_clip_splash      = _make_water_splash()
	_clip_water_enter = _make_water_enter()
	_clip_water_exit  = _make_water_exit()
	_clip_thunder     = _make_thunder_rumble()
	_clip_checkpoint  = _make_arpeggio([587.33, 880.0], 0.065, 0.28)
	_clip_blowoff    = _make_blowoff()
	_clip_click      = _make_tone(880.0, 0.045, "square", 0.15, -180.0)

	print("[AUDIO INIT] driver=%s mix_rate=%d output_latency=%.3f bus_count=%d master_mute=%s master_db=%.1f players=3+8" % [
		AudioServer.get_driver_name(),
		int(AudioServer.get_mix_rate()),
		AudioServer.get_output_latency(),
		AudioServer.bus_count,
		str(AudioServer.is_bus_mute(0)),
		AudioServer.get_bus_volume_db(0),
	])

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_app_suspended = true
			_log_event("APP_SUSPEND" if what == NOTIFICATION_APPLICATION_PAUSED else "APP_FOCUS_OUT")
			for ep: AudioStreamPlayer in _engine_players:
				ep.stream_paused = true
			if _roll_player:
				_roll_player.stream_paused = true
			if _drift_player:
				_drift_player.stream_paused = true
			if _music_player:
				_music_db = -40.0
				_music_player.volume_db = _music_db
				_music_player.stream_paused = true
			for sp: AudioStreamPlayer in _sfx_players:
				if sp.playing:
					sp.stop()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_app_suspended = false
			_log_event("APP_RESUME" if what == NOTIFICATION_APPLICATION_RESUMED else "APP_FOCUS_IN")
			if _loops_active and not muted:
				start_loops()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_log_event("WM_CLOSE_REQUEST")

## Called every frame with the track that fits the current screen; changes are faded.
func set_music(track: String, duck_db: float = 0.0) -> void:
	_music_want = track
	_music_duck = duck_db

func cycle_music_level() -> void:
	music_level = (music_level + 2) % 3
	var cf := ConfigFile.new()
	cf.set_value("audio", "music", music_level)
	cf.save(SETTINGS_PATH)

func _update_music(delta: float) -> void:
	var silent: bool = muted or music_level == 0 or _app_suspended
	if not silent and _music_want == _music_track and _music_player.stream_paused:
		_music_player.stream_paused = false
	var target: float = -40.0 if silent or _music_want != _music_track else float(MUSIC_DB[music_level]) + _music_duck
	var next_db := move_toward(_music_db, target, delta * (70.0 if target < _music_db else 40.0))
	if next_db != _music_db:
		_music_db = next_db
		_music_player.volume_db = _music_db
	if _music_db > -39.9:
		return
	if silent:
		if _music_player.playing and not _music_player.stream_paused:
			_music_player.stream_paused = true
	elif _music_want != _music_track:
		_music_track = _music_want
		_music_player.stop()
		_music_player.stream_paused = false
		if MUSIC.has(_music_track):
			_music_player.stream = MUSIC[_music_track]
			_music_player.play()

## Gives the player's car its own engine and gearbox.
func set_engine(car_id: String) -> void:
	_engine_profile = EngineSound.profile(car_id)
	_gear = 0
	_shift_t = 0.0
	_load = 0.0
	var loops := EngineSound.loops_for(car_id)
	if _engine_player.stream != loops[0]:
		stop_loops()
		for i in range(loops.size()):
			_engine_players[i].stop()
			_engine_players[i].stream = loops[i]

## Engine speed 0..1 in the current gear; shifts up and down with some hysteresis.
func _engine_revs(s: float) -> float:
	var gears: int = _engine_profile["gears"]
	var before := _gear
	_gear = EngineSound.next_gear(_gear, s, gears)
	if _gear > before:
		_shift_t = 0.10
		if float(_engine_profile["turbo"]) > 0.0:
			_play(_clip_blowoff, -19.0 + float(_engine_profile["turbo"]) * 90.0, randf_range(0.94, 1.08))
	return minf(s / EngineSound.gear_top(_gear, gears), 1.12)

func _process(delta: float) -> void:
	_shift_t = maxf(_shift_t - delta, 0.0)
	_update_music(delta)
	var eng_p: bool = _engine_player.playing if _engine_player else false
	var drf_p: bool = _drift_player.playing if _drift_player else false
	var b_mute: bool = AudioServer.is_bus_mute(0)
	var b_db: float = AudioServer.get_bus_volume_db(0)

	if eng_p != _log_last_eng_playing:
		print("[AUDIO] engine.playing %s -> %s (pos=%.3f db=%.1f pit=%.2f)" % [str(_log_last_eng_playing), str(eng_p), _engine_player.get_playback_position(), _engine_player.volume_db, _engine_player.pitch_scale])
		_log_last_eng_playing = eng_p
	if drf_p != _log_last_drf_playing:
		print("[AUDIO] drift.playing %s -> %s (pos=%.3f db=%.1f pit=%.2f)" % [str(_log_last_drf_playing), str(drf_p), _drift_player.get_playback_position(), _drift_player.volume_db, _drift_player.pitch_scale])
		_log_last_drf_playing = drf_p
	if b_mute != _log_last_bus_mute or absf(b_db - _log_last_bus_db) > 0.1:
		print("[AUDIO] master bus changed mute=%s->%s db=%.1f->%.1f" % [str(_log_last_bus_mute), str(b_mute), _log_last_bus_db, b_db])
		_log_last_bus_mute = b_mute
		_log_last_bus_db = b_db

	_log_timer += delta
	if _log_timer >= 5.0:
		_log_timer = 0.0
		var eng_pos: float = _engine_player.get_playback_position() if _engine_player else -1.0
		var eng_active: bool = eng_p and (not _engine_player.stream_paused) and (not _app_suspended)
		if eng_active and absf(eng_pos - _log_last_eng_pos) < 0.0001:
			_log_stuck_count += 1
			if _log_stuck_count >= 2:
				print("[AUDIO WARN] engine playback stuck (count=%d, pos=%.3f) -> restarting loop" % [_log_stuck_count, eng_pos])
				for ep: AudioStreamPlayer in _engine_players:
					_restart_loop_player(ep)
				if _loops_active and not muted:
					_restart_loop_player(_drift_player)
		else:
			_log_stuck_count = 0
		_log_last_eng_pos = eng_pos
		var sfx_active := 0
		for sp: AudioStreamPlayer in _sfx_players:
			if sp.playing:
				sfx_active += 1
		if _log_stuck_count > 0 or _log_nan_count > 0 or b_mute:
			print("[AUDIO HB] t=%.1fs muted=%s app_susp=%s eng=%s paused=%s pos=%.3f(stuck=%d) db=%.1f pit=%.2f | sfx=%d/8 total=%d | bus_mute=%s nan=%d" % [
				Time.get_ticks_msec() * 0.001,
				str(muted),
				str(_app_suspended),
				str(eng_p),
				str(_engine_player.stream_paused if _engine_player else true),
				eng_pos,
				_log_stuck_count,
				_engine_player.volume_db if _engine_player else -999.0,
				_engine_player.pitch_scale if _engine_player else -1.0,
				sfx_active,
				_log_sfx_total,
				str(b_mute),
				_log_nan_count,
			])

func _restart_loop_player(p: AudioStreamPlayer) -> void:
	if p == null or p.stream == null:
		return
	p.stop()
	p.stream_paused = false
	p.play()

func _log_event(tag: String) -> void:
	print("[AUDIO EVT] %s t=%.1fs eng=%s pos=%.3f db=%.1f drf=%s bus_mute=%s bus_db=%.1f" % [
		tag,
		Time.get_ticks_msec() * 0.001,
		str(_engine_player.playing if _engine_player else false),
		_engine_player.get_playback_position() if _engine_player else -1.0,
		_engine_player.volume_db if _engine_player else -999.0,
		str(_drift_player.playing if _drift_player else false),
		str(AudioServer.is_bus_mute(0)),
		AudioServer.get_bus_volume_db(0),
	])

func _set_player_params(p: AudioStreamPlayer, db: float, pitch: float, is_engine: bool) -> void:
	var safe_db: float = clampf(db, -80.0, 6.0) if is_finite(db) else -80.0
	var safe_pitch: float = clampf(pitch, 0.18, 4.0) if is_finite(pitch) else 1.0
	if is_engine:
		_last_eng_db = safe_db
		var new_pitch: bool = absf(safe_pitch - _last_eng_pitch) > 0.005
		if new_pitch:
			_last_eng_pitch = safe_pitch
		var gains := EngineSound.mix(_last_eng_pitch * EngineSound.BASE_RPM, _load)
		for i in range(_engine_players.size()):
			if new_pitch:
				_engine_players[i].pitch_scale = safe_pitch
			var layer_db: float = maxf(safe_db + linear_to_db(maxf(gains[i], 0.0001)), -80.0)
			if absf(layer_db - _layer_db[i]) > 0.1:
				_engine_players[i].volume_db = layer_db
				_layer_db[i] = layer_db
	else:
		if absf(safe_db - _last_drf_db) > 0.08:
			p.volume_db = safe_db
			_last_drf_db = safe_db
		if absf(safe_pitch - _last_drf_pitch) > 0.008:
			p.pitch_scale = safe_pitch
			_last_drf_pitch = safe_pitch

func start_loops() -> void:
	if _app_suspended:
		return
	_loops_active = true
	for ep: AudioStreamPlayer in _engine_players + [_roll_player]:
		if ep.stream_paused:
			ep.stream_paused = false
		if not ep.playing:
			ep.play()
	if _drift_player.stream_paused:
		_drift_player.stream_paused = false
	if not _drift_player.playing:
		_drift_player.play()

func stop_loops() -> void:
	_loops_active = false
	for ep: AudioStreamPlayer in _engine_players:
		ep.volume_db = -80.0
		ep.stream_paused = true
	_layer_db.fill(-80.0)
	_last_eng_db = -80.0
	if _roll_player:
		_roll_player.volume_db = -80.0
		_roll_player.stream_paused = true
		_last_roll_db = -80.0
	if _drift_player:
		_drift_player.volume_db = -80.0
		_drift_player.stream_paused = true
		_last_drf_db = -80.0

func update_car_audio(speed_ratio: float, drifting: bool, boost_active: bool, airborne: bool, active_racing: bool, revving_at_line: bool = false, throttle: float = 0.0, surface: int = 0) -> void:
	# Self-heal any non-finite input or cached player state (prevents permanent NaN silence!)
	if not is_finite(speed_ratio) or not is_finite(_last_eng_db) or not is_finite(_last_eng_pitch) or not is_finite(_last_drf_db) or not is_finite(_last_drf_pitch):
		_log_nan_count += 1
		if _log_nan_count <= 5 or _log_nan_count % 60 == 0:
			print("[AUDIO WARN] non-finite state sanitized! sr=%s (count=%d)" % [str(speed_ratio), _log_nan_count])
		speed_ratio = 0.0 if not is_finite(speed_ratio) else speed_ratio
		if not is_finite(_last_eng_db): _last_eng_db = -80.0
		if not is_finite(_last_eng_pitch): _last_eng_pitch = 1.0
		if not is_finite(_last_drf_db): _last_drf_db = -80.0; _drift_player.volume_db = -80.0
		if not is_finite(_last_drf_pitch): _last_drf_pitch = 1.0; _drift_player.pitch_scale = 1.0

	if muted or not active_racing or _app_suspended:
		if _loops_active or _last_eng_db > -79.5 or _last_drf_db > -79.5:
			stop_loops()
		return
	start_loops()
	var s := clampf(speed_ratio, 0.0, 1.5)
	var revs := 0.0
	if revving_at_line:
		_gear = 0
	else:
		revs = _engine_revs(s)
	# revs: from idle in first gear up to the limiter, the higher gears stay in the upper range
	var low := 0.22 if revving_at_line or _gear == 0 else 0.60
	var share := clampf((s - 0.14) / 0.95, 0.0, 1.0) if revving_at_line else revs
	var target_pitch := lerpf(low, 1.60, share) + (0.0 if revving_at_line else (0.10 if boost_active else 0.0) + (0.12 if airborne else 0.0))
	target_pitch *= float(_engine_profile["pitch"]) * 4700.0 / EngineSound.BASE_RPM
	var want_load := clampf(share * 1.4, 0.0, 1.0) if revving_at_line else clampf(throttle, 0.0, 1.0)
	if _shift_t > 0.0:
		want_load = 0.0 # ignition cut while shifting
	_load = lerpf(_load, want_load, 0.30)
	var target_eng_db := (-12.0 + share * 6.0) if revving_at_line else (-14.5 + minf(s * 0.5 + revs * 0.5, 1.0) * 5.0 + (2.0 if boost_active else 0.0))
	if _shift_t > 0.0:
		target_eng_db -= 4.0
	_set_player_params(
		_engine_player,
		lerpf(_last_eng_db, target_eng_db, 0.26 if revving_at_line else 0.18),
		lerpf(_last_eng_pitch, target_pitch, 0.28 if revving_at_line else 0.18),
		true
	)

	# gravel, sand and snow under the wheels
	var target_roll_db := -80.0
	if ROLL_DB.has(surface) and not airborne and s > 0.03:
		target_roll_db = float(ROLL_DB[surface]) + linear_to_db(clampf(s * 1.6, 0.05, 1.0)) + (4.0 if drifting else 0.0)
	var roll_db := lerpf(_last_roll_db, target_roll_db, 0.25)
	if absf(roll_db - _last_roll_db) > 0.08:
		_last_roll_db = roll_db
		_roll_player.volume_db = roll_db
	var roll_pitch := 0.80 + s * 0.50
	if absf(roll_pitch - _last_roll_pitch) > 0.01:
		_last_roll_pitch = roll_pitch
		_roll_player.pitch_scale = roll_pitch

	var want_drift: bool = (drifting and not airborne and s > 0.22)
	var target_drift_db := (-15.5 + minf(s, 1.0) * 4.0 - (7.0 if ROLL_DB.has(surface) else 0.0)) if want_drift else -80.0
	var target_drift_pitch := 0.90 + s * 0.35
	_set_player_params(
		_drift_player,
		lerpf(_last_drf_db, target_drift_db, 0.22),
		lerpf(_last_drf_pitch, target_drift_pitch, 0.15),
		false
	)

func play_beep() -> void: _play(_clip_beep, -4.0)
func play_go() -> void: _play(_clip_go, -2.5)
func play_boost(power: float = 1.0) -> void: _play(_clip_boost, -4.0, 0.92 + power * 0.16)
func play_drift_tier(tier: int) -> void: _play(_clip_tier2 if tier >= 2 else _clip_tier1, -6.0)
func play_jump() -> void: _play(_clip_jump, -7.0)
func play_land() -> void: _play(_clip_land, -5.0)
func play_lap() -> void: _play(_clip_lap, -4.0)
func play_finish() -> void: _play(_clip_finish, -3.0)
func play_bump(intensity: float = 0.7) -> void: _play(_clip_bump, -12.0 + clampf(intensity, 0.0, 1.0) * 7.0, 0.85 + randf() * 0.3)
func play_crash(intensity: float = 1.0) -> void: _play(_clip_crash, -7.0 + clampf(intensity, 0.0, 1.0) * 5.0, 0.88 + randf() * 0.22)
func play_respawn() -> void: _play(_clip_respawn, -6.0)
func play_splash(intensity: float = 0.7) -> void:
	var iv: float = clampf(intensity, 0.0, 1.0)
	_play(_clip_splash, -19.5 + iv * 5.0 + randf_range(-1.2, 1.0), 0.84 + randf() * 0.36)

func play_water_enter(intensity: float = 1.0) -> void:
	var iv: float = clampf(intensity, 0.0, 1.0)
	_play(_clip_water_enter, -13.5 + iv * 4.0 + randf_range(-1.0, 0.8), 0.88 + randf() * 0.28)

func play_water_exit(intensity: float = 0.8) -> void:
	var iv: float = clampf(intensity, 0.0, 1.0)
	_play(_clip_water_exit, -16.5 + iv * 4.0 + randf_range(-1.0, 0.8), 0.86 + randf() * 0.32)

func play_thunder(intensity: float = 1.0) -> void:
	var iv: float = clampf(intensity, 0.25, 1.0)
	_play(_clip_thunder, -11.5 + iv * 5.5 + randf_range(-1.5, 1.0), 0.84 + randf() * 0.28)
func play_checkpoint() -> void: _play(_clip_checkpoint, -4.5)
## Strong ones boom, weak ones only pop; never the same clip twice in a row.
func play_backfire(strength: float) -> void:
	var first: int = 0 if strength > 0.82 else 3
	_last_bang = first + (_last_bang - first + randi_range(1, 2)) % 3 if _last_bang >= first and _last_bang < first + 3 else first + randi() % 3
	_play(CLIPS_BANG[_last_bang], lerpf(-17.0, -9.5, clampf((strength - 0.65) / 0.35, 0.0, 1.0)), randf_range(0.92, 1.10))
func play_click() -> void: _play(_clip_click, -10.0)

func _play(clip: AudioStreamWAV, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or clip == null or _app_suspended:
		return
	var safe_db: float = clampf(vol_db, -80.0, 6.0) if is_finite(vol_db) else -80.0
	var safe_pitch: float = clampf(pitch, 0.25, 4.0) if is_finite(pitch) else 1.0
	if not is_finite(vol_db) or not is_finite(pitch) or pitch <= 0.0:
		_log_nan_count += 1
		print("[AUDIO WARN] invalid SFX params sanitized: vol_db=%s pitch=%s (count=%d)" % [str(vol_db), str(pitch), _log_nan_count])

	# Prefer an idle slot in the fixed 8-player pool so active SFX aren't cut off unnecessarily
	var chosen: AudioStreamPlayer = null
	var n: int = _sfx_players.size()
	for step in range(n):
		var idx: int = (_sfx_idx + step) % n
		var cand: AudioStreamPlayer = _sfx_players[idx]
		if not cand.playing:
			chosen = cand
			_sfx_idx = (idx + 1) % n
			break
	if chosen == null:
		chosen = _sfx_players[_sfx_idx]
		_sfx_idx = (_sfx_idx + 1) % n

	# Always stop before swapping stream (prevents Web AudioWorklet voice glitches!)
	if chosen.playing:
		chosen.stop()
	_log_sfx_total += 1
	chosen.stream = clip
	chosen.volume_db = safe_db
	chosen.pitch_scale = safe_pitch
	chosen.play()

func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav

func _make_blowoff() -> AudioStreamWAV:
	# Short turbo "pssh" on upshifts
	var n := int(SAMPLE_RATE * 0.24)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lp := 0.0
	var slow := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.75, 0.25, u)
		slow += (lp - slow) * 0.12
		s[i] = (lp - slow) * minf(u * 30.0, 1.0) * pow(1.0 - u, 2.0) * 0.6
	return _pack_wav(s)

func _make_drift_loop() -> AudioStreamWAV:
	# Filtered tire hiss / chirp
	var dur := 0.45
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var lp := 0.0
	var hp := 0.0
	var prev := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp + (white - lp) * 0.34
		hp = 0.85 * (hp + lp - prev)
		prev = lp
		var mod := 0.8 + 0.2 * sin(TAU * 9.0 * t)
		var fade := 1.0
		if i < 400:
			fade = float(i) / 400.0
		elif i > n - 400:
			fade = float(n - i) / 400.0
		s[i] = hp * mod * fade * 0.65
	return _pack_wav(s, true)

func _make_tone(freq: float, dur: float, shape: String, amp: float, slide: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := freq + slide * u
		phase += TAU * f / float(SAMPLE_RATE)
		var env := minf(u * 28.0, 1.0) * pow(1.0 - u, 1.6)
		var w := 0.0
		match shape:
			"triangle":
				w = (2.0 / PI) * asin(sin(phase))
			"square":
				w = 0.7 if sin(phase) >= 0.0 else -0.7
			_:
				w = sin(phase)
		s[i] = w * env * amp
	return _pack_wav(s)

func _make_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(SAMPLE_RATE)
		var env := minf(u * 24.0, 1.0) * pow(1.0 - u, 1.45)
		var sum := 0.0
		for f in freqs:
			sum += sin(TAU * float(f) * t) + 0.25 * (2.0 / PI) * asin(sin(TAU * float(f) * t))
		s[i] = (sum / float(freqs.size())) * env * amp
	return _pack_wav(s)

func _make_sweep(f0: float, f1: float, dur: float, amp: float, with_noise: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(f0, f1, u * u)
		phase += TAU * f / float(SAMPLE_RATE)
		var env := minf(u * 18.0, 1.0) * pow(1.0 - u, 1.25)
		var val := sin(phase) * 0.65 + (2.0 / PI) * asin(sin(phase * 0.5)) * 0.35
		if with_noise:
			lp = lp + (rng.randf_range(-1.0, 1.0) - lp) * (0.12 + u * 0.35)
			val = val * 0.6 + lp * 0.6
		s[i] = val * env * amp
	return _pack_wav(s)

func _make_thump(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(f0, f1, pow(u, 0.5))
		phase += TAU * f / float(SAMPLE_RATE)
		var env := pow(1.0 - u, 2.4)
		var click := rng.randf_range(-0.4, 0.4) * pow(1.0 - u, 9.0)
		s[i] = (sin(phase) + click) * env * amp
	return _pack_wav(s)

func _make_arpeggio(freqs: Array, note_dur: float, amp: float) -> AudioStreamWAV:
	var total_dur := note_dur * float(freqs.size()) + 0.22
	var n := int(SAMPLE_RATE * total_dur)
	var s := PackedFloat32Array()
	s.resize(n)
	for idx in range(freqs.size()):
		var f := float(freqs[idx])
		var start_i := int(float(idx) * note_dur * float(SAMPLE_RATE))
		var len_i := int((note_dur + 0.18) * float(SAMPLE_RATE))
		for j in range(len_i):
			var pos := start_i + j
			if pos >= n:
				break
			var u := float(j) / float(len_i)
			var t := float(j) / float(SAMPLE_RATE)
			var env := minf(u * 20.0, 1.0) * pow(1.0 - u, 1.8)
			s[pos] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * env * amp * 0.72
	return _pack_wav(s)

func _make_crash_crunch() -> AudioStreamWAV:
	# Metallic crunch noise + heavy low-end impact thud
	var dur := 0.28
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(150.0, 38.0, pow(u, 0.45))
		phase += TAU * f / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp + (white - lp) * (0.48 - u * 0.28)
		var thud := sin(phase) * pow(1.0 - u, 2.2) * 0.65
		var crunch := lp * pow(1.0 - u, 1.6) * 0.78
		var ring := sin(TAU * 420.0 * (float(i) / float(SAMPLE_RATE))) * pow(1.0 - u, 4.5) * 0.18
		s[i] = clampf(thud + crunch + ring, -1.0, 1.0) * 0.72
	return _pack_wav(s)

func _make_water_splash() -> AudioStreamWAV:
	# Soft, natural dual-filtered spray hiss with gentle bubbling droplet ripples
	var dur := 0.38
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var lp1 := 0.0
	var lp2 := 0.0
	var bp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var cutoff := 0.16 + 0.18 * sin(u * PI)
		lp1 = lp1 + (white - lp1) * cutoff
		lp2 = lp2 + (lp1 - lp2) * (cutoff * 0.85)
		bp = bp + (lp2 - bp) * 0.42
		var ripple := 0.82 + 0.18 * sin(TAU * (18.0 + 7.0 * sin(u * PI)) * t)
		var env := minf(u * 14.0, 1.0) * pow(1.0 - u, 1.65)
		s[i] = clampf((lp2 - bp * 0.55) * ripple * env * 0.95, -1.0, 1.0) * 0.46
	return _pack_wav(s)

func _make_water_enter() -> AudioStreamWAV:
	# Softer, organic plunging swoosh as tires enter a river ford (less harsh thump)
	var dur := 0.48
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var phase := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(135.0, 46.0, pow(u, 0.55))
		phase += TAU * f / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var c := 0.12 + 0.24 * minf(u * 3.5, 1.0) * (1.0 - u * 0.58)
		lp1 = lp1 + (white - lp1) * c
		lp2 = lp2 + (lp1 - lp2) * 0.65
		var plunge := sin(phase) * pow(1.0 - u, 2.5) * 0.34
		var spray := lp2 * minf(u * 12.0, 1.0) * pow(1.0 - u, 1.4) * 0.82
		s[i] = clampf(plunge + spray, -1.0, 1.0) * 0.52
	return _pack_wav(s)

func _make_thunder_rumble() -> AudioStreamWAV:
	# Deep rolling thunderstorm rumble with distant crack & slow fade
	var dur := 1.45
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var c := 0.032 + 0.025 * pow(1.0 - u, 2.0)
		lp1 = lp1 + (white - lp1) * c
		lp2 = lp2 + (lp1 - lp2) * 0.45
		var roll := 0.65 + 0.35 * sin(TAU * 4.2 * t + sin(TAU * 1.4 * t))
		var env := minf(u * 10.0, 1.0) * pow(1.0 - u, 1.35)
		s[i] = clampf(lp2 * 4.2 * roll * env, -1.0, 1.0) * 0.72
	return _pack_wav(s)

func _make_water_exit() -> AudioStreamWAV:
	# Gentle receding wet-tire mist & light trickle as car exits the ford
	var dur := 0.42
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var lp1 := 0.0
	var lp2 := 0.0
	var prev := 0.0
	var hp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var white := rng.randf_range(-1.0, 1.0)
		lp1 = lp1 + (white - lp1) * (0.38 - u * 0.22)
		lp2 = lp2 + (lp1 - lp2) * 0.60
		hp = 0.82 * (hp + lp2 - prev)
		prev = lp2
		var env := minf(u * 10.0, 1.0) * pow(1.0 - u, 1.85)
		s[i] = clampf(hp * env * 0.90, -1.0, 1.0) * 0.42
	return _pack_wav(s)
