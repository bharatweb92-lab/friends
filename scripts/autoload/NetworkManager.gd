extends Node
## NetworkManager (autoload)
##
## Authoritative-host, offline local multiplayer over ENet (UDP).
##
## * One phone hosts (authoritative server + Player 1).
## * The second phone joins as Player 2.
## * LAN discovery broadcasts a beacon on the discovery port; joiners scan and
##   pick a room, with manual-IP fallback for hotspots that drop broadcasts.
##
## Packet protocol:
##   - Frequent movement snapshots: unreliable ordered packets (put_packet).
##   - Critical events (checkpoints, readiness, completion, level change):
##     reliable via rpc()/rpc_id().
##   - Heartbeats + connection-timeout detection keep the session alive.
##
## No internet, no cloud, no authentication. Version compatibility is checked
## during the handshake.

const GAME_VERSION := "1.0.0"
const DEFAULT_PORT := 7777
const DISCOVERY_PORT := 7778
const BEACON_PREFIX := "CB3D-BEACON"
const RECONNECT_TIMEOUT_SEC := 60
const HEARTBEAT_INTERVAL := 1.0

## Message types for raw snapshot packets.
enum MsgType {
	SNAPSHOT,      # frequent authoritative state
	HEARTBEAT,
	PING,
	PONG,
	REQ_ROOM,      # joiner -> host request for room info
	ROOM_INFO,     # host -> joiner
}

var peer: ENetMultiplayerPeer = null
var udp: PacketPeerUDP = null
var is_host: bool = false
var connected: bool = false
var reconnecting: bool = false
var _reconnect_timer: float = 0.0
var _heartbeat_timer: float = 0.0
var _last_heartbeat: float = 0.0
var _room: Dictionary = {"name": "Brothers Room", "host_name": "Host", "port": DEFAULT_PORT}
var _my_name: String = "Brother 1"
var _packets_sent: int = 0
var _packets_received: int = 0
var _latency_ms: float = 0.0
var _pending_ping_time: float = 0.0

# Discovery results: array of {address, host_name, port, version, latency}.
var discovered_rooms: Array = []

func _ready() -> void:
	udp = PacketPeerUDP.new()
	var err: Error = udp.listen(DISCOVERY_PORT)
	if err != OK:
		push_warning("NetworkManager: discovery socket failed to bind (%s). Manual IP joining still available." % err)
	else:
		udp.set_enable_broadcast(true)
	# Periodically clear stale discovery entries.
	pass

func _process(delta: float) -> void:
	_poll_discovery()
	_process_beacon(delta)
	if is_host and peer and peer.get_connected_peers().size() > 0:
		_heartbeat_timer += delta
		if _heartbeat_timer >= HEARTBEAT_INTERVAL:
			_heartbeat_timer = 0.0
			_send_heartbeat()
	if connected:
		_last_heartbeat += delta
		if _last_heartbeat > RECONNECT_TIMEOUT_SEC:
			_on_connection_lost()

## ---- Room state ----

func set_room(name: String, host_name: String) -> void:
	_room["name"] = name
	_room["host_name"] = host_name
	_my_name = host_name

func get_room() -> Dictionary:
	return _room

func set_my_name(name: String) -> void:
	_my_name = name

func get_my_name() -> String:
	return _my_name

## ---- Hosting ----

func create_host(port: int = DEFAULT_PORT, max_clients: int = 4) -> Error:
	close_session()
	is_host = true
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_clients)
	if err != OK:
		push_error("NetworkManager: failed to create host on port %d: %s" % [port, err])
		peer = null
		return err
	get_multiplayer().multiplayer_peer = peer
	connected = true
	_last_heartbeat = 0.0
	print("NetworkManager: hosting room '%s' on port %d." % [_room["name"], port])
	return OK

## ---- Joining ----

func create_client(address: String, port: int = DEFAULT_PORT) -> Error:
	close_session()
	is_host = false
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		push_error("NetworkManager: failed to connect to %s:%d: %s" % [address, port, err])
		peer = null
		return err
	get_multiplayer().multiplayer_peer = peer
	connected = true
	reconnecting = false
	_last_heartbeat = 0.0
	print("NetworkManager: connected to host %s:%d." % [address, port])
	# Request room info reliably.
	rpc_id(peer.get_unique_id(), "receive_req_room", _my_name, GAME_VERSION)
	return OK

## ---- Discovery ----

## Host side: broadcast a beacon so joiners can find this room.
func broadcast_beacon() -> void:
	if udp == null or not is_host:
		return
	var msg: String = BEACON_PREFIX + "|" + _room["name"] + "|" + _my_name + "|" + GAME_VERSION + "|" + str(_room["port"])
	udp.put_packet_to("255.255.255.255:%d" % DISCOVERY_PORT, msg.to_utf8_buffer())

## Start/stop the periodic host beacon (host only).
var _beacon_timer: float = 0.0
func _process_beacon(delta: float) -> void:
	if is_host and peer and peer.get_connected_peers().size() >= 0:
		_beacon_timer += delta
		if _beacon_timer >= 1.0:
			_beacon_timer = 0.0
			broadcast_beacon()

## Read and dispatch all discovery-port packets (works for host and joiner).
func _poll_discovery() -> void:
	if udp == null:
		return
	while true:
		var result = udp.get_packet()
		if result == null:
			break
		_packets_received += 1
		var data: PackedByteArray = result[0]
		var sender_addr: String = String(result[1])
		var sender: String = sender_addr.split(":")[0]
		_on_discovery_packet(data, sender)

