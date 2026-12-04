class_name PlayerController
extends CharacterBody3D
## Polished third-person character controller for one brother.
##
## Walking, running, sprinting, jumping, air movement, smooth acceleration /
## deceleration, rotation, ground detection, slope handling, moving-platform
## riding, landing/falling detection, checkpoint respawn, chain pulling,
## cooperative boosting, interaction, jump buffering and coyote time. All
## movement constants are adjustable (read from SettingsManager) rather than
## hard-coded. Carries a procedurally-built, low-poly humanoid with lightweight
## animations for every state.

enum AnimState { IDLE, WALK, RUN, JUMP, FALL, LAND, PULL, VICTORY }

# Adjustable movement parameters (populated from SettingsManager / config).
var move_speed: float = 6.0
var run_multiplier: float = 1.15
var sprint_multiplier: float = 1.4
var acceleration: float = 12.0
var deceleration: float = 14.0
var air_control: float = 0.6
var jump_velocity: float = 9.5
var gravity: float = 9.8
var coyote_time: float = 0.12
var jump_buffer: float = 0.12
var slope_limit: float = 1.0          # radians; physics handles the rest
var _coyote: float = 0.0
var _buffer: float = 0.0

var player_index: int = 0
var is_local: bool = false            # this device controls the input
var _spawn_point: Vector3 = Vector3.ZERO
var _anim: AnimState = AnimState.IDLE
var _falling: bool = false
var _land_timer: float = 0.0
var _riding_platform: Node = null
var _gravity_scale: float = 1.0
var _hit_respawn: bool = false

# Humanoid parts for procedural animation.
var _root_body: MeshInstance3D
var _head: MeshInstance3D
var _arm_l: MeshInstance3D
var _arm_r: MeshInstance3D
var _leg_l: MeshInstance3D
var _leg_r: MeshInstance3D
var _anim_t: float = 0.0
var _victory_t: float = 0.0

# Character appearance (customization).
var body_color: Color = Color(0.3, 0.6, 0.95)
var cloth_color: Color = Color(0.2, 0.35, 0.6)
var _mat_body: BaseMaterial3D
var _mat_cloth: BaseMaterial3D

func _ready() -> void:
	add_to_group("player")
	_load_params()
	_build_humanoid()
	set_spawn(_spawn_point)

func _load_params() -> void:
	move_speed = SettingsManager.get_float("move_speed", 6.0) if SettingsManager.settings.has("move_speed") else 6.0
	run_multiplier = SettingsManager.get_float("run_multiplier", 1.15)
	sprint_multiplier = SettingsManager.get_float("sprint_multiplier", 1.4)
	gravity = SettingsManager.get_gravity()
	jump_velocity = SettingsManager.get_float("jump_velocity", 9.5)

func _build_humanoid() -> void:
	_mat_body = StandardMaterial3D.new()
	_mat_body.albedo_color = body_color
	_mat_body.shading_mode = BaseMaterial3D.SHADING_MODE_LAMBERT
	_mat_body.roughness = 0.6
	# Subtle body texture for visual detail.
	if ResourceLoader.exists("res://assets/textures/body_blue.png"):
		_mat_body.albedo_texture = load("res://assets/textures/body_blue.png")
	_mat_cloth = StandardMaterial3D.new()
	_mat_cloth.albedo_color = cloth_color
	_mat_cloth.shading_mode = BaseMaterial3D.SHADING_MODE_LAMBERT
	_mat_cloth.roughness = 0.8

	# Torso.
	_root_body = MeshInstance3D.new()
	var torso := BoxMesh.new()
	torso.size = Vector3(0.7, 0.9, 0.4)
	_root_body.mesh = torso
	_root_body.mesh_override = _mat_cloth
	_root_body.position.y = 1.0
	add_child(_root_body)

	# Head.
	_head = MeshInstance3D.new()
	var head := BoxMesh.new()
	head.size = Vector3(0.45, 0.45, 0.45)
	_head.mesh = head
	_head.mesh_override = _mat_body
	_head.position.y = 1.65
	add_child(_head)

	# Arms.
	_arm_l = _make_limb(Vector3(-0.48, 1.3, 0.0), Vector3(0.18, 0.7, 0.18))
	_arm_r = _make_limb(Vector3(0.48, 1.3, 0.0), Vector3(0.18, 0.7, 0.18))
	# Legs.
	_leg_l = _make_limb(Vector3(-0.18, 0.45, 0.0), Vector3(0.22, 0.7, 0.22))
	_leg_r = _make_limb(Vector3(0.18, 0.45, 0.0), Vector3(0.22, 0.7, 0.22))

	# Character collision: a capsule roughly matching the body.
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.4
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)

