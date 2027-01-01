class_name AiStyle
extends RefCounted

## Driving characters of the three opponents (by grid slot).
## pace: top speed share at start -> end of the race, brake: corner entry speed, wander: how much they vary
## their line, apex: how far they cut corners, error: chance of a mistake per corner (higher under pressure),
## attack: how early they pull out to pass, defend: covers the player's line, patient: lifts instead of bumping.

const NEUTRAL := { "label": "", "pace": [0.95, 0.95], "brake": 1.0, "wander": 3.0, "apex": 3.2, "error": 0.0, "attack": 12.0, "defend": 0.0, "patient": false }
const DRIVERS := [
	{ "label": "RUHIG", "pace": [0.95, 0.96], "brake": 0.95, "wander": 1.0, "apex": 3.0, "error": 0.01, "attack": 11.0, "defend": 0.0, "patient": true },
	{ "label": "ANGREIFER", "pace": [0.965, 0.92], "brake": 1.07, "wander": 3.4, "apex": 3.8, "error": 0.045, "attack": 18.0, "defend": 0.25, "patient": false },
	{ "label": "STARKES FINALE", "pace": [0.90, 0.98], "brake": 1.0, "wander": 0.5, "apex": 3.3, "error": 0.015, "attack": 13.0, "defend": 0.75, "patient": false },
]

static func for_slot(car_index: int) -> Dictionary:
	return NEUTRAL if car_index <= 0 else DRIVERS[(car_index - 1) % DRIVERS.size()]
