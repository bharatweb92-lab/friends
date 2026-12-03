class_name Conveyor
extends StaticBody3D
## Conveyor surface. Exposes a constant surface velocity; the player's riding
## logic (floor body -> get_surface_velocity) carries them along, so a player
## standing on a conveyor is pushed in its direction without extra physics.

var conveyor_speed: float = 1.5
var direction: Vector3 = Vector3(0.0, 0.0, -1.0)
var _mesh: MeshInstance3D

func _ready() -> void:
	_build()

func configure(new_speed: float, dir: Vector3 = Vector3(0.0, 0.0, -1.0)) -> void:
	conveyor_speed = new_speed
	direction = dir.normalized()

func _build() -> void:
	if _mesh != null:
		return
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(6.0, 1.0, 4.0)
	_mesh.mesh = box
	_mesh.position.y = 0.5
	add_child(_mesh)
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.0, 1.0, 4.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)

func get_surface_velocity(_world_pos: Vector3) -> Vector3:
	return direction * conveyor_speed
