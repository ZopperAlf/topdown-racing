class_name RallyProgress
extends RefCounted

## Medals, championship targets & unlock rules. Medals are always derived from the saved times and places,
## so there is no separate medal state that could get out of sync.

enum { NONE, BRONZE, SILVER, GOLD }

const MEDAL_NAMES: Array[String] = ["", "BRONZE", "SILBER", "GOLD"]
const MEDAL_COLORS: Array[Color] = [Color(1, 1, 1, 0.16), Color("#C98245"), Color("#C9D3DE"), Color("#FFC93C")]

## Target times in seconds per track: bronze, silver, gold. Rallye-Cross counts places instead.
const TARGETS: Dictionary = {
	"nordic_valley": [32.5, 26.0, 22.5],
	"erntestrasse": [34.0, 29.5, 26.0],
	"muehlenwinkel": [37.0, 31.5, 28.0],
	"huegelland": [32.0, 27.0, 23.0],
	"sonnwend": [46.0, 39.5, 34.5],
	"farnpfad": [40.5, 33.0, 27.0],
	"monsunpiste": [33.5, 29.0, 25.5],
	"schlammgraben": [47.0, 39.0, 33.5],
	"pine_ridge": [31.0, 25.0, 22.0],
	"donnerwald": [53.5, 44.0, 37.0],
	"duenenweg": [36.0, 30.0, 25.5],
	"salzpfanne": [38.0, 32.5, 28.5],
	"schlangenschlucht": [41.0, 36.5, 33.0],
	"amber_canyon": [36.5, 29.5, 26.0],
	"samum": [54.5, 45.5, 39.0],
	"winterdorf": [25.5, 21.5, 18.5],
	"eissee": [41.5, 34.5, 29.0],
	"eislabyrinth": [46.0, 39.0, 33.0],
	"fjord_hairpins": [45.0, 37.5, 33.5],
	"polarnacht": [52.5, 45.0, 39.0],
	"waldpass": [41.5, 35.5, 30.5],
	"nebelpass": [56.5, 45.0, 38.5],
	"canyon_aufstieg": [61.0, 50.0, 43.5],
	"gletscherpass": [81.5, 64.5, 53.5],
}
const CHAMP_TIME_MARGIN := 1.04 # clean stages in a row are harder than single best runs
const RESTART_PENALTY := 10.0
const JOKER_PENALTY := 15.0

static func targets(track_id: String) -> Array:
	return TARGETS.get(track_id, [60.0, 50.0, 45.0])

static func champ_targets(biome: String) -> Array:
	var out: Array = [0.0, 0.0, 0.0]
	for t: Dictionary in TrackCatalog.of_kind("rally", biome):
		for i in range(3):
			out[i] += float(targets(t["id"])[i])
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
