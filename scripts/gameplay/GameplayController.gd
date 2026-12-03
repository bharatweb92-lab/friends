class_name GameplayController
extends Node
## Authoritative gameplay controller.
##
## On the host it simulates both brothers' movement, runs the authoritative
## chain physics, advances the shared timer/objectives, and broadcasts compact
## snapshots at a fixed rate. On the client it runs local prediction for its
## own brother, sends input to the host (reliable, rate-limited), and applies
## host snapshots to the remote brother plus reconciliation to its local one.
##
## Critical events (checkpoints, coins, gates, finish) are handled by the
## obstacle nodes via reliable RPCs; this controller only moves snapshots and
## inputs, keeping the network budget small.

const NET_HZ: int = 18
var _net_accum: float = 0.0
var _seq: int = 0

var _root: Node3D
var _blueprint: Dictionary
var _world: int
var _level_id: int
var _mode: int
var _players: Array = []               # [PlayerController, PlayerController]
var _chain: ChainConstraint
var _camera_rig: CameraRig
var _local_index: int = 0
var _remote_input: Dictionary = {}     # host: player_index -> last input
var _snapshot_buffer: Array = []       # client: interpolation buffer
var _respawn_timer: float = 0.0

func setup(root: Node3D, blueprint: Dictionary, world: int, level_id: int, mode: int) -> void:
	_root = root
	_blueprint = blueprint
	_world = world
	_level_id = level_id
	_mode = mode
	_local_index = 0 if NetworkManager.is_host_node() else 1
	_spawn_players(blueprint)
	_chain = ChainConstraint.new()
	_chain.configure(
		SettingsManager.get_chain_max_length(),
		SettingsManager.get_float("chain_pull_strength", 1.0),
		SettingsManager.get_float("chain_tension_softness", 0.5))
	add_child(_chain)
	GameManager.session["objectives_total"] = _count_objectives()
	GameManager.session["objectives_done"] = 0
	GameManager.session["resets"] = 0

func _ready() -> void:
	# The camera rig registers its group in its own _ready, which runs before
	# this controller's _ready (it was added to the root first). Find it here,
	# once the scene is inside the tree.
	_camera_rig = _find_camera_rig()

func _spawn_players(blueprint: Dictionary) -> void:
	var spawns: Array = blueprint.get("spawns", [Vector3.ZERO, Vector3.ZERO])
	_players.clear()
	# Local brother (this device's input).
	var local := PlayerController.new()
	local.player_index = _local_index
	local.is_local = true
	local.set_spawn(spawns[_local_index] if spawns.size() > _local_index else Vector3.ZERO)
	# Apply this device's selected character appearance.
	var local_char := LevelManager.get_selected_character()
	if local_char.is_empty() == false:
		local.apply_appearance(
			Color(float(local_char["body_color"][0]), float(local_char["body_color"][1]), float(local_char["body_color"][2])),
			Color(float(local_char["cloth_color"][0]), float(local_char["cloth_color"][1]), float(local_char["cloth_color"][2])))
	_root.add_child(local)
	_players.append(local)
	# Remote brother.
	var remote_index := 1 - _local_index
	var remote := PlayerController.new()
	remote.player_index = remote_index
	remote.is_local = false
	remote.set_spawn(spawns[remote_index] if spawns.size() > remote_index else Vector3(0.0, 2.0, 4.0))
	_root.add_child(remote)
	_players.append(remote)
	# Register for the camera and HUD.
	GameManager._players = _players

func _find_camera_rig() -> CameraRig:
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("camera_rig"):
			if node is CameraRig:
				return node
	for node in _root.get_nodes_in_group("camera_rig"):
		if node is CameraRig:
			return node
	return null

func _count_objectives() -> int:
	var count := 0
	for node in _root.get_nodes_in_group("obstacle"):
		count += 1
	return count

## ---- Authoritative host simulation ----

func _physics_process(delta: float) -> void:
	if GameManager.get_state() != GameManager.GameState.PLAYING:
		return
	var yaw := _camera_rig.get_yaw() if _camera_rig else 0.0

	if NetworkManager.is_host_node():
		# Player input: local reads touch controls; remote uses last received.
		for p in _players:
			var input: Dictionary
			if p.is_local:
				input = p.build_input(yaw)
			else:
				input = _remote_input.get(p.player_index, {"move": Vector2.ZERO, "jump": false, "sprint": false, "pull": false, "interact": false, "yaw": yaw})
			p.physics_step(delta, input)
			p.update_gravity_zones()
		# Authoritative chain physics.
		var tension := _chain.solve(_players[0], _players[1], delta)
		GameManager.session["chain_tension"] = tension
		if SettingsManager.get_bool("vibration", true) and _chain.is_max_tension():
			_pulse_vibration()
		# Timer.
		GameManager.session["timer"] = float(GameManager.session.get("timer", 0.0)) + delta
		# Respawn on falling off the world.
		_handle_respawn()
		# Broadcast snapshots at a fixed rate.
		_net_accum += delta
		if _net_accum >= 1.0 / NET_HZ:
			_net_accum = 0.0
			_broadcast_snapshot()
	else:
		# Client / single-device practice.
		var local_p: PlayerController = _players[_local_index]
		var input := local_p.build_input(yaw)
		local_p.physics_step(delta, input)
		local_p.update_gravity_zones()
		if _is_practice:
			# Practice mode: drive the dummy brother to follow so the chain
			# mechanic is exercised, then solve the chain locally (no host).
			_practice_drive_remote(delta)
			var tension := _chain.solve(_players[0], _players[1], delta)
			GameManager.session["chain_tension"] = tension
			GameManager.session["timer"] = float(GameManager.session.get("timer", 0.0)) + delta
			_handle_respawn()
		else:
			# Multiplayer client: send input to host (reliable, rate-limited).
			_net_accum += delta
			if _net_accum >= 1.0 / NET_HZ:
				_net_accum = 0.0
				_send_local_input(local_p, input)
	# Apply interpolated remote state on the client.
	_apply_buffered_snapshots()

