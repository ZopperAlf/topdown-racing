class_name SoundManager
extends Node

## Engine, backfires and gravel come from real recordings (assets/sfx/QUELLEN.md);
## impacts and water as well, signals are rendered by tools/make_ui.mjs; a few effects are generated at startup.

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

## Quiet surroundings, rendered by tools/make_ambience.mjs. Beds are loops that fade over, calls are single animals.
const AMB_DB := -13.5
const AMB_BEDS: Array[String] = ["wind", "howl", "sand", "rain", "crickets"]
## biome -> [calls by day, calls by night, shortest and longest pause in seconds]
const AMB_CALLS := {
	"sonnenwald": [["finch", "tit", "blackbird", "finch", "tit", "cuckoo", "woodpecker", "crane", "elk"], ["owl", "elk"], 2.5, 7.0],
	"regenwald": [["blackbird", "sheep", "curlew", "raven", "finch", "sheep", "curlew"], ["owl", "frog"], 3.5, 9.0],
	"wueste": [["hawk", "goat", "oud", "camel", "goat", "drums"], ["owl", "oud", "drums"], 7.0, 15.0],
	"schneenacht": [["raven", "husky", "bells", "reindeer"], ["owl", "husky", "bells"], 8.0, 17.0],
	"lissabon": [["gull", "tram", "finch", "guitarra", "gull", "church"], ["guitarra", "tram", "church"], 5.0, 11.0],
}
var _amb_beds: Dictionary = {} # name -> AudioStreamPlayer
var _amb_db: Dictionary = {} # name -> loudness now
var _amb_want: Dictionary = {} # name -> wanted loudness relative to AMB_DB
var _amb_calls: Dictionary = {} # name -> versions of it
var _amb_take: Dictionary = {} # name -> version heard last
var _amb_voices: Array[AudioStreamPlayer] = []
## Real voices, made by tools/make_crowd.mjs: kind or country -> number of clips
const CROWD := { "cheer": 6, "gasp": 6, "sonnenwald": 2, "regenwald": 2, "wueste": 2, "schneenacht": 2 }
var _crowd_clips: Dictionary = {}
var _crowd_last: Dictionary = {} # never the same clip twice in a row
var _crowd_pause: float = 0.0
var _gasp_pause: float = 0.0
var _amb_key: String = ""
var _amb_biome: String = ""
var _amb_night: bool = false
var _amb_rainy: bool = false
var _amb_level: float = -80.0
var _amb_wait: float = 3.0
var _amb_last: String = ""
var _amb_t: float = 0.0
signal tune_started(id: String)
var _music_track: String = ""
var _music_want: String = ""
var jukebox := Jukebox.new()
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
## Recorded impacts and water, made by tools/make_hits.mjs: kind -> number of variants
const HITS := { "crash": 3, "bump": 4, "wall": 3, "rock": 2, "ice": 2, "wood": 3, "barrel": 3, "cone": 2, "tires": 2, "hay": 2, "splash": 3, "hoof_hard": 3, "hoof_soft": 3 }
## Things that fly away are quieter than solid obstacles
const HIT_DB := { "barrel": -3.0, "cone": -6.0, "tires": -2.0, "hay": -4.0 }
var _hits: Dictionary = {}
var _last_hit: Dictionary = {}
var _horn := Horn.new() # the player's
var _horn_other := Horn.new() # rivals
var _voice: AudioStreamPlayer
var _voice_clips: Dictionary = {} # see CoPilot
var _voice_queue: PackedStringArray = [] # what follows the clip that is playing
var _voice_left: float = 0.0 # s until then
var _wet_player: AudioStreamPlayer
var _last_wet_db: float = -80.0
## Loudness of wheels in water per surface id: puddle, stream, wet asphalt
const WET_DB := { 4: -7.0, 5: -5.0, 9: -23.0 }

