class_name ScenarioCatalog
extends RefCounted

## Loads ScenarioTuning .tres presets once and maps them to Rallye stages.

const PATHS: Array[String] = [
	"res://resources/scenarios/sonnenwald.tres",
	"res://resources/scenarios/regenwald.tres",
	"res://resources/scenarios/wueste.tres",
	"res://resources/scenarios/schneenacht.tres",
]

static var _cache: Array[ScenarioTuning] = []

static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	for p: String in PATHS:
		var res := load(p) as ScenarioTuning
		if res == null:
			res = ScenarioTuning.new()
		_cache.append(res)

static func count() -> int:
	_ensure_loaded()
	return _cache.size()

static func get_scenario(idx: int) -> ScenarioTuning:
	_ensure_loaded()
	var n: int = _cache.size()
	return _cache[((idx % n) + n) % n]

static func get_by_id(scn_id: String) -> ScenarioTuning:
	_ensure_loaded()
	for s: ScenarioTuning in _cache:
		if s.id == scn_id:
			return s
	return _cache[0]

static func get_for_stage(stage_idx: int) -> ScenarioTuning:
	match stage_idx:
		1:
			return get_by_id("regenwald")
		2:
			return get_by_id("wueste")
		3:
			return get_by_id("schneenacht")
		_:
			return get_by_id("sonnenwald")
