class_name SurfaceCatalog
extends RefCounted

## Loads SurfaceTuning .tres resources once and provides fast lookup by surface ID (0..14).

const PATHS: Array[String] = [
	"res://resources/surfaces/asphalt.tres",
	"res://resources/surfaces/kies.tres",
	"res://resources/surfaces/sand.tres",
	"res://resources/surfaces/erde.tres",
	"res://resources/surfaces/pfuetze.tres",
	"res://resources/surfaces/bach.tres",
	"res://resources/surfaces/matsch.tres",
	"res://resources/surfaces/schnee.tres",
	"res://resources/surfaces/eis.tres",
	"res://resources/surfaces/nass.tres",
	"res://resources/surfaces/tiefsand.tres",
	"res://resources/surfaces/tiefschnee.tres",
	"res://resources/surfaces/piste.tres", # this and the next two only in the open desert
	"res://resources/surfaces/salz.tres",
	"res://resources/surfaces/losersand.tres",
]

static var _cache: Array[SurfaceTuning] = []
static var _defaults: Array[Dictionary] = []

static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	for i in range(PATHS.size()):
		var res := load(PATHS[i]) as SurfaceTuning
		if res == null:
			res = SurfaceTuning.new()
			res.surface_id = i
		else:
			res = res.duplicate(true) as SurfaceTuning
		_cache.append(res)
		_defaults.append({
			"speed_mult": res.speed_mult,
			"drag_add": res.drag_add,
			"grip_mult": res.grip_mult,
			"accel_mult": res.accel_mult,
			"wheelspin_mult": res.wheelspin_mult,
		})

static func count() -> int:
	_ensure_loaded()
	return _cache.size()

static func get_surface(surface_id: int) -> SurfaceTuning:
	_ensure_loaded()
	var idx: int = clampi(surface_id, 0, _cache.size() - 1)
	return _cache[idx]

static func reset_all_to_defaults() -> void:
	_ensure_loaded()
	for i in range(_cache.size()):
		var d: Dictionary = _defaults[i]
		_cache[i].speed_mult = float(d["speed_mult"])
		_cache[i].drag_add = float(d["drag_add"])
		_cache[i].grip_mult = float(d["grip_mult"])
		_cache[i].accel_mult = float(d["accel_mult"])
		_cache[i].wheelspin_mult = float(d["wheelspin_mult"])

static func export_overrides() -> Dictionary:
	_ensure_loaded()
	var out: Dictionary = {}
	for i in range(_cache.size()):
		var s := _cache[i]
		out[str(i)] = {
			"speed_mult": s.speed_mult,
			"drag_add": s.drag_add,
			"grip_mult": s.grip_mult,
			"accel_mult": s.accel_mult,
			"wheelspin_mult": s.wheelspin_mult,
		}
	return out

static func apply_overrides(data: Dictionary) -> void:
	_ensure_loaded()
	for k in data.keys():
		var idx: int = int(k)
		if idx < 0 or idx >= _cache.size():
			continue
		var d: Dictionary = data[k]
		var s := _cache[idx]
		if d.has("speed_mult"): s.speed_mult = float(d["speed_mult"])
		if d.has("drag_add"): s.drag_add = float(d["drag_add"])
		if d.has("grip_mult"): s.grip_mult = float(d["grip_mult"])
		if d.has("accel_mult"): s.accel_mult = float(d["accel_mult"])
		if d.has("wheelspin_mult"): s.wheelspin_mult = float(d["wheelspin_mult"])
