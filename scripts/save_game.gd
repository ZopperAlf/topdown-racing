class_name SaveGame
extends RefCounted

## Best times, places, championships, daily track and unlocked cars in one file.
## The first start takes over the results from before the track catalog existed.

const PATH := "user://bauhaus_gp_progress.json"
const OLD_RALLY_PATH := "user://bauhaus_gp_rally.json"

## Targets & rules from before the catalog, only needed to keep cars that were already unlocked.
const OLD_TARGETS: Array = [[32.5, 26.0, 22.5], [31.0, 25.0, 22.0], [36.5, 29.5, 26.0], [45.0, 37.5, 33.5]]
const OLD_CHAMP_SILVER := 123.0

var cars: Array = [] # ids of unlocked cars
var daily: Dictionary = {} # { date, metres, rest }
var _times: Dictionary = {}
var _places: Dictionary = {}
var _champs: Dictionary = {}

## The mountain roads became steeper and slower: their old times stay in the file but count no longer.
static func time_key(id: String) -> String:
	return id + "_steep2" if str(TrackCatalog.by_id(id).get("kind", "")) == "hill" else id

func time(id: String) -> float:
	return float(_times.get(time_key(id), INF))

func place(id: String) -> int:
	return int(_places.get(id, 0))

func champ(biome: String) -> float:
	return float(_champs.get(biome, INF))

func add_time(id: String, t: float) -> bool:
	if t >= time(id):
		return false
	_times[time_key(id)] = t
	store()
	return true

func add_place(id: String, p: int) -> bool:
	if place(id) > 0 and p >= place(id):
		return false
	_places[id] = p
	store()
	return true

func add_champ(biome: String, t: float) -> bool:
	if t >= champ(biome):
		return false
	_champs[biome] = t
	store()
	return true

## Result on today's track: further is better, at the finish the remaining time counts.
func add_daily(date: String, metres: float, rest: float) -> bool:
	if str(daily.get("date", "")) == date:
		var old_m: float = float(daily["metres"])
		if metres < old_m or (metres == old_m and rest <= float(daily["rest"])):
			return false
	daily = { "date": date, "metres": metres, "rest": rest }
	store()
	return true

func load_file() -> void:
	var d := _read(PATH)
	if d.is_empty():
		_take_over_old_results()
		return
	_times = d.get("times", {})
	_places = d.get("places", {})
	_champs = d.get("champs", {})
	cars = d.get("cars", [])
	daily = d.get("daily", {})

func store() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({ "times": _times, "places": _places, "champs": _champs, "cars": cars, "daily": daily }))
		f.close()

func _take_over_old_results() -> void:
	var old := _read(OLD_RALLY_PATH)
	if old.is_empty():
		return
	var best: Dictionary = old.get("best_times", {})
	var medals := 0
	for t: Dictionary in TrackCatalog.RALLY:
		if t.has("legacy") and best.has(str(t["legacy"])):
			var sec: float = float(best[str(t["legacy"])])
			_times[t["id"]] = sec
			if sec <= float(OLD_TARGETS[int(t["legacy"])][0]):
				medals += 1
	var champ_best: float = float(old.get("champ_best", -1.0))
	if medals >= 2:
		cars.append("sapporo_b22")
	if champ_best > 0.0:
		cars.append("alpen_4s")
		if champ_best <= OLD_CHAMP_SILVER:
			cars.append("monza_b4")
	store()

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}
