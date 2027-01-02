class_name RallyProgress
extends RefCounted

## Medal rules: target times per track and car class, places in Rallye-Cross. What was earned is stored by Career.

enum { NONE, BRONZE, SILVER, GOLD }

const MEDAL_NAMES: Array[String] = ["", "BRONZE", "SILBER", "GOLD"]
const MEDAL_COLORS: Array[Color] = [Color(1, 1, 1, 0.16), Color("#C98245"), Color("#C9D3DE"), Color("#FFC93C")]

## Quickest clean run in seconds per track and class, found by simulation: every car drove every track many times while
## corner speed and line were improved bit by bit. Only the ponies (P) have free, generous times. Order as in CLASSES. Rallye-Cross counts places instead.
## To be measured again when tracks or the handling change.
const CLASSES: Array[String] = ["C", "B", "B+", "A", "S", "E", "P"] # E and P are the hidden ones
const BEST: Dictionary = {
	"nordic_valley": [30.9, 26.7, 24.2, 24.2, 21.3, 32.6, 40.5],
	"erntestrasse": [35.7, 31.9, 30.4, 27.9, 26.6, 40.0, 50.2],
	"muehlenwinkel": [39.1, 33.8, 30.2, 29.5, 27.5, 41.8, 52.3],
	"huegelland": [42.2, 35.7, 34.4, 31.3, 29.9, 43.1, 58.6],
	"sonnwend": [47.5, 40.6, 36.8, 35.8, 32.4, 50.6, 62.2],
	"farnpfad": [41.1, 35.4, 32.0, 28.5, 27.0, 40.6, 51.8],
	"monsunpiste": [38.4, 33.0, 31.1, 29.8, 28.1, 42.1, 53.3],
	"schlammgraben": [54.5, 46.8, 42.3, 38.4, 36.6, 53.4, 69.2],
	"pine_ridge": [31.2, 26.7, 24.5, 22.5, 21.3, 31.8, 40.5],
	"donnerwald": [58.6, 49.9, 45.7, 40.3, 38.6, 60.5, 73.9],
	"duenenweg": [38.1, 32.2, 30.7, 27.7, 26.7, 38.5, 50.7],
	"salzpfanne": [49.8, 43.9, 40.2, 38.0, 35.6, 54.3, 67.6],
	"schlangenschlucht": [44.5, 38.8, 35.9, 33.1, 32.3, 45.0, 60.1],
	"amber_canyon": [37.4, 32.1, 30.0, 28.0, 25.8, 38.7, 49.0],
	"samum": [52.1, 45.0, 42.5, 38.6, 36.3, 53.5, 68.6],
	"winterdorf": [29.9, 27.0, 25.1, 23.0, 22.3, 31.2, 42.3],
	"eissee": [48.9, 41.8, 38.6, 37.3, 33.4, 49.1, 63.5],
	"eislabyrinth": [48.8, 43.6, 39.4, 37.4, 36.1, 51.4, 68.6],
	"fjord_hairpins": [43.9, 39.0, 35.2, 34.0, 32.3, 46.4, 61.4],
	"polarnacht": [59.9, 50.9, 47.7, 45.6, 42.6, 64.5, 80.9],
	"waldpass": [37.2, 32.8, 31.8, 29.7, 28.9, 41.3, 52.0],
	"nebelpass": [43.8, 37.2, 34.9, 33.0, 30.8, 47.2, 55.4],
	"canyon_aufstieg": [59.1, 52.0, 48.4, 45.8, 43.4, 66.4, 78.1],
	"gletscherpass": [65.9, 57.1, 53.9, 52.5, 49.2, 69.5, 88.6],
	"baixa": [38.1, 34.2, 33.6, 32.1, 30.5, 43.8, 49.9],
	"uferstrasse": [41.0, 38.3, 37.7, 36.5, 33.9, 48.9, 53.7],
	"alfama": [38.5, 35.2, 34.2, 32.9, 32.1, 41.5, 50.4],
	"sieben_huegel": [38.0, 33.8, 32.4, 30.0, 28.5, 43.4, 49.8],
	"lichternacht": [47.9, 44.0, 42.4, 41.2, 40.2, 51.9, 62.7],
}
## Gold times of the Wüstentour. Its vehicles are equally quick, so there is one for all of them.
const DESERT_BEST: Dictionary = {
	"duenenmeer": 46.5,
	"salzsee": 53.0,
	"felsental": 54.5,
	"oasennacht": 76.5,
}
## Share of that run a good player needs, from the best times of a real one on 18 tracks. The others have the average.
const DRIVEN: Dictionary = {
	"nordic_valley": 0.859,
	"erntestrasse": 0.902,
	"muehlenwinkel": 0.916,
	"huegelland": 0.858,
	"sonnwend": 0.922,
	"farnpfad": 0.863,
	"monsunpiste": 0.926,
	"schlammgraben": 0.846,
	"pine_ridge": 0.880,
	"donnerwald": 0.942,
	"duenenweg": 0.859,
	"salzpfanne": 0.880,
	"schlangenschlucht": 0.807,
	"amber_canyon": 0.919,
	"samum": 0.893,
	"winterdorf": 0.878,
	"eissee": 0.879,
	"eislabyrinth": 0.904,
	"fjord_hairpins": 0.864,
	"polarnacht": 0.934,
	"waldpass": 0.902,
	"nebelpass": 0.902,
	"canyon_aufstieg": 0.902,
	"gletscherpass": 0.902,
}
## The same for class C, from twenty relaxed runs in it: gold lies about 3 % below them.
const DRIVEN_C: Dictionary = {
	"nordic_valley": 0.911,
	"erntestrasse": 0.956,
	"muehlenwinkel": 0.967,
	"huegelland": 0.863,
	"sonnwend": 0.946,
	"farnpfad": 0.863,
	"monsunpiste": 0.982,
	"schlammgraben": 0.877,
	"pine_ridge": 0.880,
	"donnerwald": 0.997,
	"duenenweg": 0.859,
	"salzpfanne": 0.880,
	"schlangenschlucht": 0.807,
	"amber_canyon": 0.919,
	"samum": 0.893,
	"winterdorf": 0.904,
	"eissee": 0.905,
	"eislabyrinth": 0.931,
	"fjord_hairpins": 0.890,
	"polarnacht": 0.962,
	"waldpass": 0.929,
	"nebelpass": 0.929,
	"canyon_aufstieg": 0.929,
	"gletscherpass": 0.929,
}
## Bronze, silver and gold as a share of all three together.
const MEDAL_PACE: Array[float] = [1.35, 1.15, 1.0]
const NOT_DRIVEN := [0.90, 0.92] # for stages without runs of a real player; class C
const CHAMP_TIME_MARGIN := 1.06 # clean stages in a row are harder than single best runs, and repairs cost time
const CHAMP_RESTARTS := 3 # for all stages of a championship together
const JOKER_PENALTY := 15.0

