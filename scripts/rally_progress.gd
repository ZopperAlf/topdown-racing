class_name RallyProgress
extends RefCounted

## Medal rules: target times per track and car class, places in Rallye-Cross. What was earned is stored by Career.

enum { NONE, BRONZE, SILVER, GOLD }

const MEDAL_NAMES: Array[String] = ["", "BRONZE", "SILBER", "GOLD"]
const MEDAL_COLORS: Array[Color] = [Color(1, 1, 1, 0.16), Color("#C98245"), Color("#C9D3DE"), Color("#FFC93C")]

## Target times in seconds per track for the fastest class: bronze, silver, gold. Rallye-Cross counts places instead.
const TARGETS: Dictionary = {
	"nordic_valley": [30.0, 26.0, 22.5],
	"erntestrasse": [33.5, 29.5, 26.0],
	"muehlenwinkel": [34.0, 31.5, 28.0],
	"huegelland": [34.0, 30.0, 26.5],
	"sonnwend": [41.5, 36.5, 32.5],
	"farnpfad": [34.0, 30.0, 26.5],
	"monsunpiste": [34.0, 30.0, 26.5],
	"schlammgraben": [43.0, 39.0, 33.5],
	"pine_ridge": [28.5, 25.0, 22.0],
	"donnerwald": [49.0, 44.0, 37.0],
	"duenenweg": [31.5, 27.5, 24.5],
	"salzpfanne": [41.0, 36.0, 32.0],
	"schlangenschlucht": [37.5, 36.5, 33.0],
	"amber_canyon": [33.5, 29.5, 26.0],
	"samum": [45.0, 39.5, 35.0],
	"winterdorf": [24.5, 21.5, 19.0],
	"eissee": [37.0, 33.0, 29.0],
	"eislabyrinth": [42.5, 39.0, 33.0],
	"fjord_hairpins": [41.5, 37.5, 33.5],
	"polarnacht": [48.5, 45.0, 39.0],
	"waldpass": [35.5, 31.5, 28.0],
	"nebelpass": [47.5, 42.5, 37.5],
	"canyon_aufstieg": [53.5, 47.5, 42.0],
	"gletscherpass": [63.0, 56.0, 49.5],
}
## How much more time the slower classes get on stages and on mountain roads (power counts more uphill).
## Measured with the same driver in every car on all tracks.
const CLASS_PACE: Dictionary = { "E": [1.50, 1.40], "P": [1.90, 1.80], "C": [1.44, 1.33], "B": [1.21, 1.17], "B+": [1.12, 1.12], "A": [1.065, 1.06], "S": [1.0, 1.0] }
const CHAMP_TIME_MARGIN := 1.04 # clean stages in a row are harder than single best runs
const CHAMP_RESTARTS := 3 # for all stages of a championship together
const JOKER_PENALTY := 15.0

static func targets(track_id: String, car_class: String) -> Array:
	var pace: float = CLASS_PACE[car_class][1 if str(TrackCatalog.by_id(track_id).get("kind", "")) == "hill" else 0]
	return (TARGETS[track_id] as Array).map(func(t: float) -> float: return roundf(t * pace * 2.0) * 0.5)

## For the whole championship or, while it is running, for the first stages of it.
static func champ_targets(biome: String, car_class: String, stages: int = 99) -> Array:
	var out: Array = [0.0, 0.0, 0.0]
	for t: Dictionary in TrackCatalog.of_kind("rally", biome).slice(0, stages):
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
