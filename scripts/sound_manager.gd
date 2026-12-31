class_name SoundManager
extends Node

## 100% procedural Bauhaus sound effects & looping engine/drift synthesis.
## Generates crisp AudioStreamWAV clips at startup — zero external audio files required.

const SAMPLE_RATE := 22050

var _engine_player: AudioStreamPlayer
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
var _clip_checkpoint: AudioStreamWAV
var _clip_click: AudioStreamWAV

var muted: bool = false

func _ready() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = _make_engine_loop()
	_engine_player.volume_db = -30.0
	_engine_player.bus = "Master"
	add_child(_engine_player)

	_drift_player = AudioStreamPlayer.new()
	_drift_player.stream = _make_drift_loop()
	_drift_player.volume_db = -80.0
	_drift_player.bus = "Master"
	add_child(_drift_player)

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
	_clip_checkpoint  = _make_arpeggio([587.33, 880.0], 0.065, 0.28)
	_clip_click      = _make_tone(880.0, 0.045, "square", 0.15, -180.0)

func start_loops() -> void:
	if not _engine_player.playing:
		_engine_player.play()
	if not _drift_player.playing:
		_drift_player.play()

func stop_loops() -> void:
	_engine_player.volume_db = -80.0
	_drift_player.volume_db = -80.0

func update_car_audio(speed_ratio: float, drifting: bool, boost_active: bool, airborne: bool, active_racing: bool) -> void:
	if muted or not active_racing:
		_engine_player.volume_db = lerpf(_engine_player.volume_db, -80.0, 0.2)
		_drift_player.volume_db = lerpf(_drift_player.volume_db, -80.0, 0.25)
		return
	start_loops()
	var s := clampf(speed_ratio, 0.0, 1.5)
	var target_pitch := 0.67 + s * 1.05 + (0.26 if boost_active else 0.0) + (0.11 if airborne else 0.0)
	var target_eng_db := -18.5 + minf(s, 1.0) * 6.5 + (2.5 if boost_active else 0.0)
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, target_pitch, 0.18)
	_engine_player.volume_db = lerpf(_engine_player.volume_db, target_eng_db, 0.18)

	var target_drift_db := (-15.5 + minf(s, 1.0) * 4.0) if (drifting and not airborne and s > 0.22) else -80.0
	var target_drift_pitch := 0.90 + s * 0.35
	_drift_player.volume_db = lerpf(_drift_player.volume_db, target_drift_db, 0.22)
	_drift_player.pitch_scale = lerpf(_drift_player.pitch_scale, target_drift_pitch, 0.15)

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
func play_splash(intensity: float = 0.7) -> void: _play(_clip_splash, -11.0 + clampf(intensity, 0.0, 1.0) * 4.5, 0.92 + randf() * 0.20)
func play_water_enter(intensity: float = 1.0) -> void: _play(_clip_water_enter, -5.5 + clampf(intensity, 0.0, 1.0) * 3.5, 0.94 + randf() * 0.14)
func play_water_exit(intensity: float = 0.8) -> void: _play(_clip_water_exit, -8.5 + clampf(intensity, 0.0, 1.0) * 3.5, 0.96 + randf() * 0.14)
func play_checkpoint() -> void: _play(_clip_checkpoint, -4.5)
func play_click() -> void: _play(_clip_click, -10.0)

func _play(clip: AudioStreamWAV, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or clip == null:
		return
	var p := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	p.stream = clip
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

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

func _make_engine_loop() -> AudioStreamWAV:
	# Warm harmonic motorsport purr (clean integer cycles for seamless loop)
	var dur := 0.25
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var base := 88.0 # 22 exact cycles in 0.25s
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := TAU * base * t
		var val := sin(p) * 0.42 + sin(p * 2.0) * 0.28 + sin(p * 3.0) * 0.14 + sin(p * 4.0) * 0.08
		val += sin(p * 0.5) * 0.16 # subtle boxer rumble
		s[i] = val * 0.45
	return _pack_wav(s, true)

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
	# Shimmering filtered noise burst evoking tires blasting through water/puddles
	var dur := 0.34
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var lp := 0.0
	var bp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp + (white - lp) * (0.28 + 0.35 * sin(u * PI))
		bp = bp + (lp - bp) * 0.55
		var env := minf(u * 22.0, 1.0) * pow(1.0 - u, 1.35)
		s[i] = clampf((lp - bp * 0.35) * env * 1.15, -1.0, 1.0) * 0.68
	return _pack_wav(s)

func _make_water_enter() -> AudioStreamWAV:
	# Deep plunging ker-SPLOOOSH when nose hits the river ford!
	var dur := 0.44
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(165.0, 48.0, pow(u, 0.55))
		phase += TAU * f / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp + (white - lp) * (0.18 + 0.42 * minf(u * 4.0, 1.0) * (1.0 - u * 0.55))
		var plunge := sin(phase) * pow(1.0 - u, 2.2) * 0.55
		var spray := lp * minf(u * 18.0, 1.0) * pow(1.0 - u, 1.15) * 0.92
		s[i] = clampf(plunge + spray, -1.0, 1.0) * 0.78
	return _pack_wav(s)

func _make_water_exit() -> AudioStreamWAV:
	# Crisp higher-pitched trailing hiss & wet tire drip as car climbs out of the river
	var dur := 0.36
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var lp := 0.0
	var prev := 0.0
	var hp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp + (white - lp) * (0.62 - u * 0.35)
		hp = 0.78 * (hp + lp - prev)
		prev = lp
		var env := minf(u * 12.0, 1.0) * pow(1.0 - u, 1.65)
		s[i] = clampf(hp * env * 1.1, -1.0, 1.0) * 0.62
	return _pack_wav(s)
