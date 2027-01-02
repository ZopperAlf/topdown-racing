class_name CarTuning
extends Resource

## Tunable per-vehicle specification & handling profile (.tres).

@export var id: String = "monza_b4"
@export var display_name: String = "Monza B4"
@export var short_name: String = "MONZA B4"
@export var tier: String = "S"
@export var tier_col: Color = Color("#D9422C")
@export var tag: String = "Gruppe B Endstufe · Stärkstes Auto"
@export var model_path: String = "res://assets/models/car_valenza_hf.glb"
@export var body_color: Color = Color("#C9422C")
@export var accent_color: Color = Color("#EFE6D4")

@export_group("Performance & Handling")
@export var max_speed: float = 40.5
@export var accel: float = 30.2
@export var brake: float = 33.0
@export var steer_rate: float = 3.02
@export var drift_steer_mult: float = 1.50
@export var offroad_grip: float = 1.12
@export var boost_mult: float = 1.15
@export var wheelspin: float = 1.02
@export var hop: float = 1.0 ## how high it flies off a dune, light vehicles more

@export_group("Launch Gauge")
@export var gauge_style: String = "digital_groupb"
@export var sweet_min: float = 0.73
@export var sweet_max: float = 0.87

@export_group("Wheel Geometry")
@export var wheel_x: float = 0.96
@export var front_z: float = -1.15
@export var rear_z: float = 1.10
@export var wheel_scale: float = 1.00
@export var wheel_path: String = "res://assets/models/car_wheel.glb"
@export var two_wheels: bool = false ## one wheel in front of the other, leans into bends
@export var pony: String = "" ## look of the PonyRig: no car at all, see PonyBrain

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"short": short_name,
		"tier": tier,
		"tier_col": tier_col,
		"tag": tag,
		"model": model_path,
		"body": body_color,
		"accent": accent_color,
		"max_speed": max_speed,
		"accel": accel,
		"brake": brake,
		"steer_rate": steer_rate,
		"drift_steer_mult": drift_steer_mult,
		"offroad_grip": offroad_grip,
		"boost_mult": boost_mult,
		"wheelspin": wheelspin,
		"hop": hop,
		"gauge_style": gauge_style,
		"sweet_min": sweet_min,
		"sweet_max": sweet_max,
		"wheel_x": wheel_x,
		"front_z": front_z,
		"rear_z": rear_z,
		"wheel_scale": wheel_scale,
		"wheel_path": wheel_path,
		"two_wheels": two_wheels,
		"pony": pony,
		"resource": self,
	}
