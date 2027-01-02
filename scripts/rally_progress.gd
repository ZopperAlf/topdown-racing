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
	"erntestrasse": [36.6, 31.9, 30.4, 27.7, 26.4, 40.0, 50.2],
	"muehlenwinkel": [38.6, 32.0, 29.8, 27.8, 26.4, 40.1, 50.2],
	"huegelland": [42.5, 36.6, 35.3, 32.9, 31.7, 44.3, 60.2],
	"sonnwend": [45.3, 40.6, 35.7, 34.6, 31.8, 49.1, 60.4],
	"farnpfad": [40.7, 34.5, 31.4, 28.5, 27.0, 40.2, 51.3],
	"monsunpiste": [38.4, 32.8, 31.1, 29.8, 28.0, 42.0, 53.2],
	"schlammgraben": [54.5, 46.8, 42.3, 38.4, 36.4, 53.4, 69.2],
	"pine_ridge": [31.2, 26.7, 24.5, 22.5, 21.3, 31.8, 40.5],
	"donnerwald": [59.3, 49.9, 45.7, 41.5, 39.3, 61.2, 74.7],
	"duenenweg": [38.1, 32.1, 30.7, 28.4, 26.7, 38.5, 50.7],
	"salzpfanne": [50.6, 43.9, 40.2, 38.2, 35.6, 54.3, 67.6],
	"schlangenschlucht": [44.5, 39.0, 35.1, 33.0, 31.5, 44.8, 59.8],
	"amber_canyon": [37.4, 32.1, 30.0, 28.0, 25.8, 38.7, 49.0],
	"samum": [53.3, 45.0, 42.5, 38.6, 36.1, 53.5, 68.6],
	"winterdorf": [29.9, 26.5, 24.7, 23.0, 22.2, 31.1, 42.2],
	"eissee": [48.9, 41.8, 38.6, 37.3, 33.4, 49.1, 63.5],
	"eislabyrinth": [48.8, 43.6, 39.4, 37.4, 36.1, 51.4, 68.6],
	"fjord_hairpins": [43.9, 39.0, 35.2, 34.0, 32.3, 46.4, 61.4],
	"polarnacht": [59.4, 51.0, 47.7, 46.5, 42.6, 64.5, 80.9],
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
	"duenenmeer": 47.0,
	"salzsee": 56.0,
	"felsental": 58.5,
	"oasennacht": 75.5,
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
const CHAMP_TIME_MARGIN := 1.04 # clean stages in a row are harder than single best runs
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