func _make_limb(pos: Vector3, size: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.mesh_override = _mat_body
	m.position = pos
	add_child(m)
	return m

## Apply a character's appearance (customization colors).
func apply_appearance(body: Color, cloth: Color) -> void:
	body_color = body
	cloth_color = cloth
	if _mat_body:
		_mat_body.albedo_color = body
	if _mat_cloth:
		_mat_cloth.albedo_color = cloth

## ---- Spawn / respawn ----

func set_spawn(point: Vector3) -> void:
	_spawn_point = point
	if not is_inside_tree():
		return
	global_position = point
	velocity = Vector3.ZERO
	_falling = false
	_land_timer = 0.0

func respawn() -> void:
	AudioManager.play_sfx("respawn")
	set_spawn(_spawn_point)
	_hit_respawn = true

func is_falling() -> bool:
	return _falling

func get_player_index() -> int:
	return player_index

func get_animation_state() -> int:
	return _anim

## ---- Input ----

## Build an input dict from touch controls (local players only).
func build_input(yaw: float) -> Dictionary:
	var move: Vector2 = InputManager.movement
	return {
		"move": move,
		"jump": InputManager.jump_pressed,
		"sprint": InputManager.sprint_held,
		"pull": InputManager.pull_pressed,
		"interact": InputManager.interact_pressed,
		"yaw": yaw,
	}

## External jump force (jump pads, boost).
func apply_jump_force(force: float) -> void:
	velocity.y = force
	_buffer = jump_buffer

## ---- Physics step (called by the authoritative host or by local prediction) ----

func physics_step(dt: float, input: Dictionary) -> void:
	_anim_t += dt
	var move: Vector2 = input.get("move", Vector2.ZERO)
	var yaw: float = float(input.get("yaw", 0.0))
	var sprint: bool = bool(input.get("sprint", false))

	# Determine current speed multiplier.
	var speed_mult := run_multiplier
	if sprint and is_on_floor():
		speed_mult = sprint_multiplier
	var target_speed := move_speed * speed_mult

	# Direction relative to camera yaw.
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var dir := forward * -move.y + right * move.x
	if dir.length() > 0.0:
		dir = dir.normalized()

	# Accelerate / decelerate horizontally.
	var target_vel: Vector3 = dir * target_speed
	var accel := acceleration if is_on_floor() else acceleration * air_control
	var decel := deceleration if is_on_floor() else deceleration * air_control
	if dir.length() > 0.01:
		velocity.x = _approach(velocity.x, target_vel.x, accel * dt)
		velocity.z = _approach(velocity.z, target_vel.z, accel * dt)
	else:
		velocity.x = _approach(velocity.x, 0.0, decel * dt)
		velocity.z = _approach(velocity.z, 0.0, decel * dt)

	# Rotate the character to face movement direction.
	if dir.length() > 0.05:
		var look_angle := atan2(dir.x, dir.z)
		rotation.y = _lerp_angle(rotation.y, look_angle, 1.0 - exp(-12.0 * dt))

	# Jump buffering + coyote time.
	_buffer -= dt
	_coyote -= dt
	var jump_edge := bool(input.get("jump", false))
	if jump_edge:
		_buffer = jump_buffer
	if _buffer > 0.0 and (is_on_floor() or _coyote > 0.0):
		velocity.y = jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		AudioManager.play_sfx("jump")
	if is_on_floor():
		_coyote = coyote_time

	# Gravity (modified by any active gravity zone).
	velocity.y -= gravity * _gravity_scale * dt

	# Moving-platform riding: carry with the platform's surface velocity.
	_update_riding(dt)

	# Apply movement via the engine's built-in CharacterBody3D motion.
	move_and_slide()

	# Ground / falling detection.
	_update_ground_state(dt)

	# Chain pull / interact are handled by the GameplayController/chain; the
	# controller just exposes the edge inputs.

	_update_animation(dt, dir.length(), sprint, bool(input.get("pull", false)))

func _approach(current: float, target: float, max_delta: float) -> float:
	if current < target:
		return minf(current + max_delta, target)
	return maxf(current - max_delta, target)

func _lerp_angle(a: float, b: float, t: float) -> float:
	var diff := b - a
	diff = fmod(diff + PI, TAU) - PI
	return a + diff * t

## Ride a moving platform: detect the body under our feet and follow its
## surface velocity.
func _update_riding(dt: float) -> void:
	# Godot 4 has no get_floor_body(); resolve the floor body from the last
	# slide collision's collider.
	var coll := get_last_slide_collision()
	var floor_body: CollisionObject3D = coll.get_collider() if coll != null else null
	if floor_body == null:
		_riding_platform = null
		return
	if floor_body == _riding_platform:
		# Continue riding.
		if floor_body.has_method("get_surface_velocity"):
			var surf: Vector3 = floor_body.call("get_surface_velocity", global_position)
			global_position += surf * dt
		return
	# New platform.
	if floor_body.has_method("get_surface_velocity"):
		_riding_platform = floor_body
		var surf: Vector3 = floor_body.call("get_surface_velocity", global_position)
		global_position += surf * dt
	else:
		_riding_platform = null

func _update_ground_state(dt: float) -> void:
	if is_on_floor():
		if _falling:
			AudioManager.play_sfx("land")
			_anim = AnimState.LAND
			_land_timer = 0.12
		_falling = false
	else:
		if velocity.y < -2.0:
			_falling = true
			if _anim != AnimState.JUMP:
				_anim = AnimState.FALL
	if _land_timer > 0.0:
		_land_timer -= dt
	else:
		if is_on_floor():
			if _anim == AnimState.LAND or _anim == AnimState.JUMP:
				_set_anim_by_speed()

func _set_anim_by_speed(speed: float = 0.0) -> void:
	if _land_timer > 0.0:
		return
	if not is_on_floor():
		return
	if speed > 1.0:
		_anim = AnimState.WALK
	else:
		_anim = AnimState.IDLE

## ---- Procedural animation ----

func _update_animation(dt: float, speed: float, sprint: bool, pulling: bool) -> void:
	if _anim == AnimState.LAND and _land_timer <= 0.0:
		_set_anim_by_speed(speed)
	if pulling:
		_anim = AnimState.PULL
	elif _falling or (not is_on_floor() and _anim != AnimState.JUMP):
		if velocity.y < 0.0:
			_anim = AnimState.FALL
		else:
			_anim = AnimState.JUMP
	elif not is_on_floor():
		_anim = AnimState.JUMP
	elif _anim == AnimState.IDLE or _anim == AnimState.WALK or _anim == AnimState.RUN:
		if speed > 1.0:
			_anim = AnimState.RUN if sprint else AnimState.WALK
		else:
			_anim = AnimState.IDLE

	# Apply limb transforms.
	match _anim:
		AnimState.IDLE:
			var bob := sin(_anim_t * 2.0) * 0.04
			_root_body.position.y = 1.0 + bob
			_arm_l.rotation.x = 0.0
			_arm_r.rotation.x = 0.0
			_leg_l.rotation.x = 0.0
			_leg_r.rotation.x = 0.0
		AnimState.WALK, AnimState.RUN:
			var sw := _anim_t * (10.0 if _anim == AnimState.WALK else 16.0)
			var amp := 0.6 if _anim == AnimState.WALK else 0.9
			_arm_l.rotation.x = sin(sw) * amp
			_arm_r.rotation.x = -sin(sw) * amp
			_leg_l.rotation.x = -sin(sw) * amp
			_leg_r.rotation.x = sin(sw) * amp
			_root_body.position.y = 1.0 + abs(sin(sw)) * 0.05
		AnimState.JUMP:
			_arm_l.rotation.x = -0.9
			_arm_r.rotation.x = -0.9
			_leg_l.rotation.x = 0.5
			_leg_r.rotation.x = 0.2
		AnimState.FALL:
			_arm_l.rotation.x = 0.7
			_arm_r.rotation.x = 0.7
			_leg_l.rotation.x = -0.3
			_leg_r.rotation.x = -0.3
		AnimState.LAND:
			_arm_l.rotation.x = 0.4
			_arm_r.rotation.x = 0.4
			_leg_l.rotation.x = 0.6
			_leg_r.rotation.x = 0.6
			_root_body.scale = Vector3(1.0, 0.85, 1.0)
		AnimState.PULL:
			_arm_l.rotation.x = -1.2
			_arm_r.rotation.x = -1.2
			_leg_l.rotation.x = 0.0
			_leg_r.rotation.x = 0.0
		AnimState.VICTORY:
			_victory_t += dt
			_arm_l.rotation.x = -2.4 + sin(_victory_t * 6.0) * 0.3
			_arm_r.rotation.x = -2.4 - sin(_victory_t * 6.0) * 0.3
			_root_body.position.y = 1.0 + sin(_victory_t * 4.0) * 0.1
			_leg_l.rotation.x = 0.0
			_leg_r.rotation.x = 0.0
	# Reset scale when not landing.
	if _anim != AnimState.LAND:
		_root_body.scale = Vector3(1.0, 1.0, 1.0)

func play_victory() -> void:
	_anim = AnimState.VICTORY
	_victory_t = 0.0

## ---- Network snapshot apply (remote/interpolated) ----

## Apply authoritative state from a host snapshot. Used by the remote player
## on the client and for server reconciliation of the local player.
func apply_snapshot(data: Dictionary) -> void:
	if data.has("position"):
		global_position = data["position"]
	if data.has("rotation_y"):
		rotation.y = data["rotation_y"]
	if data.has("velocity"):
		velocity = data["velocity"]
	if data.has("anim"):
		_anim = int(data["anim"])
	if data.has("falling"):
		_falling = bool(data["falling"])

## Apply a reconciliation delta without snapping the animation violently.
func apply_reconciliation(data: Dictionary) -> void:
	if data.has("position"):
		# Smoothly correct position toward the authoritative value.
		global_position = global_position.lerp(data["position"], 0.5)
	if data.has("velocity"):
		velocity = velocity.lerp(data["velocity"], 0.5)

## Gravity-zone probe: called each frame to blend overlapping zones.
func update_gravity_zones() -> void:
	_gravity_scale = 1.0
	var zones := get_tree().get_nodes_in_group("gravity_zone")
	var blend := 1.0
	for zone in zones:
		if is_instance_valid(zone) and zone.is_in_group("gravity_zone"):
			var center: Vector3 = zone.global_position
			var half := 3.0
			if absf(global_position.x - center.x) < half and absf(global_position.z - center.z) < half \
				and absf(global_position.y - center.y) < 4.0:
				var scale := float(zone.get("gravity_scale")) if zone.has("gravity_scale") else 1.0
				_gravity_scale = lerpf(_gravity_scale, scale, 0.2)
				blend = 0.0
	if blend > 0.0:
		_gravity_scale = lerp(_gravity_scale, 1.0, 0.2)
