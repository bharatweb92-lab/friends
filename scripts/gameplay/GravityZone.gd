class_name GravityZone
extends Area3D
## Volume that alters the virtual gravity for any player inside. Used by the
## Cosmic Kingdom for reduced-gravity and gravity-switch puzzles. The player
## probes overlapping zones (group "gravity_zone") and blends their scales.

var gravity_scale: float = 0.5
var _mesh: MeshInstance3D

func _ready() -> void:
	monitoring = true
	monitorable = true
	add_to_group("gravity_zone")
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(6.0, 8.0, 6.0)
		_mesh.mesh = box
		_mesh.transparency = 0.6
		add_child(_mesh)
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.0, 8.0, 6.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)
