class_name ScenarioTuning
extends Resource

## Configurable environment & biome preset per stage (.tres).
## Controls lighting, WorldEnvironment, terrain color palette, vegetation mix,
## time of day, allowed weather types, and night headlights.

@export var id: String = "sonnenwald"
@export var display_name: String = "Sonnenwald"
@export var time_of_day: String = "sunset" # morning, day, sunset, night
@export var default_weather: String = "clear" # clear, fog, rain, storm, snow
@export var allowed_weathers: PackedStringArray = PackedStringArray(["clear", "fog", "rain"])

@export_group("Sky & Lighting")
@export var sky_top_color: Color = Color("#5A7FA6")
@export var sky_horizon_color: Color = Color("#E8C49E")
@export var ground_horizon_color: Color = Color("#CFAF8A")
@export var ground_bottom_color: Color = Color("#4B5742")
@export var sun_color: Color = Color("#FFDCA8")
@export var sun_energy: float = 1.65
@export var sun_rotation: Vector3 = Vector3(-28.0, -38.0, 0.0)
@export var bounce_color: Color = Color("#8EB2DE")
@export var bounce_energy: float = 0.32
@export var ambient_color: Color = Color("#7E9EC4")
@export var ambient_energy: float = 0.36
@export var fog_color: Color = Color("#DFC4A6")
@export var fog_density: float = 0.0022
@export var tonemap_exposure: float = 0.94
@export var use_headlights: bool = false

@export_group("Terrain Color Palette")
@export var meadow_olive: Color = Color(0.32, 0.40, 0.21)
@export var meadow_gold: Color = Color(0.55, 0.47, 0.23)
@export var moss_deep: Color = Color(0.20, 0.29, 0.17)
@export var ridge_rock: Color = Color(0.42, 0.39, 0.34)

@export_group("Vegetation")
@export var birch_ratio: float = 0.32
@export var tree_density_mult: float = 1.00
@export var rock_density_mult: float = 1.00

func allows_weather(wx: String) -> bool:
	return allowed_weathers.has(wx)
