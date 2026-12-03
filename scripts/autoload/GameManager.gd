extends Node
## GameManager (autoload)
##
## Top-level game state machine and orchestrator. Owns the current session
## lifecycle (menu -> lobby -> playing -> complete), the selected game mode,
## shared checkpoint/respawn state, completion rewards, and coordinates the
## other managers. Does not own per-frame gameplay simulation; that lives in
## the level scene and its authoritative host controller.

enum GameState {
	BOOT, MENU, HOST_SCREEN, JOIN_SCREEN, LOBBY, LEVEL_SELECT,
	PLAYING, PAUSED, COMPLETE, GAME_OVER, RECONNECTING,
}

enum GameMode {
	ADVENTURE, TIME_ATTACK, HARDCORE, PRACTICE, ENDLESS,
}

const MODE_NAMES := {
	GameMode.ADVENTURE: "Adventure",
	GameMode.TIME_ATTACK: "Time Attack",
	GameMode.HARDCORE: "Hardcore",
	GameMode.PRACTICE: "Practice",
	GameMode.ENDLESS: "Endless Challenge",
}

var state: GameState = GameState.BOOT
var mode: GameMode = GameMode.ADVENTURE
var current_level_id: int = -1
var current_world: int = -1

# Shared session state, authoritative on the host and mirrored on the client.
var session: Dictionary = {
	"level_id": -1,
	"world": -1,
	"mode": 0,
	"timer": 0.0,
	"coins": 0,
	"checkpoints_activated": 0,
	"checkpoints_total": 0,
	"respawn_point": Vector3.ZERO,
	"chain_length": 3.0,
	"completed": false,
	"hardcore": false,
}

var _level_root: Node3D
var _players: Array = []        # [PlayerController, PlayerController]
var _host_controller: Node      # authoritative gameplay controller (host only)
var _paused_by_user: bool = false

func _ready() -> void:
	state = GameState.MENU

## ---- State transitions ----

func goto_menu() -> void:
	_teardown_level()
	state = GameState.MENU
	UIManager.show_screen("main_menu")

func goto_lobby() -> void:
	state = GameState.LOBBY
	UIManager.show_screen("lobby")

func goto_level_select(world: int = -1) -> void:
	if world < 0:
		world = current_world
	current_world = world
	state = GameState.LEVEL_SELECT
	UIManager.show_screen("level_select")

## Enter a level. Builds the scene and (for multiplayer) ensures both players.
func start_level(level_id: int, world: int = -1) -> void:
	if world < 0:
		world = LevelManager.get_world_of_level(level_id)
	current_level_id = level_id
	current_world = world
	state = GameState.PLAYING
	_build_level(level_id, world)

func _build_level(level_id: int, world: int) -> void:
	_teardown_level()
	# Let LevelManager assemble the scene from reusable modules.
	var built := LevelManager.build_level(level_id, world, mode)
	if built == null:
		push_error("GameManager: failed to build level %d." % level_id)
		state = GameState.MENU
		return
	_level_root = built
	add_child(_level_root)
	# Reset shared session state for the new level.
	session["level_id"] = level_id
	session["world"] = world
	session["timer"] = 0.0
	session["coins"] = 0
	session["completed"] = false
	var checkpoints := _find_checkpoints(_level_root)
	session["checkpoints_total"] = checkpoints.size()
	session["checkpoints_activated"] = 0
	# The GameplayController (inside the built scene) spawns the players.
	AudioManager.set_world_ambient(world)
	AudioManager.play_music()
	UIManager.show_screen("hud")

## Locate checkpoint nodes and the finish trigger in the built level.
func _find_checkpoints(root: Node) -> Array:
	var result: Array = []
	for node in root.get_nodes_in_group("checkpoint"):
		result.append(node)
	return result

## ---- Pause / resume ----

func pause_game() -> void:
	if state != GameState.PLAYING:
		return
	_paused_by_user = true
	state = GameState.PAUSED
	if _level_root:
		_level_root.set_process(false)
		_level_root.set_physics_process(false)
	UIManager.show_screen("pause")
	AudioManager.stop_all_sfx()

func resume_game() -> void:
	if state != GameState.PAUSED:
		return
	_paused_by_user = false
	state = GameState.PLAYING
	if _level_root:
		_level_root.set_process(true)
		_level_root.set_physics_process(true)
	UIManager.show_screen("hud")

func quit_to_menu() -> void:
	AudioManager.stop_music()
	AudioManager.stop_ambient()
	goto_menu()

## ---- Network callbacks ----

func on_network_disconnected() -> void:
	if state == GameState.PLAYING or state == GameState.PAUSED:
		state = GameState.RECONNECTING
		if _level_root:
			_level_root.set_process(false)
			_level_root.set_physics_process(false)
		AudioManager.stop_all_sfx()
		UIManager.show_screen("reconnect")

func on_network_reconnected() -> void:
	if state == GameState.RECONNECTING:
		state = GameState.PLAYING
		if _level_root:
			_level_root.set_process(true)
			_level_root.set_physics_process(true)
		UIManager.show_screen("hud")

func on_version_mismatch(server_version: String) -> void:
	state = GameState.MENU
	UIManager.show_version_error(server_version)

## ---- Shared state updates (called by the authoritative controller) ----

func update_shared_state(data: Dictionary) -> void:
	session.merge(data, true)

## Register the authoritative gameplay controller (host only).
func set_host_controller(ctrl: Node) -> void:
	_host_controller = ctrl

func get_host_controller() -> Node:
	return _host_controller

## ---- Completion ----

## Called when both players reach the finish together (host authoritative).
func complete_level(stars: int, time: float, coins: int) -> void:
	if session.get("completed", false):
		return
	session["completed"] = true
	session["timer"] = time
	var result := LevelManager.record_completion(current_level_id, stars, time, coins)
	SaveManager.commit()
	# Both players receive eligible rewards (handled via local progression).
	UIManager.show_screen("level_complete")
	AudioManager.play_sfx("victory")
	state = GameState.COMPLETE

## ---- Reset / retry ----

func retry_level() -> void:
	start_level(current_level_id, current_world)

## ---- Session state accessors ----

func get_session() -> Dictionary:
	return session

func get_players() -> Array:
	return _players

func get_state() -> GameState:
	return state

func set_mode(new_mode: GameMode) -> void:
	mode = new_mode
	session["hardcore"] = (new_mode == GameMode.HARDCORE)
	if new_mode == GameMode.HARDCORE:
		session["chain_length"] = SettingsManager.get_float("chain_max_length", 3.0) * 0.75

## ---- Teardown ----

func _teardown_level() -> void:
	if _level_root and is_instance_valid(_level_root):
		_level_root.queue_free()
	_level_root = null
	_players.clear()
	_host_controller = null

## Called on app exit to preserve the last shared checkpoint.
func on_exit_requested() -> void:
	if current_level_id >= 0 and _level_root:
		SaveManager.store_checkpoint(current_level_id, {
			"respawn": session.get("respawn_point", Vector3.ZERO),
			"timer": session.get("timer", 0.0),
			"checkpoints": session.get("checkpoints_activated", 0),
		})
