class_name CameraRig
extends Node3D
## Third-person camera rig. Smoothly follows the midpoint of the two brothers,
## supports swipe-to-rotate (from InputManager), a recenter button, and simple
## raycast collision avoidance so the view doesn't clip through geometry.

var _camera: Camera3D
var _yaw: float = 0.0
var _distance: float = 9.0
var _height: float = 4.5
var _target_pos: Vector3 = Vector3.ZERO
var _ray: RayCast3D

static func new_rig(cam: Camera3D) -> CameraRig:
	var rig := CameraRig.new()
	rig._camera = cam
	cam.parent = rig
	cam.position = Vector3(0.0, _height_default(), -_distance_default())
	return rig

static func _height_default() -> float:
	return 4.5
static func _distance_default() -> float:
	return 9.0

func _ready() -> void:
	add_to_group("camera_rig")
	_ray = RayCast3D.new()
	_ray.enabled = true
	_ray.collision_mask = 1
	add_child(_ray)

## Current horizontal camera yaw (radians), used by players to orient movement.
func get_yaw() -> float:
	return _yaw

## Current follow target (midpoint of the brothers).
func get_target() -> Vector3:
	return _target_pos

func _process(delta: float) -> void:
	if _camera == null:
		return
	# Resolve the follow target from the current players.
	var players := GameManager.get_players()
	if players.is_empty():
		return
	var target := Vector3.ZERO
	var valid := 0
	for p in players:
		if is_instance_valid(p):
			target += p.global_position
			valid += 1
	if valid == 0:
		return
	target /= float(valid)
	_target_pos = target

	# Rotation from touch swipe.
	_yaw += InputManager.consume_camera_delta()
	if InputManager.consume_recenter():
		_yaw = 0.0

	# Desired camera position behind the target based on yaw.
	var offset := Vector3(sin(_yaw), 0.0, cos(_yaw)) * -_distance
	var desired := target + Vector3(0.0, _height, 0.0) + offset

	# Collision avoidance: pull the camera in if a ray to the target is blocked.
	_ray.target_position = target
	_ray.target_position.y += _height * 0.5
	_ray.force_raycast_update()
	if _ray.is_colliding():
		var hit := _ray.get_collision_point()
		var to_target := target - hit
		var safe_dist := to_target.length() * 0.8
		if safe_dist < 2.0:
			safe_dist = 2.0
		desired = hit + (desired - target).normalized() * safe_dist

	# Smooth follow.
	var pos := _camera.global_position.lerp(desired, 1.0 - exp(-8.0 * delta))
	_camera.global_position = pos
	_camera.look_at(target)
