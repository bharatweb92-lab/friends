class_name MovingPlatform
extends StaticBody3D
## Reusable moving platform. Drives position with code (not dynamic physics)
## for stability and cheap synchronization. Exposes its velocity so a rider
## (reading CharacterBody3D.get_floor_body()) can be carried along. Supports
## horizontal, vertical, sliding, magnet and orbit variants via `mode`.

signal velocity_changed(vel: Vector3)

enum Mode { HORIZONTAL, VERTICAL, SLIDE, MAGNET, ORBIT, ROTATE }

var mode: Mode = Mode.HORIZONTAL
var range: float = 4.0
var speed: float = 1.2
var _start: Vector3 = Vector3.ZERO
var _axis: Vector3 = Vector3(1.0, 0.0, 0.0)
var _phase: float = 0.0
var _radius: float = 3.0
var _rot_speed: float = 0.5
var velocity: Vector3 = Vector3.ZERO
var _prev_pos: Vector3 = Vector3.ZERO
var _mesh: MeshInstance3D
var _surface: bool = true   # whether players can stand on it

func _ready() -> void:
	_prev_pos = global_position

func configure(new_mode: int, new_range: float, new_speed: float, radius: float = 3.0, rot_speed: float = 0.5) -> void:
	mode = new_mode as Mode
	range = new_range
	speed = new_speed
	_radius = radius
	_rot_speed = rot_speed

func _physics_process(delta: float) -> void:
	var prev := global_position
	var target := _compute_position(delta)
	global_position = target
	velocity = (global_position - prev) / delta if delta > 0.0 else Vector3.ZERO
	velocity_changed.emit(velocity)

func _compute_position(delta: float) -> Vector3:
	match mode:
		Mode.HORIZONTAL, Mode.SLIDE, Mode.MAGNET:
			_phase += delta * speed
			var t := (sin(_phase) + 1.0) * 0.5   # 0..1
			return _start + _axis * (t * range - range * 0.5)
		Mode.VERTICAL:
			_phase += delta * speed
			var vt := (sin(_phase) + 1.0) * 0.5
			return _start + Vector3.UP * (vt * range - range * 0.5)
		Mode.ORBIT, Mode.ROTATE:
			_phase += delta * _rot_speed
			var ang := _phase
			var offset := Vector3(cos(ang), 0.0, sin(ang)) * _radius
			return _start + offset
		_:
			return global_position

## Capture start position once the platform is placed in the tree.
func capture_start() -> void:
	_start = global_position
	_phase = 0.0
	if _mesh == null:
		_build_mesh()

## Uniform surface velocity for riders (duck-typed interface used by players).
func get_surface_velocity(_world_pos: Vector3) -> Vector3:
	return velocity

func _build_mesh() -> void:
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(5.0, 1.0, 5.0)
	_mesh.mesh = box
	_mesh.position.y = 0.5
	add_child(_mesh)
	# Collision matches the box footprint (was CapsuleShape3D, which didn't
	# match the 5x1x5 visual mesh and caused wrong rider detection).
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.0, 1.0, 5.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)
