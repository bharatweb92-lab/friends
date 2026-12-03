class_name Coin
extends Area3D
## Collectible coin. On contact it is consumed, the shared coin counter
## advances, and the collection is broadcast so both devices agree. A small
## spin animation keeps it visually alive until collected.

var collected: bool = false
var _mesh: MeshInstance3D
var _tween: Tween

func _ready() -> void:
	monitoring = true
	monitorable = true
	add_to_group("coin")
	body_entered.connect(_on_body_entered)
	_build()

func _build() -> void:
	if _mesh != null:
		return
	_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.radius = 0.4
	cyl.height = 0.1
	_mesh.mesh = cyl
	_mesh.position.y = 1.2
	add_child(_mesh)
	var shape := SphereShape3D.new()
	shape.radius = 0.7
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	add_child(cs1)

func _process(delta: float) -> void:
	if not collected and _mesh:
		_mesh.rotation.y += delta * 3.0

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	collect()

func collect() -> void:
	if collected:
		return
	collected = true
	AudioManager.play_sfx("coin")
	if _mesh:
		_mesh.visible = false
	GameManager.session["coins"] = int(GameManager.session.get("coins", 0)) + 1
	if NetworkManager.is_active():
		NetworkManager.rpc_all("collect_coin", [get_node_path().hash()])

## Remote collection mirror (client).
func collect_coin(payload: Array) -> void:
	var node_hash: int = int(payload[0])
	if node_hash != get_node_path().hash():
		return
	if not collected:
		collect()
