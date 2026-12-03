class_name SwitchSystem
extends Node
## Reusable cooperative switch machinery: dual pressure plates and the gates
## they control. Two plates form a pair; the linked gate opens only when both
## plates are simultaneously occupied. The host is authoritative over the
## gate's state: plates run locally for responsiveness and report their pressed
## state to the host, which opens the gate and broadcasts the result.

## Pressure plate: detects a player standing on it.
class PressurePlate:
	extends Area3D

	signal pressed_changed(is_pressed: bool)

	var group_id: int = 0
	var _is_pressed: bool = false
	var _mesh: MeshInstance3D

	func _ready() -> void:
		monitoring = true
		monitorable = true
		_build_mesh()
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)

	func _build_mesh() -> void:
		if _mesh != null:
			return
		_mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(3.0, 0.2, 3.0)
		_mesh.mesh = box
		_mesh.position.y = -0.1
		add_child(_mesh)
		var shape := BoxShape3D.new()
		shape.size = Vector3(3.0, 0.3, 3.0)
		var cs1 := CollisionShape3D.new()
		cs1.shape = shape
		add_child(cs1)

	func _on_body_entered(body: Node) -> void:
		if body.is_in_group("player"):
			_set_pressed(true)

	func _on_body_exited(body: Node) -> void:
		if body.is_in_group("player"):
			_set_pressed(false)

	func _set_pressed(v: bool) -> void:
		if _is_pressed == v:
			return
		_is_pressed = v
		pressed_changed.emit(v)
		# Report to the authoritative host so the gate stays in sync.
		if NetworkManager.is_active():
			NetworkManager.rpc_all("sync_plate_state", [get_node_path().hash(), v])

	func is_pressed() -> bool:
		return _is_pressed

## Gate: a barrier that retracts (moves up) when its pair completes.
class Gate:
	extends StaticBody3D

	var group_id: int = 0
	var _open: bool = false
	var _mesh: MeshInstance3D
	var _open_offset: Vector3 = Vector3(0.0, 4.5, 0.0)
	var _tween: Tween

	func _ready() -> void:
		_build_mesh()

	func _build_mesh() -> void:
		if _mesh != null:
			return
		_mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(6.0, 4.0, 0.5)
		_mesh.mesh = box
		_mesh.position.y = 2.0
		add_child(_mesh)
		var shape := BoxShape3D.new()
		shape.size = Vector3(6.0, 4.0, 0.5)
		var cs2 := CollisionShape3D.new()
		cs2.shape = shape
		add_child(cs2)

	func open() -> void:
		if _open:
			return
		_open = true
		if _tween:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(self, "position", position + _open_offset, 0.4)

	func close() -> void:
		if not _open:
			return
		_open = false
		if _tween:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(self, "position", position - _open_offset, 0.4)

## The level-level manager that owns plates/gates and routes pair completion.
var _plates: Dictionary = {}    # group_id -> Array[PressurePlate]
var _gates: Dictionary = {}     # group_id -> Gate

func register_plate(plate: PressurePlate) -> void:
	if not _plates.has(plate.group_id):
		_plates[plate.group_id] = []
	_plates[plate.group_id].append(plate)
	# Local presses are evaluated on the host immediately.
	plate.pressed_changed.connect(_on_local_plate_changed.bind(plate))

func register_gate(gate: Gate) -> void:
	_gates[gate.group_id] = gate

func _on_local_plate_changed(plate: PressurePlate, _pressed: bool) -> void:
	# Only the host opens gates; clients mirror via set_gate_open broadcasts.
	if NetworkManager.is_host_node():
		_evaluate_group(plate.group_id)

## Authoritative host evaluation: open the gate when all plates in a group are
## pressed.
func _evaluate_group(group_id: int) -> void:
	if not _plates.has(group_id):
		return
	var plates: Array = _plates[group_id]
	if plates.size() < 2:
		return
	var all_pressed := true
	for plate in plates:
		if not plate.is_pressed():
			all_pressed = false
			break
	if all_pressed and _gates.has(group_id):
		_gates[group_id].open()
		NetworkManager.rpc_all("set_gate_open", [group_id, true])

## Called on the host when a client reports a plate's pressed state.
func sync_plate_state(payload: Array) -> void:
	if not NetworkManager.is_host_node():
		return
	var node_hash: int = int(payload[0])
	var pressed: bool = bool(payload[1])
	# Find the plate with this node hash and update it, then evaluate.
	for group_id in _plates:
		for plate in _plates[group_id]:
			if plate.get_node_path().hash() == node_hash:
				plate._is_pressed = pressed
				plate.pressed_changed.emit(pressed)
				_evaluate_group(int(group_id))
				return

## Called on clients when the host broadcasts gate state.
func set_gate_open(payload: Array) -> void:
	var group_id: int = int(payload[0])
	var open: bool = bool(payload[1])
	if not _gates.has(group_id):
		return
	if open:
		_gates[group_id].open()
	else:
		_gates[group_id].close()
