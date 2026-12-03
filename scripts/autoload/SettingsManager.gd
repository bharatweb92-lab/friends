extends Node
## SettingsManager (autoload)
##
## Central, in-memory store for all user-tunable settings: graphics preset,
## resolution, frame-rate limits, audio volumes, touch-control layout, and
## gameplay tunables (chain length, gravity, tension). Settings are loaded from
## the save system on boot and persisted through it. Applying a setting never
## touches gameplay-critical physics shared across the network; physics
## constants used by the authoritative host come from the same source on both
## devices so simulation stays in lock-step.

const SETTINGS_KEY := "settings"

## Graphics preset identifiers.
enum GraphicsPreset { ULTRA_LOW, LOW, MEDIUM, HIGH }

## Four presets defined by the design doc.
const PRESET_NAMES := {
	GraphicsPreset.ULTRA_LOW: "Ultra Low",
	GraphicsPreset.LOW: "Low",
	GraphicsPreset.MEDIUM: "Medium",
	GraphicsPreset.HIGH: "High",
}

## Default values. Also mirrored into resources/game_settings/defaults.json.
var defaults: Dictionary = {
	"graphics_preset": int(GraphicsPreset.LOW),
	"render_scale": 0.5,            # internal resolution scale (0.36-1.0)
	"max_fps": 30,                  # frame limiter
	"shadows": false,
	"particles": 1,                 # 0 off, 1 reduced, 2 full
	"adaptive_performance": true,
	"music_volume": 0.6,
	"sfx_volume": 0.8,
	"ambient_volume": 0.7,
	"vibration": true,
	"joystick_sensitivity": 1.0,
	"camera_sensitivity": 1.0,
	"control_opacity": 0.85,
	"left_handed": false,
	"button_scale": 1.0,
	"chain_max_length": 3.0,        # metres
	"chain_pull_strength": 1.0,
	"chain_tension_softness": 0.5,
	"gravity": 9.8,
	"sprint_multiplier": 1.4,
	"run_multiplier": 1.15,
}

var settings: Dictionary = {}

func _ready() -> void:
	_load_defaults()

## Load defaults from the bundled JSON if present, else from the in-code table.
func _load_defaults() -> void:
	var path := "res://resources/game_settings/defaults.json"
	if ResourceLoader.exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			if typeof(data) == TYPE_DICTIONARY:
				for key in data.keys():
					defaults[key] = data[key]

## Restore persisted settings (called by SaveManager during boot).
func restore(data: Dictionary) -> void:
	settings = defaults.duplicate(true)
	if data is Dictionary:
		for key in data.keys():
			if defaults.has(key):
				settings[key] = data[key]
	apply_all()

## Persist current settings.
func persist() -> void:
	SaveManager.set_section(SETTINGS_KEY, settings)

## Apply every setting to the engine/project immediately.
func apply_all() -> void:
	apply_graphics()
	apply_audio()
	apply_gameplay()

func apply_graphics() -> void:
	var preset := int(settings.get("graphics_preset", GraphicsPreset.LOW))
	var scale: float = clampf(float(settings.get("render_scale", 0.5)), 0.36, 1.0)
	# Render scale chosen by preset unless the user overrode it explicitly.
	if not settings.has("render_scale_explicit"):
		scale = _preset_render_scale(preset)
	Engine.max_fps = int(settings.get("max_fps", 30))
	_apply_render_scale(scale)
	PerformanceManager.on_graphics_changed(preset, scale)

func _apply_render_scale(scale: float) -> void:
	# Scale the actual drawing buffer via the window content scale so low-end
	# GPUs render fewer pixels. Guarded by a capability check so headless/CI
	# contexts (no DisplayServer window) stay safe without try/except, which
	# GDScript 4.3 does not support.
	if ClassDB.class_has_method("DisplayServer", "window_set_content_scale"):
		DisplayServer.window_set_content_scale(
			DisplayServer.get_window_handle(), clampf(scale, 0.36, 1.0))

func _preset_render_scale(preset: int) -> float:
	match preset:
		GraphicsPreset.ULTRA_LOW:
			return 0.36
		GraphicsPreset.LOW:
			return 0.5
		GraphicsPreset.MEDIUM:
			return 0.75
		GraphicsPreset.HIGH:
			return 1.0
		_:
			return 0.5

func apply_audio() -> void:
	AudioManager.set_music_volume(float(settings.get("music_volume", 0.6)))
	AudioManager.set_sfx_volume(float(settings.get("sfx_volume", 0.8)))
	AudioManager.set_ambient_volume(float(settings.get("ambient_volume", 0.7)))

func apply_gameplay() -> void:
	# Physics constants are read live by the controller/chain, so updating the
	# dictionary here is enough. Both devices read identical values.
	pass

## ---- Public accessors ----

func get_graphics_preset() -> int:
	return int(settings.get("graphics_preset", GraphicsPreset.LOW))

func set_graphics_preset(preset: int) -> void:
	settings["graphics_preset"] = preset
	if preset == GraphicsPreset.ULTRA_LOW or preset == GraphicsPreset.LOW:
		settings["max_fps"] = 30
	else:
		settings.setdefault("max_fps", 30)
	apply_graphics()
	persist()

func set_render_scale(scale: float) -> void:
	settings["render_scale_explicit"] = true
	settings["render_scale"] = clampf(scale, 0.36, 1.0)
	apply_graphics()
	persist()

func set_max_fps(fps: int) -> void:
	settings["max_fps"] = clampi(fps, 15, 120)
	apply_graphics()
	persist()

func set_bool(key: String, value: bool) -> void:
	if not defaults.has(key):
		return
	settings[key] = value
	apply_all()
	persist()

func set_float(key: String, value: float) -> void:
	if not defaults.has(key):
		return
	settings[key] = value
	apply_all()
	persist()

func get_float(key: String, fallback: float = 0.0) -> float:
	return float(settings.get(key, fallback))

func get_bool(key: String, fallback: bool = false) -> bool:
	return bool(settings.get(key, fallback))

func get_int(key: String, fallback: int = 0) -> int:
	return int(settings.get(key, fallback))

func get_chain_max_length() -> float:
	return get_float("chain_max_length", 3.0)

func get_gravity() -> float:
	return get_float("gravity", 9.8)

func get_preset_name(preset: int) -> String:
	return PRESET_NAMES.get(preset, "Unknown")

## Suggest a preset based on device RAM (only used on first launch).
func suggest_preset_for_device(total_bytes: int) -> int:
	# 2 GB and below default to Low; never auto-select High on first launch.
	if total_bytes <= 2_147_483_648:
		return GraphicsPreset.LOW
	if total_bytes <= 3_221_225_472:
		return GraphicsPreset.MEDIUM
	return GraphicsPreset.MEDIUM
