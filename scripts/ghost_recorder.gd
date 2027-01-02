class_name GhostRecorder
extends RefCounted

## Records & replays the best run of one track with smooth linear interpolation.
## Time Trial and every rally stage have their own recorder & file.

const SAVE_PATH := "user://bauhaus_gp_ghost.json"
const SAMPLE_INTERVAL := 0.05 # 20 Hz

## File of a track. The ghosts from before the fresh start of all times stay untouched under their old names.
static func path_of(spec: Dictionary) -> String:
	return "user://bauhaus_gp_ghost2_%s.json" % SaveGame.time_key(spec["id"])

static func old_path_of(spec: Dictionary, key: String) -> String:
	return "user://bauhaus_gp_ghost_stage_%d.json" % int(spec["legacy"]) if spec.has("legacy") else "user://bauhaus_gp_ghost_%s.json" % key

var best_time: float = INF
var best_lap: float = INF
var best_frames: Array = []
var best_splits: Array = [] # rally checkpoint times of the best run
var on_old_heights: bool = false # recorded before the hills changed: playback puts the car on the road
var best_car: int = -1 # catalog index of the car that drove it, -1 = unknown (old files)
var save_path: String = SAVE_PATH

var _recording: Array = []
var _sample_accum: float = 0.0

## Whether the best run is shown while driving. It is recorded either way.
const SHOW_PATH := "user://bauhaus_gp_ghostview.cfg"
static var _shown: int = -1 # -1 = not loaded yet

static func is_shown() -> bool:
	if _shown < 0:
		var cf := ConfigFile.new()
		_shown = int(cf.get_value("ghost", "shown", 1)) if cf.load(SHOW_PATH) == OK else 1
	return _shown == 1

static func set_shown(on: bool) -> void:
	_shown = int(on)
	var cf := ConfigFile.new()
	cf.set_value("ghost", "shown", _shown)
	cf.save(SHOW_PATH)

func _init(path: String = SAVE_PATH) -> void:
	save_path = path

func load_best() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		var bt := float(parsed.get("best_time", -1.0))
		var bl := float(parsed.get("best_lap", -1.0))
		best_time = bt if bt > 0.0 else INF
		best_lap = bl if bl > 0.0 else INF
		var frames = parsed.get("frames", [])
		if typeof(frames) == TYPE_ARRAY:
			best_frames = frames
		var splits = parsed.get("splits", [])
		if typeof(splits) == TYPE_ARRAY:
			best_splits = splits
		best_car = int(parsed.get("car", -1))
		on_old_heights = int(parsed.get("heights", 1)) < 2

func save_if_better(total_time: float, lap_time: float, car_index: int = -1, splits: Array = []) -> bool:
	var improved := false
	if lap_time < best_lap:
		best_lap = lap_time
	if total_time < best_time and _recording.size() > 10:
		best_time = total_time
		best_frames = _recording.duplicate()
		best_splits = splits.duplicate()
		best_car = car_index
		on_old_heights = false
		improved = true
		var f := FileAccess.open(save_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({
				"best_time": best_time,
				"heights": 2,
				"best_lap": -1.0 if is_inf(best_lap) else best_lap,
				"frames": best_frames,
				"splits": best_splits,
				"car": best_car,
			}))
			f.close()
	return improved

func reset_recording() -> void:
	_recording.clear()
	_sample_accum = 0.0

func record_sample(t: float, pos: Vector3, yaw: float, pitch: float, roll: float, delta: float) -> void:
	_sample_accum += delta
	if _sample_accum >= SAMPLE_INTERVAL or _recording.is_empty():
		_sample_accum = 0.0
		var row: Array = [t, pos.x, pos.y, pos.z, yaw, pitch, roll]
		_recording.append(row.map(func(v: float) -> float: return snappedf(v, 0.001))) # keeps the file small

func has_ghost() -> bool:
	return best_frames.size() >= 2

func sample_ghost(t: float) -> Dictionary:
	if not has_ghost():
		return { "valid": false }
	var last_i := best_frames.size() - 1
	if t <= float(best_frames[0][0]):
		return _unpack(best_frames[0])
	if t >= float(best_frames[last_i][0]):
		return _unpack(best_frames[last_i])

	var lo := 0
	var hi := last_i
	while lo + 1 < hi:
		var mid: int = (lo + hi) >> 1
		if float(best_frames[mid][0]) <= t:
			lo = mid
		else:
			hi = mid
	var a: Array = best_frames[lo]
	var b: Array = best_frames[hi]
	var u := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001)
	return {
		"valid": true,
		"pos": Vector3(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u)),
		"yaw": lerp_angle(float(a[4]), float(b[4]), u),
		"pitch": lerpf(float(a[5]), float(b[5]), u),
		"roll": lerpf(float(a[6]), float(b[6]), u),
	}

func _unpack(a: Array) -> Dictionary:
	return {
		"valid": true,
		"pos": Vector3(float(a[1]), float(a[2]), float(a[3])),
		"yaw": float(a[4]),
		"pitch": float(a[5]),
		"roll": float(a[6]),
	}
