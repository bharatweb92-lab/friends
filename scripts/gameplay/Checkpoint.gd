class_name Checkpoint
extends Area3D
## Shared checkpoint. When a player touches it, it activates: the respawn point
## is updated, the shared checkpoint counter advances, and the activation is
## broadcast so both players and both devices agree. The host is authoritative
## over the active respawn point.

signal activated()

var active: bool = false
var _index: int = 0
var _mesh: MeshInstance3D
var _light: MeshInstance3D

func _ready() -> void:
	monitoring = true
	monitorable = true
	add_to_group("checkpoint")
	body_entered.connect(_on_body_entered)
	_build()

func set_index(i: int) -> void:
	_index = i

func _build() -> void:
	if _mesh != null:
		return
	# A glowing pillar marker.
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 3.0, 0.6)
	_mesh.mesh = box
	_mesh.position.y = 1.5
	add_child(_mesh)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 3.0, 1.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	activate()

func activate() -> void:
	if active:
		return
	active = true
	AudioManager.play_sfx("checkpoint")
	# Respawn point is the top of the checkpoint pillar.
	var respawn := global_position + Vector3(0.0, 2.0, 0.0)
	GameManager.update_shared_state({"respawn_point": respawn})
	GameManager.session["respawn_point"] = respawn
	GameManager.session["checkpoints_activated"] = int(GameManager.session.get("checkpoints_activated", 0)) + 1
	# Persist the last checkpoint so a recreated session can resume.
	SaveManager.store_checkpoint(GameManager.current_level_id, {"respawn": respawn})
	if NetworkManager.is_active():
		NetworkManager.rpc_all("activate_checkpoint", [get_node_path().hash(), respawn])
	activated.emit()

## Remote activation (client mirrors host).
func activate_checkpoint(payload: Array) -> void:
	var node_hash: int = int(payload[0])
	var respawn: Vector3 = payload[1]
	if node_hash != get_node_path().hash():
		return
	if active:
		return
	active = true
	GameManager.session["respawn_point"] = respawn
	GameManager.session["checkpoints_activated"] = int(GameManager.session.get("checkpoints_activated", 0)) + 1