var _engine_players: Array[AudioStreamPlayer] = [] # one per layer of EngineSound, always started together
var _engine_player: AudioStreamPlayer # the first of them, watched by the log
var _layer_db: PackedFloat32Array = [-80.0, -80.0, -80.0, -80.0, -80.0]
var _load: float = 0.0
var _strain: float = 0.0 # > 0 uphill or hard cornering, < 0 downhill
var _wander_t: float = 0.0
const TOP_GEAR_REVS := 0.84 # the last gear is long: no permanent limiter at top speed
var _roll_player: AudioStreamPlayer
var _last_roll_db: float = -80.0
var _last_roll_pitch: float = 1.0
## Loudness of the gravel loop per surface id, see SurfaceCatalog
const ROLL_DB := { 1: -15.0, 2: -21.0, 3: -18.5, 6: -23.0, 7: -23.0, 10: -21.0, 11: -22.0, 12: -18.0, 13: -20.0, 14: -22.0 }
var _drift_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx := 0

var _clip_boost: AudioStreamWAV
var _clip_tier1: AudioStreamWAV
var _clip_tier2: AudioStreamWAV
var _clip_jump: AudioStreamWAV
var _clip_thunder: AudioStreamWAV

var muted: bool = false
var _loops_active: bool = false # the car can be heard; off in menus, pauses and after the finish
const FADE_OUT := 0.45
var _fade_t: float = 0.0
var _app_suspended: bool = false
var _last_eng_db: float = -80.0
var _last_eng_pitch: float = 1.0
var _eng_pitch: float = 1.0 # smoothed every frame; the players follow in small steps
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
	_wet_player = AudioStreamPlayer.new()
	_wet_player.stream = preload("res://assets/sfx/water_loop.wav")
	_wet_player.volume_db = -80.0
	add_child(_wet_player)

	_drift_player = AudioStreamPlayer.new()
	_drift_player.stream = _make_drift_loop()
	_drift_player.volume_db = -80.0
	_drift_player.bus = "Master"
	add_child(_drift_player)

	add_child(jukebox)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = _music_db
	add_child(_music_player)
	for bed: String in AMB_BEDS:
		var bp := AudioStreamPlayer.new()
		bp.stream = load("res://assets/sfx/amb_%s.wav" % bed)
		bp.volume_db = -80.0
		add_child(bp)
		_amb_beds[bed] = bp
		_amb_db[bed] = -50.0
	for row: Array in AMB_CALLS.values():
		for id: String in row[0] + row[1]:
			_amb_calls[id] = [load("res://assets/sfx/amb_%s.wav" % id)]
			for take in [2, 3]:
				var path := "res://assets/sfx/amb_%s_%d.wav" % [id, take]
				if ResourceLoader.exists(path):
					_amb_calls[id].append(load(path))
	for kind: String in CROWD:
		_crowd_clips[kind] = range(CROWD[kind]).map(func(i: int) -> AudioStreamWAV: return load("res://assets/sfx/crowd_%s_%d.wav" % [kind, i]))
	for i in range(2):
		var vp := AudioStreamPlayer.new()
		add_child(vp)
		_amb_voices.append(vp)
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		music_level = clampi(int(cf.get_value("audio", "music", 2)), 0, 2)
		jukebox.choice = str(cf.get_value("audio", "tune", Jukebox.MIX))

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	for h: Horn in [_horn, _horn_other]:
		add_child(h)
	_voice = AudioStreamPlayer.new()
	_voice.volume_db = -9.0
	add_child(_voice)
	for clip: String in CoPilot.clips():
		_voice_clips[clip] = load("res://assets/sfx/voice_%s.wav" % clip)

	for kind: String in HITS:
		_hits[kind] = range(HITS[kind]).map(func(i: int) -> AudioStreamWAV: return load("res://assets/sfx/%s_%d.wav" % [kind, i]))
	for clip: String in ["land", "water_in", "water_out", "ui_click", "ui_back", "ui_start", "ui_light", "ui_go", "ui_tick", "ui_checkpoint", "ui_lap", "ui_respawn", "ui_unlock", "ui_drop", "ui_record", "ui_done", "ui_lose"]:
		_hits[clip] = [load("res://assets/sfx/%s.wav" % clip)]
	for medal: String in MEDALS:
		_hits["medal_" + medal] = range(2).map(func(i: int) -> AudioStreamWAV: return load("res://assets/sfx/medal_%s_%d.wav" % [medal, i]))
	_clip_boost  = _make_sweep(160.0, 980.0, 0.38, 0.42, true)
	_clip_tier1  = _make_tone(659.25, 0.11, "sine", 0.28, 120.0)
	_clip_tier2  = _make_chord([783.99, 1174.66], 0.18, 0.30)
	_clip_jump   = _make_sweep(210.0, 620.0, 0.22, 0.26, false)
	_clip_thunder     = _make_thunder_rumble()
	_clip_blowoff    = _make_blowoff()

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
				_wet_player.stream_paused = true
			if _drift_player:
				_drift_player.stream_paused = true
			if _music_player:
				_music_db = -40.0
				_music_player.volume_db = _music_db
				_music_player.stream_paused = true
			for bed: String in _amb_beds: # comes back by itself through _update_ambience
				_amb_db[bed] = -50.0
				(_amb_beds[bed] as AudioStreamPlayer).stream_paused = true
			for av: AudioStreamPlayer in _amb_voices:
				av.stop()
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

