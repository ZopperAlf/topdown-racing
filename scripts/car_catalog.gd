class_name CarCatalog
extends RefCounted

## Roster of 5 distinct rally vehicles with authentic Art-of-Rally silhouettes
## and clear performance tiers (C -> S).
## Values map directly onto CarController physics (km/h display ≈ max_speed * 4.9).

const CARS: Array[Dictionary] = [
	{
		"id": "escort_rs1800",
		"name": "Ford Escort RS1800",
		"short": "ESCORT RS1800",
		"tier": "C",
		"tier_col": Color("#8A94A3"),
		"tag": "70er RWD · Leicht & driftfreudig",
		"model": "res://assets/models/car_escort.glb",
		"body": Color("#D96226"),
		"accent": Color("#F5ECE0"),
		"max_speed": 32.5,
		"accel": 20.0,
		"brake": 26.0,
		"steer_rate": 2.85,
		"drift_steer_mult": 1.62,
		"offroad_grip": 0.86,
		"boost_mult": 1.00,
		"wheelspin": 1.28,
		"wheel_x": 0.80,
		"front_z": -1.18,
		"rear_z": 1.16,
		"wheel_scale": 0.94,
	},
	{
		"id": "delta_hf",
		"name": "Lancia Delta HF Integrale",
		"short": "DELTA HF",
		"tier": "B",
		"tier_col": Color("#4A85B5"),
		"tag": "Gruppe A · Präziser Allrounder",
		"model": "res://assets/models/car_delta_hf.glb",
		"body": Color("#EDE8DD"),
		"accent": Color("#C93828"),
		"max_speed": 35.0,
		"accel": 23.5,
		"brake": 30.5,
		"steer_rate": 2.98,
		"drift_steer_mult": 1.44,
		"offroad_grip": 1.00,
		"boost_mult": 1.04,
		"wheelspin": 0.62,
		"wheel_x": 0.88,
		"front_z": -1.14,
		"rear_z": 1.08,
		"wheel_scale": 0.98,
	},
	{
		"id": "impreza_22b",
		"name": "Subaru Impreza 22B",
		"short": "IMPREZA 22B",
		"tier": "B+",
		"tier_col": Color("#38A882"),
		"tag": "WRC 90er · Schotter- & Bach-König",
		"model": "res://assets/models/car_impreza.glb",
		"body": Color("#1E4C9A"),
		"accent": Color("#E6B325"),
		"max_speed": 36.4,
		"accel": 24.8,
		"brake": 29.5,
		"steer_rate": 2.84,
		"drift_steer_mult": 1.46,
		"offroad_grip": 1.16,
		"boost_mult": 1.06,
		"wheelspin": 0.55,
		"wheel_x": 0.90,
		"front_z": -1.22,
		"rear_z": 1.20,
		"wheel_scale": 1.00,
	},
	{
		"id": "quattro_s1",
		"name": "Audi Sport quattro S1 E2",
		"short": "QUATTRO S1 E2",
		"tier": "A",
		"tier_col": Color("#E09F26"),
		"tag": "Gruppe B · Brutaler Schub & Tempo",
		"model": "res://assets/models/car_quattro.glb",
		"body": Color("#F0ECE2"),
		"accent": Color("#D98C1A"),
		"max_speed": 39.2,
		"accel": 28.8,
		"brake": 31.0,
		"steer_rate": 2.70,
		"drift_steer_mult": 1.52,
		"offroad_grip": 1.08,
		"boost_mult": 1.10,
		"wheelspin": 1.10,
		"wheel_x": 0.96,
		"front_z": -1.00,
		"rear_z": 1.00,
		"wheel_scale": 1.02,
	},
	{
		"id": "delta_s4",
		"name": "Lancia Delta S4",
		"short": "DELTA S4",
		"tier": "S",
		"tier_col": Color("#D9422C"),
		"tag": "Gruppe B Endstufe · Stärkstes Auto",
		"model": "res://assets/models/car_body.glb",
		"body": Color("#C9422C"),
		"accent": Color("#EFE6D4"),
		"max_speed": 40.5,
		"accel": 30.2,
		"brake": 33.0,
		"steer_rate": 3.02,
		"drift_steer_mult": 1.50,
		"offroad_grip": 1.12,
		"boost_mult": 1.15,
		"wheelspin": 1.02,
		"wheel_x": 0.96,
		"front_z": -1.15,
		"rear_z": 1.10,
		"wheel_scale": 1.00,
	},
]

static func count() -> int:
	return CARS.size()

static func get_car(idx: int) -> Dictionary:
	var n: int = CARS.size()
	return CARS[((idx % n) + n) % n]

static func stat_ratios(spec: Dictionary) -> Dictionary:
	var spd: float = clampf((float(spec["max_speed"]) - 28.0) / 13.5, 0.12, 1.0)
	var acc: float = clampf((float(spec["accel"]) - 16.0) / 15.5, 0.12, 1.0)
	var grp: float = clampf((float(spec["steer_rate"]) - 2.45) / 0.62, 0.12, 1.0)
	var off: float = clampf((float(spec["offroad_grip"]) - 0.72) / 0.48, 0.12, 1.0)
	return { "speed": spd, "accel": acc, "grip": grp, "offroad": off }
