extends Node
## InputManager (autoload)
##
## Builds and drives the touch control layer: a floating left-side joystick,
## right-side action buttons (jump / sprint / pull / interact), and a
## full-screen camera-swipe pad. Multitouch is first-class so a player can
## move, rotate the camera and jump at the same time. All sizing, sensitivity,
## opacity and left-handed layout come from SettingsManager. Exposes a clean
## logical input state consumed by the player controller and camera.

const JOYSTICK_RADIUS := 64.0

var movement: Vector2 = Vector2.ZERO      # normalized -1..1 (x=strafe, y=forward)
var jump_pressed: bool = false            # edge-triggered this frame
var jump_held: bool = false
var sprint_held: bool = false
var pull_pressed: bool = false
var interact_pressed: bool = false
var camera_delta_x: float = 0.0           # accumulated camera rotation this frame
var recenter_requested: bool = false

var _root: Control
var _joystick_base: Control
var _joystick_knob: Control
var _joy_center: Vector2 = Vector2.ZERO
var _joy_active: bool = false
var _joy_pointer: int = -1
var _joy_vec: Vector2 = Vector2.ZERO

var _buttons: Dictionary = {}
var _camera_pad: Control
var _camera_pointer: int = -1
var _last_camera_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	_build_layer()

func _build_layer() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false   # shown only during gameplay (see _process)
	add_child(_root)

	# Camera swipe pad covers everything; sits behind the controls.
	_camera_pad = Control.new()
	_camera_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camera_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_camera_pad.connect("_gui_input", _on_camera_input)
	_root.add_child(_camera_pad)

	# Floating joystick (left side, or right side when left-handed).
	_joystick_base = Control.new()
	_joystick_base.custom_minimum_size = Vector2(JOYSTICK_RADIUS * 2, JOYSTICK_RADIUS * 2)
	_joystick_base.position = Vector2(48, _root.size.y - 48 - JOYSTICK_RADIUS)
	_joystick_base.mouse_filter = Control.MOUSE_FILTER_STOP
	# Positioned via position + _apply_layout (default top-left anchor).
	_joystick_base.connect("_gui_input", _on_joystick_input)
	_root.add_child(_joystick_base)

	_joystick_knob = Control.new()
	_joystick_knob.custom_minimum_size = Vector2(JOYSTICK_RADIUS, JOYSTICK_RADIUS)
	_joystick_knob.position = Vector2(JOYSTICK_RADIUS * 0.5, JOYSTICK_RADIUS * 0.5)
	_joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_base.add_child(_joystick_knob)

	# Right-side action buttons.
	_add_button("jump", "Jump", Vector2(0.0, 0.0), 132.0, true)
	_add_button("sprint", "Sprint", Vector2(-150.0, 20.0), 78.0, false)
	_add_button("pull", "Pull", Vector2(-150.0, -120.0), 78.0, false)
	_add_button("interact", "Act", Vector2(-60.0, -120.0), 78.0, false)
	_add_button("recenter", "Cam", Vector2(-60.0, -250.0), 56.0, false)

	_apply_layout()

func _add_button(name: String, label: String, offset: Vector2, size: float, primary: bool) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(size, size)
	btn.position = Vector2(_root.size.x + offset.x - size, offset.y)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.flat = true
	btn.text = label
	btn.custom_minimum_size = Vector2(size, size)
	btn.connect("_gui_input", _make_button_input(name))
	_root.add_child(btn)
	_buttons[name] = btn

func _make_button_input(name: String) -> Callable:
	return func(event: InputEvent) -> void:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch == null:
			return
		var pressed := touch.pressed
		match name:
			"jump":
				jump_held = pressed
				if pressed:
					jump_pressed = true
			"sprint":
				sprint_held = pressed
			"pull":
				if pressed:
					pull_pressed = true
			"interact":
				if pressed:
					interact_pressed = true
			"recenter":
				if pressed:
					recenter_requested = true