## Called every frame: what can be heard around the track. height 0..1 = share of a mountain road already climbed,
## level_db lowers everything, for example while the game is paused.
func set_ambience(biome: String, weather: String, night: bool, height: float, level_db: float) -> void:
	_amb_level = level_db
	var high: float = snappedf(height, 0.05)
	var key := "%s|%s|%s|%.2f" % [biome, weather, night, high]
	if key == _amb_key:
		return
	_amb_key = key
	_amb_biome = biome
	_amb_night = night
	_amb_rainy = weather == "rain" or weather == "storm"
	_amb_want.clear()
	match biome:
		"sonnenwald":
			_amb_want["wind"] = lerpf(-5.0, 0.0, high)
			if night and not _amb_rainy:
				_amb_want["crickets"] = -7.0
		"regenwald":
			_amb_want["wind"] = -3.0
		"wueste":
			_amb_want["sand"] = 4.0 if weather == "sand" else -5.0
			_amb_want["howl"] = -2.0 if weather == "sand" else -11.0
			if night and weather != "sand":
				_amb_want["crickets"] = -12.0
		"lissabon":
			_amb_want["wind"] = -9.0
			if night and not _amb_rainy:
				_amb_want["crickets"] = -14.0
		"schneenacht":
			_amb_want["howl"] = 1.0 if weather == "storm" or weather == "snow" else -4.0
			_amb_want["wind"] = -8.0
	if high > 0.3: # the higher, the more wind whistles over the ridge
		_amb_want["howl"] = maxf(float(_amb_want.get("howl", -80.0)), lerpf(-14.0, 1.0, (high - 0.3) / 0.7))
	if weather == "fog": # fog swallows the distance
		for bed: String in _amb_want:
			_amb_want[bed] -= 3.0
	if _amb_rainy:
		_amb_want["rain"] = 5.0 if weather == "storm" else 1.0
	if weather == "storm":
		_amb_want["howl"] = maxf(float(_amb_want.get("howl", -80.0)), 0.0)

## Spectators: the closer, the louder. arrived / scared: the player has just reached them / one had to jump aside.
func set_crowd(closeness: float, arrived: bool, scared: bool) -> void:
	if scared and _gasp_pause <= 0.0:
		_gasp_pause = randf_range(1.8, 3.2)
		_crowd_pause = maxf(_crowd_pause, 1.0) # first the fright, then the cheering
		_play_crowd("gasp", randf_range(-8.5, -6.0), randf_range(0.94, 1.08))
	elif (arrived or closeness > 0.55) and _crowd_pause <= 0.0:
		_crowd_pause = randf_range(3.2, 5.5)
		_play_crowd(_amb_biome if CROWD.has(_amb_biome) and randf() < 0.4 else "cheer", lerpf(-14.0, -8.5, clampf(closeness, 0.0, 1.0)) + randf_range(-1.0, 1.0), randf_range(0.94, 1.06))

func _play_crowd(kind: String, db: float, pitch: float) -> void:
	var clips: Array = _crowd_clips[kind]
	var i: int = randi() % clips.size()
	if i == int(_crowd_last.get(kind, -1)):
		i = (i + 1 + randi() % (clips.size() - 1)) % clips.size()
	_crowd_last[kind] = i
	_play(clips[i], db, pitch)

