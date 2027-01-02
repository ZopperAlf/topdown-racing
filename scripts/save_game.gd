class_name SaveGame
extends RefCounted

## Best times, places, championships, daily track, the career (points, medals, unlocks) and the workshop in one file.
## The first start takes over the results from before the track catalog existed.

const PATH := "user://bauhaus_gp_progress.json"
const CHAMP_REV := "_r2" # the stages changed, older total times do not count
const DAILY_KEY := "daily_"
const OLD_RALLY_PATH := "user://bauhaus_gp_rally.json"

var points: int = 0
var unlocked: Array = [] # ids from Career.ITEMS
var parts: Array = [] # bought in the workshop, see CarParts.key()
var builds: Dictionary = {} # car id -> { slot: option }
var favourites: Dictionary = {} # class -> id of the car driven in it
var last_class: String = "B"
var _medals: Dictionary = {} # best medal already paid per track, not derived from the times: those are older than the career
var car_medals: Dictionary = {} # car id -> { track key: best medal of this car }, only shown, coins are paid per track
var seen_lands: Array = [] # countries whose title card has been shown
var hints: int = 0 # hints of the first race already shown, see FirstHints
var daily: Dictionary = {} # { date, metres, rest }
var _times: Dictionary = {}
var old_times: Dictionary = {} # best times from before the last fresh start, only for the text file of the dev mode
const TIMES_REV := 1 # one more: everybody starts again without best times, medals and points stay
var _places: Dictionary = {}
var _champs: Dictionary = {}

## The mountain roads became faster: their old times stay in the file but count no longer.
static func time_key(id: String) -> String:
	var spec: Dictionary = TrackCatalog.by_id(id)
	if str(spec.get("kind", "")) == "hill":
		return id + "_fast"
	return "%s_r%d" % [id, int(spec["rev"])] if spec.has("rev") else id

## Medals stay when a track gets new target times.
static func medal_key(id: String) -> String:
	return id + "_steep2" if str(TrackCatalog.by_id(id).get("kind", "")) == "hill" else id

func time(id: String) -> float:
	return float(_times.get(time_key(id), INF))

func place(id: String) -> int:
	return int(_places.get(id, 0))

func champ(biome: String) -> float:
	return float(_champs.get(biome + CHAMP_REV, INF))

func build(car: String) -> Dictionary:
	return (builds.get(car, {}) as Dictionary).duplicate()

func medal(key: String) -> int:
	return int(_medals.get(key, 0))

## The car that is driven from now on, and the favourite of its class.
func choose_car(cls: String, id: String) -> void:
	if (last_class != cls and cls != CarCatalog.DESERT) or str(favourites.get(cls, "")) != id:
		if cls != CarCatalog.DESERT: # only in its own mode
			last_class = cls
		favourites[cls] = id
		store()

## Only raises a medal. Of the daily tracks just the last one is kept.
func set_medal(key: String, m: int) -> void:
	if m <= medal(key):
		return
	if key.begins_with(DAILY_KEY):
		for old: String in _medals.keys():
			if old.begins_with(DAILY_KEY):
				_medals.erase(old)
	_medals[key] = m

func car_medal(car: String, key: String) -> int:
	return int((car_medals.get(car, {}) as Dictionary).get(key, 0))

func set_car_medal(car: String, key: String, m: int) -> void:
	if m <= car_medal(car, key):
		return
	var of_car: Dictionary = car_medals.get_or_add(car, {})
	if key.begins_with(DAILY_KEY):
		for old: String in of_car.keys():
			if old.begins_with(DAILY_KEY):
				of_car.erase(old)
	of_car[key] = m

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
	_champs[biome + CHAMP_REV] = t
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
		_start_times_afresh()
		return
	_times = d.get("times", {})
	old_times = d.get("old_times", {})
	_places = d.get("places", {})
	_champs = d.get("champs", {})
	daily = d.get("daily", {})
	# Files from before the career have none of these: everybody starts at zero, only the results stay
	points = int(d.get("points", 0))
	unlocked = d.get("unlocked", [])
	_medals = d.get("medals", {})
	car_medals = d.get("car_medals", {})
	parts = d.get("parts", [])
	builds = d.get("builds", {})
	for b: Dictionary in builds.values():
		if str(b.get("lamps", "")) == "none":
			b.erase("lamps") # no car has lamps ex works any more
	seen_lands = d.get("seen_lands", [])
	hints = int(d.get("hints", 0 if seen_lands.is_empty() else FirstHints.DONE)) # whoever has driven before knows all that
	favourites = d.get("favourites", {})
	last_class = str(d.get("last_class", "B"))
	if int(d.get("times_rev", 0)) < TIMES_REV:
		_start_times_afresh()

func _start_times_afresh() -> void:
	if _times.is_empty() and _champs.is_empty():
		return
	old_times = _times
	_times = {}
	_champs = {}
	store()

func store() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({ "times_rev": TIMES_REV, "old_times": old_times, "times": _times, "places": _places, "champs": _champs, "daily": daily, "points": points, "unlocked": unlocked, "medals": _medals, "car_medals": car_medals, "parts": parts, "builds": builds, "seen_lands": seen_lands, "hints": hints, "favourites": favourites, "last_class": last_class }))
		f.close()

func _take_over_old_results() -> void:
	var old := _read(OLD_RALLY_PATH)
	if old.is_empty():
		return
	var best: Dictionary = old.get("best_times", {})
	for t: Dictionary in TrackCatalog.RALLY:
		if t.has("legacy") and best.has(str(t["legacy"])):
			_times[t["id"]] = float(best[str(t["legacy"])])
	store()

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}
