class_name RallyProgress
extends RefCounted

## Medals, championship targets & unlock rules. Everything is derived from the saved best times,
## so there is no separate unlock state that could get out of sync.

enum { NONE, BRONZE, SILVER, GOLD }

const MEDAL_NAMES: Array[String] = ["", "BRONZE", "SILBER", "GOLD"]
const MEDAL_COLORS: Array[Color] = [Color(1, 1, 1, 0.16), Color("#C98245"), Color("#C9D3DE"), Color("#FFC93C")]

## Target times in seconds per stage: bronze, silver, gold.
const STAGE_TARGETS: Array = [
	[32.5, 26.0, 22.5],
	[31.0, 25.0, 22.0],
	[36.5, 29.5, 26.0],
	[45.0, 37.5, 33.5],
]
const CHAMP_TIME_MARGIN := 1.04 # four clean stages in a row are harder than four single best runs
const RESTART_PENALTY := 10.0

const UNLOCK_TEXT: Dictionary = {
	"sapporo_b22": "Medaille auf 2 Etappen",
	"alpen_4s": "Meisterschaft beenden",
	"monza_b4": "Meisterschaft mit Silber",
}

static func champ_targets() -> Array:
	var out: Array = [0.0, 0.0, 0.0]
	for st: Array in STAGE_TARGETS:
		for i in range(3):
			out[i] += float(st[i])
	for i in range(3):
		out[i] = roundf(float(out[i]) * CHAMP_TIME_MARGIN)
	return out

static func medal_for(time: float, targets: Array) -> int:
	for m in [GOLD, SILVER, BRONZE]:
		if time <= float(targets[m - 1]):
			return m
	return NONE

## Empty text = the car may be driven, otherwise the condition that unlocks it.
static func lock_text(car_id: String, best_times: Dictionary, champ_best: float) -> String:
	var open := true
	match car_id:
		"sapporo_b22":
			var medals := 0
			for i in range(STAGE_TARGETS.size()):
				if best_times.has(str(i)) and medal_for(float(best_times[str(i)]), STAGE_TARGETS[i]) > NONE:
					medals += 1
			open = medals >= 2
		"alpen_4s":
			open = not is_inf(champ_best)
		"monza_b4":
			open = medal_for(champ_best, champ_targets()) >= SILVER
	return "" if open else str(UNLOCK_TEXT[car_id])