func _update_ambience(delta: float) -> void:
	_crowd_pause -= delta
	_gasp_pause -= delta
	var silent: bool = muted or _app_suspended
	_amb_t += delta
	var gust: float = sin(_amb_t * 0.23) * 1.6 + sin(_amb_t * 0.61 + 1.0) * 1.2
	for bed: String in AMB_BEDS:
		var p: AudioStreamPlayer = _amb_beds[bed]
		var want: float = -50.0
		if not silent and _amb_want.has(bed):
			want = maxf(AMB_DB + _amb_level + float(_amb_want[bed]) + (gust if bed in ["wind", "howl", "sand"] else 0.0), -50.0)
		var db: float = move_toward(float(_amb_db[bed]), want, delta * (90.0 if silent else 16.0))
		_amb_db[bed] = db
		if db <= -49.9:
			if p.playing and not p.stream_paused:
				p.stream_paused = true
			continue
		p.volume_db = db
		if not p.playing:
			p.play(randf() * 5.0)
		p.stream_paused = false
	if silent:
		for v: AudioStreamPlayer in _amb_voices:
			v.stop()
	if silent or not AMB_CALLS.has(_amb_biome):
		return
	_amb_wait -= delta
	if _amb_wait > 0.0:
		return
	var row: Array = AMB_CALLS[_amb_biome]
	_amb_wait = randf_range(float(row[2]), float(row[3])) * (3.0 if _amb_rainy else 1.0)
	var calls: Array = row[1] if _amb_night else row[0]
	var id: String = calls.pick_random()
	if id == _amb_last:
		id = calls.pick_random()
	_amb_last = id
	for v: AudioStreamPlayer in _amb_voices:
		if not v.playing:
			var takes: Array = _amb_calls[id]
			_amb_take[id] = (int(_amb_take.get(id, randi())) + randi_range(1, maxi(takes.size() - 1, 1))) % takes.size()
			v.stream = takes[_amb_take[id]]
			v.volume_db = AMB_DB + _amb_level + randf_range(-1.0, 5.0)
			v.pitch_scale = randf_range(0.94, 1.06)
			v.play()
			return

## Called every frame with the track that fits the current screen; changes are faded.
func set_music(track: String, duck_db: float = 0.0) -> void:
	_music_duck = duck_db
	var extra: String = jukebox.preview if track == "menu" else jukebox.current
	if extra == "" or (jukebox.stream(extra) == null and jukebox.gave_up(extra)):
		_music_want = track
	elif jukebox.stream(extra) != null:
		_music_want = extra
	elif _music_want == "":
		_music_want = track # still loading: whatever plays goes on until the tune is there

func cycle_music_level() -> void:
	music_level = (music_level + 2) % 3
	_store_settings()

func step_tune(in_menu: bool) -> void:
	jukebox.step(in_menu)
	_store_settings()

func _store_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("audio", "music", music_level)
	cf.set_value("audio", "tune", jukebox.choice)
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
		var next: AudioStream = MUSIC.get(_music_track, jukebox.stream(_music_track))
		if next != null:
			_music_player.stream = next
			_music_player.play()
			tune_started.emit(_music_track)

## Gives the player's car its own engine and gearbox.
func set_engine(car_id: String) -> void:
	_engine_profile = EngineSound.profile(car_id)
	_gear = 0
	_shift_t = 0.0
	_load = 0.0
	_strain = 0.0
	if _engine_profile.has("silent"):
		for p: AudioStreamPlayer in _engine_players:
			p.volume_db = -80.0
		_layer_db.fill(-80.0)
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
	return minf(s / EngineSound.gear_top(_gear, gears), 1.12) * (TOP_GEAR_REVS if _gear == gears - 1 else 1.0)