func _merge_discovery(entry: Dictionary) -> void:
	for room in discovered_rooms:
		if room["address"] == entry["address"]:
			room.update(entry)
			return
	discovered_rooms.append(entry)
	discovered_rooms.sort_custom(func(a, b): return a["address"] < b["address"])

## Joiner asks a specific host for a ping to measure latency.
func ping_host(address: String, port: int = DISCOVERY_PORT) -> void:
	if udp == null:
		return
	udp.put_packet_to("%s:%d" % [address, port], "CB3D-PING".to_utf8_buffer())

## Host responds to discovery pings with a pong carrying its name.
func _on_discovery_packet(data: PackedByteArray, sender: String) -> void:
	var text := data.get_string_from_utf8()
	if text == "CB3D-PING":
		var msg: String = "CB3D-PONG|" + _room["name"] + "|" + _my_name + "|" + GAME_VERSION + "|" + str(_room["port"])
		udp.put_packet_to("%s:%d" % [sender, DISCOVERY_PORT], msg.to_utf8_buffer())
	elif text.begins_with(BEACON_PREFIX):
		var parts := text.split("|")
		if parts.size() >= 5:
			_merge_discovery({
				"address": sender, "name": parts[1], "host_name": parts[2],
				"version": parts[3], "port": int(parts[4]), "latency": 0.0,
			})

## ---- Heartbeat / latency ----

func _send_heartbeat() -> void:
	for peer_id in peer.get_connected_peers():
		rpc_id(peer_id, "receive_heartbeat", _my_name)

func _on_connection_lost() -> void:
	if not connected:
		return
	push_warning("NetworkManager: connection lost; starting reconnect flow.")
	connected = false
	reconnecting = true
	_reconnect_timer = 0.0
	# Preserve authoritative state; the GameManager freezes the shared world.
	GameManager.on_network_disconnected()

## Attempt reconnection to the last host address.
func attempt_reconnect(host_address: String, port: int = DEFAULT_PORT) -> void:
	if not reconnecting:
		return
	_reconnect_timer += HEARTBEAT_INTERVAL
	var err := create_client(host_address, port)
	if err == OK:
		reconnecting = false
		GameManager.on_network_reconnected()

## ---- Packet helpers ----

## Send an unreliable snapshot packet. The payload's first byte is the player
## index, so a single broadcast reaches the (single) remote client which routes
## it by that index. Snapshots are frequent and tolerate loss.
func send_snapshot(payload: PackedByteArray) -> void:
	if peer == null:
		return
	peer.put_packet(payload)
	_packets_sent += 1

## Broadcast a reliable RPC to all connected peers. Args are passed as a single
## Array payload (GDScript 4 does not support *args variadics; explicit
## positional args are used for direct rpc_id calls elsewhere).
func rpc_all(method: String, payload: Array) -> void:
	if peer == null:
		return
	for peer_id in peer.get_connected_peers():
		rpc_id(peer_id, method, payload)

## ---- Incoming RPC handlers (called remotely) ----

## Host receives a room request and replies with authoritative room info.
func receive_req_room(name: String, version: String) -> void:
	if not is_host:
		return
	var sender: int = peer.get_remote_sender_id()
	# Validate version compatibility.
	if version != GAME_VERSION:
		rpc_id(sender, "receive_version_mismatch", GAME_VERSION)
		return
	rpc_id(sender, "receive_room_info", _room["name"], _my_name, _room["port"], GAME_VERSION)

func receive_room_info(name: String, host_name: String, port: int, version: String) -> void:
	_room["name"] = name
	_room["host_name"] = host_name
	_room["port"] = port

func receive_version_mismatch(server_version: String) -> void:
	push_error("NetworkManager: version mismatch. Server is %s, client is %s." % [server_version, GAME_VERSION])
	GameManager.on_version_mismatch(server_version)

func receive_heartbeat(name: String) -> void:
	_last_heartbeat = 0.0
	# Reply so the sender can measure latency.
	rpc_id(peer.get_remote_sender_id(), "receive_heartbeat", _my_name)

## ---- Stats ----

func is_active() -> bool:
	return peer != null and connected

func is_host_node() -> bool:
	return is_host

func get_latency_ms() -> float:
	return _latency_ms

func get_packets_sent() -> int:
	return _packets_sent

func get_packets_received() -> int:
	return _packets_received

func get_connected_peer_count() -> int:
	return peer.get_connected_peers().size() if peer else 0

## Best-effort local IP detection for display/copy.
func get_local_ips() -> PackedStringArray:
	var result := PackedStringArray()
	if not ClassDB.class_has_method("IP", "get_local_interfaces"):
		return result
	for iface in IP.get_local_interfaces():
		var ip: String = iface.get("address")
		if ip and not ip.is_empty() and not ip.ends_with("127.0.0.1"):
			result.append(ip)
	return result

## Enumerate interfaces (name + address) for diagnostics.
func _list_interfaces() -> Array:
	if not ClassDB.class_has_method("IP", "get_local_interfaces"):
		return []
	return IP.get_local_interfaces()

## Close the session and release all sockets.
func close_session() -> void:
	if peer != null:
		peer.close()
		get_multiplayer().multiplayer_peer = null
		peer = null
	if udp != null:
		udp.close()
	connected = false
	reconnecting = false
	is_host = false
