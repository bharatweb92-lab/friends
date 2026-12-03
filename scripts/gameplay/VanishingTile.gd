class_name VanishingTile
extends StaticBody3D
## Platform that retracts after a player steps on it, then returns after a
## cooldown. Forces the pair to coordinate timing. Collision and mesh are
## toggled together so the surface is simply gone while retracted.

var delay: float = 2.0
var respawn_delay: float = 3.0
var _retracted: bool = false
var _timer: float = 0.0
var _mode: int = 0   # 0 = retract while stood on, 1 = retract after first touch
var _mesh: MeshInstance3D
var _shape: BoxShape3D
var _collision: CollisionShape3D
var _sensor: Area3D

func _ready() -> void:
	_build()
	_sensor = Area3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 0.4, 3.0)
	var scs := CollisionShape3D.new()
	scs.shape = shape
	_sensor.add_child(scs)
	_sensor.body_entered.connect(_on_player_enter)
	add_child(_sensor)

func _build() -> void:
	if _mesh != null:
		return
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3.0, 1.0, 3.0)
	_mesh.mesh = box
	_mesh.position.y = 0.5
	add_child(_mesh)
	_shape = BoxShape3D.new()
	_shape.size = Vector3(3.0, 1.0, 3.0)
	_collision = CollisionShape3D.new()
	_collision.shape = _shape
	add_child(_collision)

func _on_player_enter(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if _retracted:
		return
	if _mode == 0:
		# Retract shortly after the player leaves.
		_timer = 0.0
	else:
		_retract()

func _physics_process(delta: float) -> void:
	if _retracted:
		_timer += delta
		if _timer >= respawn_delay:
			_restore()
		return
	if _mode == 0 and _timer > 0.0:
		_timer += delta
		if _timer >= delay:
			_retract()

func _retract() -> void:
	_retracted = true
	_collision.disabled = true
	_mesh.visible = false
	if NetworkManager.is_active():
		NetworkManager.rpc_all("set_tile_state", [get_node_path().hash(), true])

func _restore() -> void:
	_retracted = false
	_timer = 0.0
	_collision.disabled = false
	_mesh.visible = true

## Remote state application (client mirrors host).
func set_tile_state(payload: Array) -> void:
	var node_hash: int = int(payload[0])
	var retracted: bool = bool(payload[1])
	if node_hash != get_node_path().hash():
		return
	if retracted:
		_retract()
	else:
		_restore()

func get_surface_velocity(_world_pos: Vector3) -> Vector3:
	return Vector3.ZERO