func _process(delta: float) -> void:
	_update_voice(delta)
	_shift_t = maxf(_shift_t - delta, 0.0)
	_update_music(delta)
	_update_ambience(delta)
	_update_fade(delta)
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
		if _engine_profile.has("silent"):
			safe_db = -80.0
		_last_eng_db = safe_db
		var new_pitch: bool = absf(safe_pitch - _last_eng_pitch) > 0.005
		if new_pitch:
			_last_eng_pitch = safe_pitch
		var gains := EngineSound.mix(_last_eng_pitch * EngineSound.BASE_RPM, _load, _strain)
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
	_fade_t = 0.0
	for ep: AudioStreamPlayer in _engine_players + [_roll_player, _wet_player]:
		if ep.stream_paused:
			ep.stream_paused = false
		if not ep.playing:
			ep.play()
	if _drift_player.stream_paused:
		_drift_player.stream_paused = false
	if not _drift_player.playing:
		_drift_player.play()

## After the finish: engine, tyres and water fade away instead of being cut off, which would click.
func _update_fade(delta: float) -> void:
	if _fade_t <= 0.0:
		return
	_fade_t -= delta
	if _fade_t <= 0.0:
		stop_loops()
		return
	for p: AudioStreamPlayer in _engine_players + [_roll_player, _wet_player, _drift_player]:
		p.volume_db = maxf(p.volume_db - delta * 60.0 / FADE_OUT, -80.0)

func stop_loops() -> void:
	_loops_active = false
	_fade_t = 0.0
	for ep: AudioStreamPlayer in _engine_players:
		ep.volume_db = -80.0
		ep.stream_paused = true
	_layer_db.fill(-80.0)
	_last_eng_db = -80.0
	if _roll_player:
		_roll_player.volume_db = -80.0
		_roll_player.stream_paused = true
		_last_roll_db = -80.0
		_wet_player.volume_db = -80.0
		_wet_player.stream_paused = true
		_last_wet_db = -80.0
	if _drift_player:
		_drift_player.volume_db = -80.0
		_drift_player.stream_paused = true
		_last_drf_db = -80.0