static func targets(track_id: String, car_class: String) -> Array:
	if DESERT_BEST.has(track_id):
		return MEDAL_PACE.map(func(p: float) -> float: return ceilf(float(DESERT_BEST[track_id]) * p * 2.0) * 0.5)
	var best: float = BEST[track_id][CLASSES.find(car_class)]
	if car_class != "P":
		best *= float(DRIVEN_C.get(track_id, NOT_DRIVEN[1]) if car_class == "C" else DRIVEN.get(track_id, NOT_DRIVEN[0]))
	return MEDAL_PACE.map(func(p: float) -> float: return ceilf(best * p * 2.0) * 0.5)

## For the whole championship or, while it is running, for the first stages of it.
static func champ_targets(key: String, car_class: String, stages: int = 99) -> Array:
	var out: Array = [0.0, 0.0, 0.0]
	for t: Dictionary in TrackCatalog.champ_stages(key).slice(0, stages):
		for i in range(3):
			out[i] += float(targets(t["id"], car_class)[i])
	for i in range(3):
		out[i] = roundf(float(out[i]) * CHAMP_TIME_MARGIN)
	return out

static func medal_for(time: float, goals: Array) -> int:
	for m in [GOLD, SILVER, BRONZE]:
		if time <= float(goals[m - 1]):
			return m
	return NONE

static func medal_for_place(place: int) -> int:
	return clampi(4 - place, NONE, GOLD) if place > 0 else NONE
