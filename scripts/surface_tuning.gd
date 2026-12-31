class_name SurfaceTuning
extends Resource

## Tunable per-surface physics & visual response profile (.tres).

@export var surface_id: int = 0
@export var display_name: String = "ASPHALT"
@export var hud_color: Color = Color(0.76, 0.80, 0.86, 0.88)
@export var dust_color: Color = Color(0.82, 0.81, 0.78, 0.42)
@export var skid_color: Color = Color(0.08, 0.08, 0.09, 0.44)
@export var skid_width: float = 0.30

@export_group("Physics")
@export var speed_mult: float = 1.00
@export var drag_add: float = 0.00
@export var grip_mult: float = 1.00
@export var accel_mult: float = 1.00
@export var wheelspin_mult: float = 1.00
@export var is_water: bool = false