func update_car_audio(speed_ratio: float, drifting: bool, boost_active: bool, airborne: bool, active_racing: bool, revving_at_line: bool = false, throttle: float = 0.0, surface: int = 0, grade: float = 0.0, steer: float = 0.0) -> void:
	# Self-heal any non-finite input or cached player state (prevents permanent NaN silence!)
	if not is_finite(speed_ratio) or not is_finite(_last_eng_db) or not is_finite(_last_eng_pitch) or not is_finite(_eng_pitch) or not is_finite(_last_drf_db) or not is_finite(_last_drf_pitch):
		_log_nan_count += 1
		if _log_nan_count <= 5 or _log_nan_count % 60 == 0:
			print("[AUDIO WARN] non-finite state sanitized! sr=%s (count=%d)" % [str(speed_ratio), _log_nan_count])
		speed_ratio = 0.0 if not is_finite(speed_ratio) else speed_ratio
		if not is_finite(_last_eng_db): _last_eng_db = -80.0
		if not is_finite(_last_eng_pitch) or not is_finite(_eng_pitch): _last_eng_pitch = 1.0; _eng_pitch = 1.0
		if not is_finite(_last_drf_db): _last_drf_db = -80.0; _drift_player.volume_db = -80.0
		if not is_finite(_last_drf_pitch): _last_drf_pitch = 1.0; _drift_player.pitch_scale = 1.0

	if muted or not active_racing or _app_suspended:
		if muted or _app_suspended:
			if _loops_active or _last_eng_db > -79.5 or _last_drf_db > -79.5:
				stop_loops()
		elif _loops_active:
			_loops_active = false # from here on the car makes no new sounds either
			_fade_t = FADE_OUT
		return
	start_loops()
	var s := clampf(speed_ratio, 0.0, 1.5)
	var revs := 0.0
	if revving_at_line:
		_gear = 0
	else:
		revs = _engine_revs(s)
	# revs: from idle in first gear up to the limiter, the higher gears stay in the upper range
	var low: float = float(_engine_profile.get("low", 0.22)) if revving_at_line or _gear == 0 else 0.60
	var share := clampf((s - 0.14) / 0.95, 0.0, 1.0) if revving_at_line else revs
	var target_pitch := lerpf(low, 1.60, share) + (0.0 if revving_at_line else (0.10 if boost_active else 0.0) + (0.12 if airborne else 0.0))
	target_pitch *= float(_engine_profile["pitch"]) * 4700.0 / EngineSound.BASE_RPM
	var want_load := clampf(share * 1.4, 0.0, 1.0) if revving_at_line else clampf(throttle, 0.0, 1.0)
	if _shift_t > 0.0:
		want_load = 0.0 # ignition cut while shifting
	if not revving_at_line:
		# What a driver hears at constant top speed: hills, corners, loose ground and small lifts of the foot
		_wander_t += get_process_delta_time()
		var turn := absf(steer) * clampf(s * 1.3, 0.0, 1.0)
		var strain := clampf(clampf(grade, -0.25, 0.25) * 5.0 + turn * 0.60, -1.0, 1.0)
		_strain = lerpf(_strain, strain, 0.06)
		var drift_slow := sin(_wander_t * 0.83) * 0.6 + sin(_wander_t * 2.7 + 1.3) * 0.4
		var flutter := sin(_wander_t * 31.0) * 0.5 + sin(_wander_t * 47.3) * 0.5
		var loose := 1.0 if ROLL_DB.has(surface) else 0.0
		target_pitch *= 1.0 - _strain * 0.12 + drift_slow * 0.038 * s + loose * s * (0.020 + flutter * 0.016)
		want_load *= 1.0 - turn * 0.40 - maxf(-_strain, 0.0) * 0.45 - maxf(drift_slow - 0.55, 0.0) * 0.5
	_load = lerpf(_load, want_load, 0.30)
	var target_eng_db := (-12.0 + share * 6.0) if revving_at_line else (-14.5 + minf(s * 0.5 + revs * 0.5, 1.0) * 5.0 + (2.0 if boost_active else 0.0) + maxf(_strain, 0.0) * 1.5)
	if _shift_t > 0.0:
		target_eng_db -= 4.0
	if _voice.playing and not CoPilot.is_enabled():
		_voice_queue.clear()
		_voice.stop() # switched off in the middle of a call
	if _voice.playing:
		target_eng_db -= 4.0
	_eng_pitch = lerpf(_eng_pitch, target_pitch, 0.28 if revving_at_line else 0.18)
	_set_player_params(
		_engine_player,
		lerpf(_last_eng_db, target_eng_db, 0.26 if revving_at_line else 0.18),
		_eng_pitch,
		true
	)

	# gravel, sand and snow under the wheels
	var target_roll_db := -80.0
	if ROLL_DB.has(surface) and not airborne and s > 0.03 and not _engine_profile.has("silent"):
		target_roll_db = float(ROLL_DB[surface]) + linear_to_db(clampf(s * 1.6, 0.05, 1.0)) + (4.0 if drifting else 0.0)
	var roll_db := lerpf(_last_roll_db, target_roll_db, 0.25)
	if absf(roll_db - _last_roll_db) > 0.08:
		_last_roll_db = roll_db
		_roll_player.volume_db = roll_db
	var roll_pitch := 0.80 + s * 0.50
	if absf(roll_pitch - _last_roll_pitch) > 0.01:
		_last_roll_pitch = roll_pitch
		_roll_player.pitch_scale = roll_pitch

	# puddles, streams and wet asphalt: in at once, out slowly
	var target_wet_db := -80.0
	if WET_DB.has(surface) and not airborne and s > 0.05:
		target_wet_db = float(WET_DB[surface]) + linear_to_db(clampf(s * 1.5, 0.05, 1.0))
	var wet_db := lerpf(_last_wet_db, target_wet_db, 0.5 if target_wet_db > _last_wet_db else 0.07)
	if absf(wet_db - _last_wet_db) > 0.08:
		_last_wet_db = wet_db
		_wet_player.volume_db = wet_db
		_wet_player.pitch_scale = 0.85 + s * 0.35

	var want_drift: bool = (drifting and not airborne and s > 0.22)
	var target_drift_db := (-15.5 + minf(s, 1.0) * 4.0 - (7.0 if ROLL_DB.has(surface) else 0.0)) if want_drift else -80.0
	var target_drift_pitch := 0.90 + s * 0.35
	_set_player_params(
		_drift_player,
		lerpf(_last_drf_db, target_drift_db, 0.22),
		lerpf(_last_drf_pitch, target_drift_pitch, 0.15),
		false
	)

