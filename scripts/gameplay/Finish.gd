class_name Finish
extends Area3D
## Finish platform. When both players are inside the trigger volume, the host
## marks the level complete and computes stars/rewards. The client reports its
## presence; the host waits until both are present before finishing.

var _players: Array = []
var _mesh: MeshInstance3D

func _ready() -> void:
	monitoring = true
	monitorable = true
	add_to_group("finish")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exit)
	_build()

func _build() -> void:
	if _mesh != null:
		return
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(6.0, 0.3, 6.0)
	_mesh.mesh = box
	_mesh.position.y = 0.15
	add_child(_mesh)
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.0, 1.0, 6.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_players.append(body)
	_check_complete()

func _on_body_exit(body: Node) -> void:
	_players.erase(body)

func _check_complete() -> void:
	# Count distinct player indices currently inside.
	var ids: Array = []
	for p in _players:
		if is_instance_valid(p) and p.has_method("get_player_index"):
			var idx := int(p.get_player_index())
			if not ids.has(idx):
				ids.append(idx)
	if ids.size() >= 2 and NetworkManager.is_host_node():
		_finish_level()

func _finish_level() -> void:
	if GameManager.session.get("completed", false):
		return
	var time := float(GameManager.session.get("timer", 0.0))
	var resets := int(GameManager.session.get("resets", 0))
	var objs_done := int(GameManager.session.get("objectives_done", 0))
	var objs_total := int(GameManager.session.get("objectives_total", 0))
	var stars := LevelManager.compute_stars(GameManager.current_level_id, time, resets, objs_done, objs_total)
	var coins := 10 + stars * 5
	GameManager.complete_level(stars, time, coins)

## Remote: client notifies host that its player is in the finish zone.
func report_player_in_finish(player_index: int) -> void:
	_check_complete()