## Practice mode runs as a single-device session with no host.
func _is_practice() -> bool:
	return _mode == int(GameManager.GameMode.PRACTICE)

## Drive the non-controlled brother to follow the controlled one so a single
## player can feel slack/tension. Bounded speed to stay stable.
func _practice_drive_remote(delta: float) -> void:
	var local_p: PlayerController = _players[_local_index]
	var remote_p: PlayerController = _players[1 - _local_index]
	var to_local := local_p.global_position - remote_p.global_position
	var dist := to_local.length()
	if dist < 0.1:
		return
	var desired := 2.5
	if dist > desired:
		var move := to_local.normalized() * (dist - desired)
		var cap := 8.0 * delta
		move = move.clamp(Vector3(-cap, -cap, -cap), Vector3(cap, cap, cap))
		remote_p.global_position += move
	remote_p.rotation.y = atan2(to_local.x, to_local.z)

func _handle_respawn() -> void:
	_respawn_timer -= get_physics_process_delta()
	for p in _players:
		if p.global_position.y < -25.0 and _respawn_timer <= 0.0:
			p.respawn()
			GameManager.session["resets"] = int(GameManager.session.get("resets", 0)) + 1
			_respawn_timer = 1.0

func _pulse_vibration() -> void:
	if OS.has_feature("android"):
		OS.vibrate(50)

## ---- Network: host broadcast ----

func _broadcast_snapshot() -> void:
	if not NetworkManager.is_host_node():
		return
	_seq += 1
	for i in _players.size():
		var p: PlayerController = _players[i]
		var payload := _pack_snapshot(i, p, float(GameManager.session.get("chain_tension", 0.0)))
		NetworkManager.send_snapshot(payload)

## Pack a compact snapshot: [idx, seq(2), pos(3f), rot(f), vel(3f), anim(1), fall(1), tension(f)].
func _pack_snapshot(idx: int, p: PlayerController, tension: float) -> PackedByteArray:
	var buf := PackedByteArray()
	buf.append(idx)
	buf.append_array(short_to_bytes(_seq))
	var floats := PackedFloat32Array()
	floats.append_array(p.global_position)
	floats.append(p.rotation.y)
	floats.append_array(p.velocity)
	floats.append(tension)
	buf.append_array(floats.as_byte_array())
	buf.append(p.get_animation_state())
	buf.append(1 if p.is_falling() else 0)
	return buf

## ---- Network: client input send ----

func _send_local_input(p: PlayerController, input: Dictionary) -> void:
	var move: Vector2 = input["move"]
	NetworkManager.rpc_all(
		"receive_player_input",
		[
			p.player_index,
			roundf(move.x * 100.0),
			roundf(move.y * 100.0),
			1 if bool(input.get("jump", false)) else 0,
			1 if bool(input.get("sprint", false)) else 0,
			1 if bool(input.get("pull", false)) else 0,
			1 if bool(input.get("interact", false)) else 0,
		])

## ---- Incoming RPCs ----

## Host receives the remote player's input.
func receive_player_input(payload: Array) -> void:
	if not NetworkManager.is_host_node():
		return
	var player_index: int = int(payload[0])
	var move_x: int = int(payload[1])
	var move_y: int = int(payload[2])
	var jump: int = int(payload[3])
	var sprint: int = int(payload[4])
	var pull: int = int(payload[5])
	var interact: int = int(payload[6])
	_remote_input[player_index] = {
		"move": Vector2(float(move_x) / 100.0, float(move_y) / 100.0),
		"jump": jump == 1,
		"sprint": sprint == 1,
		"pull": pull == 1,
		"interact": interact == 1,
		"yaw": _camera_rig.get_yaw() if _camera_rig else 0.0,
	}

## ---- Incoming snapshots (client) ----

func _apply_buffered_snapshots() -> void:
	if NetworkManager.peer == null:
		return
	while true:
		var result = NetworkManager.peer.get_packet()
		if result == null:
			break
		var data: PackedByteArray = result[0]
		if data.size() < 2:
			continue
		var idx := data[0]
		var off := 1
		# Skip seq (2 bytes).
		off += 2
		if idx < 0 or idx >= _players.size():
			continue
		var floats := PackedFloat32Array()
		floats.from_byte_array(data, off)
		off += floats.size() * 4
		if floats.size() < 8:
			continue
		var pos := Vector3(floats[0], floats[1], floats[2])
		var rot_y: float = floats[3]
		var vel := Vector3(floats[4], floats[5], floats[6])
		var tension: float = floats[7]
		var anim := data[off] if off < data.size() else 0
		var falling := data[off + 1] if off + 1 < data.size() else 0
		GameManager.session["chain_tension"] = tension
		var target: PlayerController = _players[idx]
		if not is_instance_valid(target):
			continue
		if target.is_local:
			# Reconcile local prediction smoothly.
			target.apply_reconciliation({"position": pos, "velocity": vel})
		else:
			# Snap remote display (with a tiny interpolation via buffer).
			target.apply_snapshot({"position": pos, "rotation_y": rot_y, "velocity": vel, "anim": anim, "falling": falling == 1})

## ---- Lifecycle ----

func _exit_tree() -> void:
	if NetworkManager.is_host_node() and GameManager.current_level_id >= 0:
		SaveManager.store_checkpoint(GameManager.current_level_id, {
			"respawn": GameManager.session.get("respawn_point", Vector3.ZERO),
			"timer": GameManager.session.get("timer", 0.0),
		})
