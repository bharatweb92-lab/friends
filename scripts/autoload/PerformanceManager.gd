extends Node
## PerformanceManager (autoload)
##
## Tracks frame timing, memory, draw calls, physics time and network latency;
## exposes a debug overlay (disabled during normal play) and an adaptive
## performance mode that lowers resolution/effects on sustained frame drops.
## Adaptive changes are purely visual and never touch network/physics sync.

const TARGET_FPS := 30
const LOW_FPS_THRESHOLD := 26.0
const ADAPTIVE_WINDOW := 180      # frames to evaluate
var _fps_samples: Array = []
var _frame_times: Array = []
var _low_streak := 0
var _adaptive_cooldown := 0
var _stats: Dictionary = {
	"fps": 0.0,
	"frame_time_ms": 0.0,
	"memory_mb": 0.0,
	"draw_calls": 0,
	"physics_ms": 0.0,
	"network_latency_ms": 0.0,
	"packets_sent": 0,
	"packets_received": 0,
}
var _overlay: Label

func _ready() -> void:
	_fps_samples.clear()
	_frame_times.clear()

func _process(delta: float) -> void:
	var fps := float(Performance.get_monitor(Performance.RENDER_FPS))
	var ft := float(Performance.get_monitor(Performance.RENDER_FRAME_TIME_MS))
	_frame_times.append(ft)
	if _frame_times.size() > ADAPTIVE_WINDOW:
		_frame_times.remove_at(0)
	_stats["fps"] = fps
	_stats["frame_time_ms"] = ft
	_stats["memory_mb"] = float(Performance.get_monitor(Performance.MEMORY_USED_BY_APPLICATION)) / 1048576.0
	_stats["physics_ms"] = float(Performance.get_monitor(Performance.PHYSICS_PROCESS_TIME_MS))
	_stats["draw_calls"] = int(RenderingServer.get_render_info(RenderingServer.RENDER_DRAW_CALLS_IN_FRAME))
	if NetworkManager.is_active():
		_stats["network_latency_ms"] = NetworkManager.get_latency_ms()
		_stats["packets_sent"] = NetworkManager.get_packets_sent()
		_stats["packets_received"] = NetworkManager.get_packets_received()
	else:
		_stats["network_latency_ms"] = 0.0

	# Adaptive performance: count frames below threshold over the window.
	if SettingsManager.get_bool("adaptive_performance", true):
		if fps < LOW_FPS_THRESHOLD and _adaptive_cooldown <= 0:
			_low_streak += 1
		else:
			_low_streak = 0
		if _low_streak > ADAPTIVE_WINDOW * 0.7 and _adaptive_cooldown <= 0:
			_reduce_quality()
			_low_streak = 0
			_adaptive_cooldown = 600
		else:
			_adaptive_cooldown -= 1

func _reduce_quality() -> void:
	var preset := SettingsManager.get_graphics_preset()
	if preset <= int(SettingsManager.GraphicsPreset.LOW):
		return
	# Step one preset down and reduce particle budget.
	var next := preset - 1
	SettingsManager.set_graphics_preset(next)
	push_info("PerformanceManager: adaptive mode lowered graphics to %s." % SettingsManager.get_preset_name(next))

## ---- Debug overlay ----

func create_overlay() -> void:
	_overlay = Label.new()
	_overlay.position = Vector2(8, 8)
	_overlay.add_theme_font_size_override("font_size", 18)
	_overlay.add_theme_color_override("font_color", Color(0.1, 1.0, 0.1, 0.9))
	_overlay.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	add_child(_overlay)

func toggle_overlay(enabled: bool) -> void:
	if _overlay == null:
		create_overlay()
	_overlay.visible = enabled
	if enabled:
		update_overlay()

func update_overlay() -> void:
	if _overlay == null:
		return
	var lines := [
		"FPS: %.1f  Frame: %.2f ms" % [_stats["fps"], _stats["frame_time_ms"]],
		"Mem: %.1f MB  Draw calls: %d" % [_stats["memory_mb"], _stats["draw_calls"]],
		"Physics: %.2f ms" % _stats["physics_ms"],
		"Net: %.0f ms  Sent: %d  Recv: %d" % [_stats["network_latency_ms"], _stats["packets_sent"], _stats["packets_received"]],
	]
	_overlay.text = "\n".join(lines)

## Hook called by SettingsManager when graphics change.
func on_graphics_changed(preset: int, scale: float) -> void:
	push_info("PerformanceManager: graphics preset %s at scale %.2f." % [SettingsManager.get_preset_name(preset), scale])
