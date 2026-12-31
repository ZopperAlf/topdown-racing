class_name GraphicsSettings
extends RefCounted

## Graphics quality tier manager (NIEDRIG / MITTEL / HOCH) persisted to user://.
## Drives shadows, terrain mesh density, vegetation MultiMesh count, particles,
## post-processing, and 3D render scale cleanly for both Mobile/Web and Desktop.

enum Quality { LOW = 0, MEDIUM = 1, HIGH = 2 }

const SAVE_PATH := "user://bauhaus_gp_settings.json"
const LABELS: Array[String] = ["NIEDRIG", "MITTEL", "HOCH"]

static var _loaded: bool = false
static var _quality: int = Quality.MEDIUM

static func _is_lite_default() -> bool:
	return (
		OS.has_feature("web")
		or OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
	)

static func get_quality() -> int:
	if not _loaded:
		load_settings()
	return _quality

static func set_quality(q: int) -> void:
	_loaded = true
	_quality = clampi(q, Quality.LOW, Quality.HIGH)
	save_settings()

static func label(q: int = -1) -> String:
	var idx: int = get_quality() if q < 0 else clampi(q, Quality.LOW, Quality.HIGH)
	return LABELS[idx]

static func load_settings() -> void:
	_loaded = true
	_quality = Quality.MEDIUM if _is_lite_default() else Quality.HIGH
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("graphics_quality"):
		_quality = clampi(int(parsed["graphics_quality"]), Quality.LOW, Quality.HIGH)

static func save_settings() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({ "graphics_quality": _quality }))
	f.close()

static func get_profile(q: int = -1) -> Dictionary:
	var idx: int = get_quality() if q < 0 else clampi(q, Quality.LOW, Quality.HIGH)
	var is_web_mob: bool = _is_lite_default()
	match idx:
		Quality.LOW:
			return {
				"quality": Quality.LOW,
				"label": "NIEDRIG",
				"shadow_enabled": false,
				"shadow_max_distance": 0.0,
				"shadow_opacity": 0.0,
				"veg_shadow": false,
				"terrain_shadow": false,
				"tree_scale": 0.45,
				"rock_scale": 0.45,
				"terrain_scale": 0.62,
				"use_glow": false,
				"use_ssao": false,
				"use_ssil": false,
				"use_adjustment": false,
				"aerial_perspective": 0.10,
				"ambient_energy": 0.30,
				"sun_energy": 1.12,
				"exposure": 0.78,
				"mote_amount": 0,
				"rain_amount": 75,
				"render_scale": 0.78 if is_web_mob else 0.85,
			}
		Quality.HIGH:
			return {
				"quality": Quality.HIGH,
				"label": "HOCH",
				"shadow_enabled": true,
				"shadow_max_distance": 195.0,
				"shadow_opacity": 0.88,
				"veg_shadow": not is_web_mob,
				"terrain_shadow": true,
				"tree_scale": 1.00,
				"rock_scale": 1.00,
				"terrain_scale": 1.00,
				"use_glow": not is_web_mob,
				"use_ssao": not is_web_mob,
				"use_ssil": not is_web_mob,
				"use_adjustment": not is_web_mob,
				"aerial_perspective": 0.35 if not is_web_mob else 0.20,
				"ambient_energy": 0.14 if not is_web_mob else 0.20,
				"sun_energy": 1.12 if not is_web_mob else 1.18,
				"exposure": 0.74 if not is_web_mob else 0.78,
				"mote_amount": 110 if not is_web_mob else 48,
				"rain_amount": 320 if not is_web_mob else 180,
				"render_scale": 1.00,
			}
		_: # MEDIUM
			return {
				"quality": Quality.MEDIUM,
				"label": "MITTEL",
				"shadow_enabled": true,
				"shadow_max_distance": 130.0,
				"shadow_opacity": 0.76,
				"veg_shadow": false,
				"terrain_shadow": false,
				"tree_scale": 0.78,
				"rock_scale": 0.75,
				"terrain_scale": 0.82,
				"use_glow": false,
				"use_ssao": false,
				"use_ssil": false,
				"use_adjustment": false,
				"aerial_perspective": 0.18,
				"ambient_energy": 0.22,
				"sun_energy": 1.16,
				"exposure": 0.78,
				"mote_amount": 28,
				"rain_amount": 140,
				"render_scale": 0.90 if is_web_mob else 1.00,
			}
