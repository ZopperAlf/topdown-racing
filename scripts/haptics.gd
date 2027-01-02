class_name Haptics
extends RefCounted

## Short vibration pulses on the device the player is using right now (phone or gamepad).

const SAVE_PATH := "user://bauhaus_gp_haptics.cfg"

static var _loaded := false
static var _enabled := true
static var _pad := -1
static var _touch := false

static func is_enabled() -> bool:
	if not _loaded:
		_loaded = true
		var cf := ConfigFile.new()
		if cf.load(SAVE_PATH) == OK:
			_enabled = bool(cf.get_value("haptics", "enabled", true))
	return _enabled

static func set_enabled(on: bool) -> void:
	_loaded = true
	_enabled = on
	var cf := ConfigFile.new()
	cf.set_value("haptics", "enabled", on)
	cf.save(SAVE_PATH)

## iPhone browsers offer no vibration at all, so the setting is hidden there.
static func is_supported() -> bool:
	if not Input.get_connected_joypads().is_empty() or OS.has_feature("android") or OS.has_feature("ios"):
		return true
	return OS.has_feature("web") and DisplayServer.is_touchscreen_available() and bool(JavaScriptBridge.eval("'vibrate' in navigator", true))

static func track_device(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch = true
		_pad = -1
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_pad = event.device
		_touch = false
	elif event is InputEventKey:
		_pad = -1
		_touch = false

static func uses_touch() -> bool:
	return _touch

static func uses_pad() -> bool:
	return _pad >= 0

## strength 0..1
static func pulse(strength: float, seconds: float) -> void:
	if not is_enabled():
		return
	var s := clampf(strength, 0.0, 1.0)
	if _pad >= 0:
		Input.start_joy_vibration(_pad, s * 0.6, s, seconds)
	elif _touch:
		# Browsers ignore the amplitude, so weaker pulses are also shorter
		Input.vibrate_handheld(int(seconds * 1000.0 * (0.35 + 0.65 * s)), s)