func _on_joystick_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed:
		if _joy_active:
			return
		_joy_active = true
		_joy_pointer = touch.index
		_joy_center = _joystick_base.global_position + Vector2(JOYSTICK_RADIUS, JOYSTICK_RADIUS)
		AudioManager.play_sfx("button", 0.8)
	elif touch.index == _joy_pointer:
		_joy_active = false
		_joy_pointer = -1
		_joy_vec = Vector2.ZERO
		movement = Vector2.ZERO
		_joystick_knob.position = Vector2(JOYSTICK_RADIUS * 0.5, JOYSTICK_RADIUS * 0.5)
		return
	if not _joy_active:
		return
	var pos: Vector2 = touch.position
	var rel: Vector2 = pos - _joy_center
	var len := rel.length()
	if len > JOYSTICK_RADIUS:
		rel = rel.normalized() * JOYSTICK_RADIUS
	_joystick_knob.position = rel + Vector2(JOYSTICK_RADIUS, JOYSTICK_RADIUS) - Vector2(JOYSTICK_RADIUS * 0.5, JOYSTICK_RADIUS * 0.5)
	_joy_vec = rel / JOYSTICK_RADIUS
	var sens: float = SettingsManager.get_float("joystick_sensitivity", 1.0)
	movement = (_joy_vec * sens).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))

func _on_camera_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed:
		if _camera_pointer != -1:
			return
		_camera_pointer = touch.index
		_last_camera_pos = touch.position
	elif touch.index == _camera_pointer:
		_camera_pointer = -1
		return
	var delta: Vector2 = touch.position - _last_camera_pos
	_last_camera_pos = touch.position
	camera_delta_x += delta.x * 0.005 * SettingsManager.get_float("camera_sensitivity", 1.0)

## Called each frame to consume edge-triggered inputs and reset per-frame state.
func _process(_delta: float) -> void:
	# Show the touch layer only during active gameplay; hide it over menus.
	var playing := GameManager.get_state() == GameManager.GameState.PLAYING
	set_controls_visible(playing)
	# Consume edge-triggered inputs so they only fire once per press.
	# Without this, jump_pressed/pull_pressed/interact_pressed stay true
	# after the first touch, causing continuous jumping/pulling.
	consume_edge_inputs()

## Consume the camera delta and reset it (call from the camera each frame).
func consume_camera_delta() -> float:
	var v := camera_delta_x
	camera_delta_x = 0.0
	return v

func consume_recenter() -> bool:
	var v := recenter_requested
	recenter_requested = false
	return v

## Consume and clear edge-triggered button flags after the player reads them.
func consume_edge_inputs() -> void:
	jump_pressed = false
	pull_pressed = false
	interact_pressed = false

## Show/hide controls (e.g. hide during menus).
func set_controls_visible(visible: bool) -> void:
	_root.visible = visible

## Rebuild positions when the viewport resizes or settings change.
func _apply_layout() -> void:
	if _root == null:
		return
	var left_handed: bool = SettingsManager.get_bool("left_handed", false)
	var base_x := 48.0
	if left_handed:
		base_x = _root.size.x - 48.0 - JOYSTICK_RADIUS * 2
	_joystick_base.position.x = base_x
	# Reposition buttons on the opposite side.
	var button_side_x := 48.0 if left_handed else (_root.size.x - 48.0)
	for name in _buttons:
		var btn: Control = _buttons[name]
		btn.position.x = button_side_x - btn.custom_minimum_size.x
	var opacity: float = SettingsManager.get_float("control_opacity", 0.85)
	_root.modulate.a = opacity
	var scale: float = SettingsManager.get_float("button_scale", 1.0)
	_joystick_base.scale = Vector2(scale, scale)
	for name in _buttons:
		_buttons[name].scale = Vector2(scale, scale)

## React to viewport resize.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_apply_layout()
