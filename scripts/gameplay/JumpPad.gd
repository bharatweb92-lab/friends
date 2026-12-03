class_name JumpPad
extends Area3D
## Synchronized jump pad: launches any player who touches it upward. The player
## applies the boost locally; the host also broadcasts so both devices see the
## effect consistently. Optional cooperative variant: require both players.

var force: float = 10.0
var require_both: bool = false
var _players: Array = []
var _mesh: MeshInstance3D

func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exit)
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(3.0, 0.4, 3.0)
		_mesh.mesh = box
		_mesh.position.y = 0.2
		add_child(_mesh)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 0.5, 3.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_players.append(body)
	if require_both and _players.size() < 2:
		return
	if body.has_method("apply_jump_force"):
		body.apply_jump_force(force)

func _on_body_exit(body: Node) -> void:
	_players.erase(body)
