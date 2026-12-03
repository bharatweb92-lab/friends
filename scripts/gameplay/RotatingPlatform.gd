class_name RotatingPlatform
extends StaticBody3D
## Slowly rotating platform (also used for orbit paths). Rotates around a pivot
## offset from its own origin. Exposes the tangential surface velocity at any
## world position so riders are carried smoothly. Scripted motion keeps it
## stable and cheap to synchronize.

var radius: float = 3.0
var rot_speed: float = 0.5
var _angle: float = 0.0
var _mesh: MeshInstance3D
var _pivot: Vector3 = Vector3.ZERO

func _ready() -> void:
	_pivot = global_position

func configure(new_radius: float, new_speed: float) -> void:
	radius = new_radius
	rot_speed = new_speed

func _physics_process(delta: float) -> void:
	_angle += delta * rot_speed
	# Move the platform along an orbit around the pivot.
	global_position = _pivot + Vector3(cos(_angle), 0.0, sin(_angle)) * radius
	# Keep the platform's upright orientation but spin it for visual interest.
	rotation.y += delta * rot_speed * 0.5

## Tangential velocity at a world position on the platform.
func get_surface_velocity(world_pos: Vector3) -> Vector3:
	var rel := world_pos - _pivot
	# Tangential direction is perpendicular to the radial offset, around Y.
	var tangential := Vector3(-rel.z, 0.0, rel.x)
	return tangential.normalized() * (radius * rot_speed)

func _build_mesh() -> void:
	if _mesh != null:
		return
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(4.0, 1.0, 4.0)
	_mesh.mesh = box
	_mesh.position.y = 0.5
	add_child(_mesh)
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 1.0, 4.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)

func capture_start() -> void:
	_pivot = global_position
	_angle = 0.0
	_build_mesh()