func play_beep() -> void: _play_clip("ui_light", -5.0)
func play_go() -> void: _play_clip("ui_go", -3.0)
func play_boost(power: float = 1.0) -> void: _play(_clip_boost, -4.0 + randf_range(-1.0, 0.5), (0.92 + power * 0.16) * randf_range(0.95, 1.05))
func play_drift_tier(tier: int) -> void: _play(_clip_tier2 if tier >= 2 else _clip_tier1, -6.0, randf_range(0.98, 1.02))
func play_jump() -> void: _play(_clip_jump, -7.0 + randf_range(-1.5, 0.5), randf_range(0.93, 1.08))
func play_land() -> void:
	_play_clip("land", -5.0, randf_range(0.90, 1.10))
	_play_clip("bump", randf_range(-22.0, -14.0), randf_range(0.75, 0.95)) # another part of the car each time
func play_lap() -> void: _play_clip("ui_lap", -5.0)
func play_respawn() -> void: _play_clip("ui_respawn", -7.0)
func play_click() -> void: _play_clip("ui_click", -11.0, randf_range(0.98, 1.02))
func play_back() -> void: _play_clip("ui_back", -10.0)
func play_start() -> void: _play_clip("ui_start", -7.0)
func play_checkpoint() -> void: _play_clip("ui_checkpoint", -5.0)
## Last seconds of the time limit, a little more urgent each time
func play_tick(seconds_left: int) -> void: _play_clip("ui_tick", -12.0 + (3 - seconds_left) * 1.5, 1.0 + (3 - seconds_left) * 0.06)
const MEDALS: Array[String] = ["bronze", "silver", "gold"]
## 1 bronze, 2 silver, 3 gold: short chip tunes, two of each
func play_medal(medal: int) -> void: _play_clip("medal_" + MEDALS[medal - 1], -5.0)
## unlock, record, done or lose
func play_result(result: String) -> void: _play_clip("ui_" + result, -4.0)

## What was hit decides the clip, the force 0..1 its loudness and pitch; rolled: the car tumbles.
func play_hit(kind: String, force: float, rolled: bool = false) -> void:
	if not _loops_active:
		return
	var f := clampf(force, 0.0, 1.0)
	var db := lerpf(-15.0, -3.0, sqrt(f)) + float(HIT_DB.get(kind, 0.0))
	var pitch := randf_range(0.94, 1.06) * lerpf(1.08, 0.94, f) # heavy blows sound lower
	if kind == "car":
		_play_clip("bump" if f < 0.5 else "wall", db, pitch)
	elif kind == "crate":
		_play_clip("wood", db - 3.0, pitch * 1.12)
	elif kind != "fall":
		_play_clip(kind if _hits.has(kind) else "wall", db, pitch)
	if rolled or kind == "fall" or (f > 0.92 and not HIT_DB.has(kind) and kind != "crate"):
		_play_clip("crash", -2.5 if rolled else -6.0, randf_range(0.93, 1.05))

func play_hoof(surface: int, pace: float) -> void:
	var hard: bool = not ROLL_DB.has(surface) and not WET_DB.has(surface)
	_play_clip("hoof_hard" if hard else "hoof_soft", (-15.0 if hard else -10.0) + clampf(pace, 0.0, 1.0) * 4.0, randf_range(0.93, 1.07))

func play_splash(intensity: float = 0.7) -> void:
	_play_clip("splash", -10.0 + clampf(intensity, 0.0, 1.0) * 6.0, randf_range(0.88, 1.15))

func play_water_enter(intensity: float = 1.0) -> void:
	_play_clip("water_in", -8.0 + clampf(intensity, 0.0, 1.0) * 5.0, randf_range(0.90, 1.10))
	_play_clip("splash", -17.0 + randf_range(-3.0, 3.0), randf_range(0.80, 1.20))

func play_water_exit(intensity: float = 0.8) -> void:
	_play_clip("water_out", -11.0 + clampf(intensity, 0.0, 1.0) * 5.0, randf_range(0.90, 1.10))
	_play_clip("splash", -21.0 + randf_range(-3.0, 3.0), randf_range(0.95, 1.30))

func _play_clip(kind: String, db: float, pitch: float = 1.0) -> void:
	var clips: Array = _hits[kind]
	var i := randi() % clips.size()
	if clips.size() > 1 and i == int(_last_hit.get(kind, -1)):
		i = (i + 1) % clips.size() # never the same one twice in a row
	_last_hit[kind] = i
	_play(clips[i], db + (0.0 if kind.begins_with("ui_") else randf_range(-1.5, 1.0)), pitch)

func prepare_rev(car_id: String) -> void:
	if not EngineSound.profile(car_id).has("silent"):
		EngineSound.loops_for(car_id)

## A new car introduces itself: two blips of the throttle, a pony neighs.
func rev_up(car_id: String) -> void:
	if muted or _app_suspended:
		return
	var prof := EngineSound.profile(car_id)
	if prof.has("silent"):
		_horn.honk(car_id, car_id, 0.7)
		return
	var p := AudioStreamPlayer.new()
	p.stream = EngineSound.loops_for(car_id)[2] # full throttle, high revs
	var base: float = float(prof["pitch"]) * randf_range(0.97, 1.03)
	p.pitch_scale = base * 0.45
	p.volume_db = -30.0
	add_child(p)
	p.play()
	var tw := p.create_tween()
	for blip: Array in [[0.85, 0.22, 0.60, 0.26], [randf_range(1.18, 1.28), 0.42, 0.42, 1.0]]: # up to, in, down to, in
		tw.tween_property(p, "pitch_scale", base * float(blip[0]), blip[1]).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(p, "volume_db", -9.0, 0.08)
		tw.tween_property(p, "pitch_scale", base * float(blip[2]), blip[3]).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(p, "volume_db", -17.0 if blip[3] < 0.5 else -42.0, blip[3])
	tw.tween_callback(p.queue_free)

## Called every frame while driving. True when a new honk begins.
func update_horn(held: bool, car: String, id: String) -> bool:
	if muted or _app_suspended:
		_horn.silence()
		_horn_other.silence()
		return false
	if not held:
		_horn.release()
		return false
	if _horn.is_held():
		return false
	_horn.press(car, id)
	return true

func horn_of_rival(car: String, id: String, distance: float) -> void:
	if not muted and not _app_suspended:
		_horn_other.honk(car, id, randf_range(0.18, 0.42), -13.0 - distance * 0.25)

func try_horn(car: String, id: String) -> void:
	if not muted and not _app_suspended:
		_horn.honk(car, id, 1.5 if id == "tatue" else 0.7)

## Co-driver over the radio; the engine steps back a little meanwhile.
func say(clips: PackedStringArray) -> void:
	if clips.is_empty() or muted or _app_suspended or not CoPilot.is_enabled():
		return
	_voice_queue = clips
	_say_next(0.0)

## Several calls become one transmission: each clip follows right away, without the radio clicks where they meet.
func _say_next(from: float) -> void:
	var clip: AudioStreamWAV = _voice_clips[_voice_queue[0]]
	_voice_queue.remove_at(0)
	_voice_left = clip.get_length() - from - (0.0 if _voice_queue.is_empty() else CoPilot.POST)
	_voice.stream = clip
	_voice.play(from)

func _update_voice(delta: float) -> void:
	if _voice_queue.is_empty():
		return
	_voice_left -= delta
	if _voice_left <= 0.0:
		_say_next(CoPilot.PRE)

func is_talking() -> bool:
	return _voice.playing or not _voice_queue.is_empty()

func play_thunder(intensity: float = 1.0) -> void:
	var iv: float = clampf(intensity, 0.25, 1.0)
	_play(_clip_thunder, -11.5 + iv * 5.5 + randf_range(-1.5, 1.0), 0.84 + randf() * 0.28)
## Strong ones boom, weak ones only pop; never the same clip twice in a row.
func play_backfire(strength: float) -> void:
	if not _loops_active:
		return
	var first: int = 0 if strength > 0.82 else 3
	_last_bang = first + (_last_bang - first + randi_range(1, 2)) % 3 if _last_bang >= first and _last_bang < first + 3 else first + randi() % 3
	_play(CLIPS_BANG[_last_bang], lerpf(-17.0, -9.5, clampf((strength - 0.65) / 0.35, 0.0, 1.0)), randf_range(0.92, 1.10))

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
