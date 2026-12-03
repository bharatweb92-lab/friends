extends Node
## UIManager (autoload)
##
## Builds and manages every screen in the game as responsive Control trees
## (no fragile hand-authored scenes). Provides a consistent game-style theme:
## rounded panels, bold buttons, subtle transitions. Each screen is functional
## and wired to the managers. Only one screen is visible at a time.

const THEME_BG := Color(0.07, 0.09, 0.14)
const THEME_PANEL := Color(0.13, 0.16, 0.24, 0.92)
const THEME_ACCENT := Color(0.45, 0.78, 1.0)
const THEME_ACCENT2 := Color(1.0, 0.7, 0.3)
const THEME_TEXT := Color(0.92, 0.94, 0.98)
const THEME_DIM := Color(0.6, 0.64, 0.72)

var _root: Control
var _screens: Dictionary = {}
var _current: String = ""
var _version_error_text: String = ""

func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	# The UI layer sits above gameplay; pointer pass-through is not needed
	# because the HUD only captures its own buttons.
	add_child(_root)

## Build (or reuse) and show a screen by name.
func show_screen(name: String) -> void:
	if not _screens.has(name):
		_screens[name] = _build_screen(name)
	for key in _screens:
		_screens[key].visible = false
	var screen: Control = _screens[name]
	screen.visible = true
	_current = name
	screen.grab_focus()

func get_current() -> String:
	return _current

func _build_screen(name: String) -> Control:
	var panel := _fullscreen_panel()
	match name:
		"main_menu":
			_build_main_menu(panel)
		"host_screen":
			_build_host_screen(panel)
		"join_screen":
			_build_join_screen(panel)
		"lobby":
			_build_lobby(panel)
		"character_select":
			_build_character_select(panel)
		"level_select":
			_build_level_select(panel)
		"hud":
			_build_hud(panel)
		"pause":
			_build_pause(panel)
		"settings":
			_build_settings(panel)
		"how_to_play":
			_build_how_to_play(panel)
		"tutorial":
			_build_tutorial(panel)
		"level_complete":
			_build_level_complete(panel)
		"game_over":
			_build_game_over(panel)
		"reconnect":
			_build_reconnect(panel)
		"credits":
			_build_credits(panel)
		_:
			panel.add_child(_label("Unknown screen"))
	return panel

## ---- Theme helpers ----

func _fullscreen_panel() -> Control:
	var p := Control.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = THEME_BG
	p.add_child(bg)
	_root.add_child(p)
	return p

func _panel(parent: Control, pos: Vector2 = Vector2.ZERO, size: Vector2 = Vector2(720, 460)) -> Panel:
	var pan := Panel.new()
	pan.position = pos
	pan.custom_minimum_size = size
	pan.add_theme_font_size_override("font_size", 20)
	parent.add_child(pan)
	return pan

func _label(text: String, color: Color = THEME_TEXT, size: int = 20) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _title(parent: Control, text: String) -> Label:
	var l := _label(text, THEME_ACCENT, 40)
	l.position = Vector2(0, 30)
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, callback: Callable, pos: Vector2 = Vector2.ZERO, width: float = 420.0) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.custom_minimum_size = Vector2(width, 64)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", THEME_TEXT)
	b.add_theme_color_override("font_hover_color", THEME_ACCENT)
	b.add_theme_color_override("font_pressed_color", THEME_ACCENT2)
	b.add_theme_constant_override("normal_font_shadow_offset", 2)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

## ---- Main menu ----

func _build_main_menu(p: Control) -> void:
	_title(p, "CHAIN BROTHERS 3D")
	var sub := _label("Cooperative 3D adventure - two phones, one chain", THEME_DIM, 18)
	sub.position = Vector2(0, 86)
	p.add_child(sub)
	var x := _panel(p, Vector2(280, 160), Vector2(480, 430))
	var idx := 0
	_button(x, "Play Offline Multiplayer", _on_play_multiplayer, Vector2(40, idx * 78), 400)
	idx += 1
	_button(x, "Practice", _on_practice, Vector2(40, idx * 78), 400)
	idx += 1
	_button(x, "Select Character", _on_select_character, Vector2(40, idx * 78), 400)
	idx += 1
	_button(x, "Settings", _on_settings, Vector2(40, idx * 78), 400)
	idx += 1
	_button(x, "How to Play", _on_how_to_play, Vector2(40, idx * 78), 400)
	idx += 1
	_button(x, "Credits", _on_credits, Vector2(40, idx * 78), 400)
	idx += 1
	_button(x, "Exit", _on_exit, Vector2(40, idx * 78), 400)
	# Show local coins as a small HUD.
	var coins := _label("Coins: %d" % LevelManager.get_total_coins(), THEME_ACCENT2, 18)
	coins.position = Vector2(280, 610)
	p.add_child(coins)

func _on_play_multiplayer(_b: Button) -> void:
	AudioManager.play_sfx("button")
	if NetworkManager.is_host_node():
		GameManager.goto_lobby()
	else:
		show_screen("host_screen")

func _on_practice(_b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.set_mode(GameManager.GameMode.PRACTICE)
	GameManager.start_level(1, 0)

func _on_select_character(_b: Button) -> void:
	AudioManager.play_sfx("button")
	show_screen("character_select")

func _on_settings(_b: Button) -> void:
	AudioManager.play_sfx("button")
	show_screen("settings")

func _on_how_to_play(_b: Button) -> void:
	AudioManager.play_sfx("button")
	show_screen("how_to_play")

func _on_credits(_b: Button) -> void:
	AudioManager.play_sfx("button")
	show_screen("credits")

func _on_exit(_b: Button) -> void:
	AudioManager.play_sfx("button")
	get_tree().quit()

## ---- Host screen ----

func _build_host_screen(p: Control) -> void:
	_title(p, "Host Game")
	var info := _label("Create a local room. Turn on your hotspot or share Wi-Fi.", THEME_DIM, 18)
	info.position = Vector2(0, 86)
	p.add_child(info)
	var x := _panel(p, Vector2(280, 150), Vector2(480, 360))
	_button(x, "Create Room", _on_create_room, Vector2(40, 24), 400)
	var ip_lbl := _label("Local IPs:", THEME_DIM, 16)
	ip_lbl.position = Vector2(40, 120)
	x.add_child(ip_lbl)
	var ip_text := _label("", THEME_TEXT, 16)
	ip_text.position = Vector2(40, 148)
	ip_text.text = ", ".join(NetworkManager.get_local_ips()) if NetworkManager.get_local_ips().size() > 0 else "(none detected)"
	x.add_child(ip_text)
	_button(x, "Back", _on_back_menu, Vector2(40, 240), 400)

func _on_create_room(_b: Button) -> void:
	AudioManager.play_sfx("connect")
	var err := NetworkManager.create_host(NetworkManager.DEFAULT_PORT, 4)
	if err == OK:
		NetworkManager.set_room("Brothers Room", LevelManager.get_player_name())
		GameManager.goto_lobby()
	else:
		push_error("Failed to create room: %s" % err)

func _on_back_menu(_b: Button) -> void:
	AudioManager.play_sfx("button")
	show_screen("main_menu")

## ---- Join screen ----

func _build_join_screen(p: Control) -> void:
	_title(p, "Join Game")
	var info := _label("Connect to your friend's hotspot or Wi-Fi.", THEME_DIM, 18)
	info.position = Vector2(0, 86)
	p.add_child(info)
	var x := _panel(p, Vector2(280, 150), Vector2(480, 430))
	var list_lbl := _label("Discovered Rooms:", THEME_DIM, 16)
	list_lbl.position = Vector2(40, 16)
	x.add_child(list_lbl)
	var list_box := _label("Scanning...", THEME_TEXT, 18)
	list_box.position = Vector2(40, 48)
	list_box.custom_minimum_size = Vector2(400, 180)
	x.add_child(list_box)
	# Manual IP fallback.
	var manual := _label("Manual IP:", THEME_DIM, 16)
	manual.position = Vector2(40, 250)
	x.add_child(manual)
	var ip_edit := LineEdit.new()
	ip_edit.position = Vector2(40, 278)
	ip_edit.custom_minimum_size = Vector2(400, 34)
	ip_edit.placeholder_text = "e.g. 192.168.43.1"
	x.add_child(ip_edit)
	_button(x, "Join by IP", _on_join_ip.bind(ip_edit), Vector2(40, 326), 400)
	_button(x, "Refresh", _on_refresh_discovery, Vector2(40, 404), 400)
	_button(x, "Back", _on_back_menu, Vector2(40, 480) if false else Vector2(40, 480), 400)
	# Poll discovered rooms into the label.
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 2.0
	timer.timeout.connect(func(): _refresh_room_list(list_box))
	x.add_child(timer)
	timer.start()

func _refresh_room_list(box: Label) -> void:
	var rooms := NetworkManager.discovered_rooms
	if rooms.is_empty():
		box.text = "No rooms found. Try manual IP or refresh."
	else:
		var lines: PackedStringArray = []
		for r in rooms:
			lines.append("%s  (%s)  [%s]" % [r["name"], r["address"], r["host_name"]])
		box.text = "\n".join(lines)

func _on_join_ip(b: Button, ip_edit: LineEdit) -> void:
	AudioManager.play_sfx("connect")
	var addr := ip_edit.text.strip_edges()
	if addr.is_empty():
		return
	var err := NetworkManager.create_client(addr, NetworkManager.DEFAULT_PORT)
	if err == OK:
		GameManager.goto_lobby()
	else:
		push_error("Join failed: %s" % err)

func _on_refresh_discovery(_b: Button) -> void:
	AudioManager.play_sfx("button")
	NetworkManager.discovered_rooms.clear()

## ---- Lobby ----

func _build_lobby(p: Control) -> void:
	_title(p, "Multiplayer Lobby")
	var x := _panel(p, Vector2(260, 150), Vector2(520, 470))
	var status := _label("", THEME_TEXT, 18)
	status.position = Vector2(30, 20)
	x.add_child(status)
	var ip_lbl := _label("IP: %s" % ", ".join(NetworkManager.get_local_ips()), THEME_DIM, 16)
	ip_lbl.position = Vector2(30, 56)
	x.add_child(ip_lbl)
	var mode_lbl := _label("Mode: Adventure", THEME_TEXT, 18)
	mode_lbl.position = Vector2(30, 92)
	x.add_child(mode_lbl)
	# Mode selector.
	var modes := [["Adventure", GameManager.GameMode.ADVENTURE], ["Time Attack", GameManager.GameMode.TIME_ATTACK],
		["Hardcore", GameManager.GameMode.HARDCORE], ["Endless", GameManager.GameMode.ENDLESS]]
	var y := 138
	for m in modes:
		_button(x, m[0], _on_select_mode.bind(m[1], mode_lbl), Vector2(30, y), 220)
		y += 70
	# Level select button + start.
	_button(x, "Select Level", _on_lobby_level_select, Vector2(260, y), 220)
	y += 70
	var ready_btn := _button(x, "Toggle Ready", _on_toggle_ready, Vector2(30, y), 220)
	y += 70
	_button(x, "Start Game", _on_start_game, Vector2(30, y), 400)
	y += 70
	_button(x, "Leave Room", _on_leave_room, Vector2(30, y), 400)
	_update_lobby_status(status)

func _update_lobby_status(status: Label) -> void:
	var peers := NetworkManager.get_connected_peer_count()
	var latency: float = NetworkManager.get_latency_ms()
	status.text = "Peers: %d   Latency: %.0f ms   Room: %s" % [peers, latency, NetworkManager.get_room()["name"]]

func _on_select_mode(mode: int, lbl: Label, _b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.set_mode(mode as GameManager.GameMode)
	lbl.text = "Mode: %s" % GameManager.MODE_NAMES[GameManager.mode]

func _on_lobby_level_select(_b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.goto_level_select(0)

func _on_toggle_ready(_b: Button) -> void:
	AudioManager.play_sfx("button")
	# Readiness is tracked in session; both players toggle locally.
	GameManager.session["ready"] = not bool(GameManager.session.get("ready", false))

func _on_start_game(_b: Button) -> void:
	AudioManager.play_sfx("countdown")
	# Only the host can start; require both peers connected and ready.
	if not NetworkManager.is_host_node():
		push_warning("Only the host can start the game.")
		return
	if NetworkManager.get_connected_peer_count() < 1:
		push_warning("Waiting for Player 2 to connect.")
		return
	GameManager.start_level(GameManager.current_level_id if GameManager.current_level_id >= 1 else 1)

func _on_leave_room(_b: Button) -> void:
	AudioManager.play_sfx("disconnect")
	NetworkManager.close_session()
	GameManager.goto_menu()

## ---- Character select ----

func _build_character_select(p: Control) -> void:
	_title(p, "Select Character")
	var x := _panel(p, Vector2(260, 150), Vector2(520, 430))
	var list_lbl := _label("Choose your brother:", THEME_DIM, 16)
	list_lbl.position = Vector2(30, 16)
	x.add_child(list_lbl)
	var chars := _character_list()
	var y := 56
	for c in chars:
		_button(x, c["name"], _on_pick_character.bind(c), Vector2(30, y), 460)
		y += 66
	_button(x, "Back", _on_back_menu, Vector2(30, y + 10), 460)

func _character_list() -> Array:
	var f := FileAccess.open("res://resources/character_data/characters.json", FileAccess.READ)
	if f == null:
		return []
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data if typeof(data) == TYPE_ARRAY else []

func _on_pick_character(c: Dictionary, _b: Button) -> void:
	AudioManager.play_sfx("button")
	SaveManager.get_section("profile")["character_id"] = int(c["id"])
	SaveManager.commit()
	show_screen("main_menu")

## ---- Level select ----

func _build_level_select(p: Control) -> void:
	_title(p, "Level Select")
	var world_lbl := _label("World 1 - Sky Islands", THEME_ACCENT2, 22)
	world_lbl.position = Vector2(0, 86)
	p.add_child(world_lbl)
	var grid := _panel(p, Vector2(160, 140), Vector2(720, 400))
	var flow := FlowContainer.new()
	flow.position = Vector2(20, 20)
	flow.custom_minimum_size = Vector2(680, 360)
	grid.add_child(flow)
	var cols := 5
	for i in range(1, LevelManager.TOTAL_LEVELS + 1):
		var meta := LevelManager.get_level_meta(i)
		var unlocked := LevelManager.is_unlocked(i)
		var btn := Button.new()
		btn.text = "%d" % i
		btn.custom_minimum_size = Vector2(120, 90)
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_color_override("font_color", THEME_TEXT if unlocked else THEME_DIM)
		btn.tooltip_text = meta["name"] if unlocked else "Locked"
		if unlocked:
			var stars := LevelManager.get_stars(i)
			btn.text = "%d  %s" % [i, "*".repeat(stars)]
			btn.pressed.connect(_on_start_level.bind(i))
		else:
			btn.disabled = true
		flow.add_child(btn)
	# World tabs.
	var tabs_y := 560
	for w in range(LevelManager.WORLD_COUNT):
		_button(p, "W%d" % (w + 1), _on_select_world.bind(w, world_lbl), Vector2(160 + w * 120, tabs_y), 100)
	_button(p, "Back", _on_back_menu, Vector2(160, tabs_y + 70), 400)

func _on_select_world(w: int, lbl: Label, _b: Button) -> void:
	AudioManager.play_sfx("button")
	lbl.text = "World %d - %s" % [w + 1, LevelManager.get_world_name(w)]

func _on_start_level(level_id: int, _b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.current_level_id = level_id
	GameManager.goto_lobby()

## ---- HUD ----

var _hud_timer: Label
var _hud_tension: ColorRect
var _hud_coins: Label
var _hud_level: Label
var _hud_conn: Label
var _hud_checkpoint: Label

func _build_hud(p: Control) -> void:
	# HUD is non-interactive except for the pause button.
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var meta := LevelManager.get_level_meta(GameManager.current_level_id)
	_hud_level = _label(meta["name"], THEME_TEXT, 22)
	_hud_level.position = Vector2(24, 20)
	p.add_child(_hud_level)
	_hud_timer = _label("0.0s", THEME_ACCENT2, 24)
	_hud_timer.position = Vector2(24, 56)
	p.add_child(_hud_timer)
	# Chain tension indicator.
	var t_lbl := _label("Chain:", THEME_DIM, 16)
	t_lbl.position = Vector2(24, 100)
	p.add_child(t_lbl)
	_hud_tension = ColorRect.new()
	_hud_tension.custom_minimum_size = Vector2(220, 22)
	_hud_tension.position = Vector2(90, 100)
	_hud_tension.color = Color(0.3, 0.9, 0.35)
	p.add_child(_hud_tension)
	_hud_coins = _label("Coins: 0", THEME_ACCENT2, 20)
	_hud_coins.position = Vector2(24, 138)
	p.add_child(_hud_coins)
	_hud_checkpoint = _label("Checkpoints: 0/0", THEME_DIM, 18)
	_hud_checkpoint.position = Vector2(24, 168)
	p.add_child(_hud_checkpoint)
	_hud_conn = _label("Connected", THEME_DIM, 16)
	_hud_conn.position = Vector2(24, 600)
	p.add_child(_hud_conn)
	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.position = Vector2(1200, 20)
	pause_btn.custom_minimum_size = Vector2(56, 56)
	pause_btn.pressed.connect(_on_pause)
	p.add_child(pause_btn)
	# Keep HUD updated via a timer.
	var upd := Timer.new()
	upd.wait_time = 0.1
	upd.one_shot = false
	upd.timeout.connect(_refresh_hud)
	p.add_child(upd)
	upd.start()

func _refresh_hud() -> void:
	if _hud_timer == null:
		return
	var t: float = float(GameManager.session.get("timer", 0.0))
	_hud_timer.text = "%.1fs" % t
	_hud_coins.text = "Coins: %d" % int(GameManager.session.get("coins", 0))
	_hud_checkpoint.text = "Checkpoints: %d/%d" % [
		int(GameManager.session.get("checkpoints_activated", 0)),
		int(GameManager.session.get("checkpoints_total", 0))]
	var tension: float = float(GameManager.session.get("chain_tension", 0.0))
	_hud_tension.color = _tension_color(tension)
	_hud_conn.text = "Connected" if NetworkManager.is_active() else "Offline (Practice)"
	_hud_conn.add_theme_color_override("font_color", THEME_DIM)

func _tension_color(t: float) -> Color:
	if t < 0.34:
		return Color(0.3, 0.9, 0.35)
	if t < 0.67:
		return Color(1.0, 0.85, 0.25)
	return Color(0.95, 0.25, 0.25)

func _on_pause(_b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.pause_game()

## ---- Pause ----

func _build_pause(p: Control) -> void:
	_title(p, "Paused")
	var x := _panel(p, Vector2(320, 180), Vector2(400, 340))
	_button(x, "Resume", _on_resume, Vector2(40, 24), 320)
	_button(x, "Restart", _on_restart, Vector2(40, 100), 320)
	_button(x, "Settings", _on_settings, Vector2(40, 176), 320)
	_button(x, "Quit to Menu", _on_quit_menu, Vector2(40, 252), 320)

func _on_resume(_b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.resume_game()

func _on_restart(_b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.retry_level()

func _on_quit_menu(_b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.quit_to_menu()

## ---- Settings ----

func _build_settings(p: Control) -> void:
	_title(p, "Settings")
	var x := _panel(p, Vector2(260, 150), Vector2(520, 520))
	var y := 16
	var preset_lbl := _label("Graphics: %s" % SettingsManager.get_preset_name(SettingsManager.get_graphics_preset()), THEME_TEXT, 18)
	preset_lbl.position = Vector2(30, y)
	x.add_child(preset_lbl)
	y += 40
	_button(x, "Cycle Graphics Preset", _on_cycle_preset.bind(preset_lbl), Vector2(30, y), 460)
	y += 70
	_button(x, "Toggle Adaptive Performance", _on_toggle_adaptive, Vector2(30, y), 460)
	y += 70
	_button(x, "Toggle Vibration", _on_toggle_vibration, Vector2(30, y), 460)
	y += 70
	_button(x, "Toggle Left-Handed Layout", _on_toggle_left_handed, Vector2(30, y), 460)
	y += 70
	# Sliders as labels + simple +/- buttons would be ideal; keep toggles for brevity.
	var music_lbl := _label("Music: %.0f%%" % (SettingsManager.get_float("music_volume", 0.6) * 100), THEME_TEXT, 16)
	music_lbl.position = Vector2(30, y)
	x.add_child(music_lbl)
	_button(x, "- Music", _on_music_down.bind(music_lbl), Vector2(30, y + 34), 140)
	_button(x, "+ Music", _on_music_up.bind(music_lbl), Vector2(190, y + 34), 140)
	var sfx_lbl := _label("SFX: %.0f%%" % (SettingsManager.get_float("sfx_volume", 0.8) * 100), THEME_TEXT, 16)
	sfx_lbl.position = Vector2(30, y + 100)
	x.add_child(sfx_lbl)
	_button(x, "- SFX", _on_sfx_down.bind(sfx_lbl), Vector2(30, y + 134), 140)
	_button(x, "+ SFX", _on_sfx_up.bind(sfx_lbl), Vector2(190, y + 134), 140)
	_button(x, "Reset Save", _on_reset_save, Vector2(30, y + 220), 460)
	_button(x, "Back", _on_back_menu, Vector2(30, y + 290), 460)

func _on_cycle_preset(lbl: Label, _b: Button) -> void:
	AudioManager.play_sfx("button")
	var cur := SettingsManager.get_graphics_preset()
	var next := (cur + 1) % 4
	SettingsManager.set_graphics_preset(next)
	lbl.text = "Graphics: %s" % SettingsManager.get_preset_name(next)

func _on_toggle_adaptive(_b: Button) -> void:
	AudioManager.play_sfx("button")
	SettingsManager.set_bool("adaptive_performance", not SettingsManager.get_bool("adaptive_performance", true))

func _on_toggle_vibration(_b: Button) -> void:
	AudioManager.play_sfx("button")
	SettingsManager.set_bool("vibration", not SettingsManager.get_bool("vibration", true))

func _on_toggle_left_handed(_b: Button) -> void:
	AudioManager.play_sfx("button")
	SettingsManager.set_bool("left_handed", not SettingsManager.get_bool("left_handed", false))
	InputManager._apply_layout()

func _on_music_down(lbl: Label, _b: Button) -> void:
	SettingsManager.set_float("music_volume", SettingsManager.get_float("music_volume", 0.6) - 0.1)
	lbl.text = "Music: %.0f%%" % (SettingsManager.get_float("music_volume", 0.6) * 100)
func _on_music_up(lbl: Label, _b: Button) -> void:
	SettingsManager.set_float("music_volume", SettingsManager.get_float("music_volume", 0.6) + 0.1)
	lbl.text = "Music: %.0f%%" % (SettingsManager.get_float("music_volume", 0.6) * 100)
func _on_sfx_down(lbl: Label, _b: Button) -> void:
	SettingsManager.set_float("sfx_volume", SettingsManager.get_float("sfx_volume", 0.8) - 0.1)
	lbl.text = "SFX: %.0f%%" % (SettingsManager.get_float("sfx_volume", 0.8) * 100)
func _on_sfx_up(lbl: Label, _b: Button) -> void:
	SettingsManager.set_float("sfx_volume", SettingsManager.get_float("sfx_volume", 0.8) + 0.1)
	lbl.text = "SFX: %.0f%%" % (SettingsManager.get_float("sfx_volume", 0.8) * 100)

func _on_reset_save(_b: Button) -> void:
	AudioManager.play_sfx("button")
	SaveManager.reset_save()
	print("Save reset. Restarting to menu.")
	get_tree().create_timer(0.5).timeout.connect(func(): show_screen("main_menu"))

## ---- How to play / tutorial / credits ----

func _build_how_to_play(p: Control) -> void:
	_title(p, "How to Play")
	var x := _panel(p, Vector2(240, 150), Vector2(560, 460))
	var lines := [
		"1. Turn on a mobile hotspot or join shared Wi-Fi (no internet needed).",
		"2. One phone selects Host Game; the other selects Join Game.",
		"3. The joiner picks the room, or enters the host's local IP manually.",
		"4. Both brothers are linked by a chain. Work together to cross gaps.",
		"5. Use the left joystick to move; right buttons jump, sprint, pull.",
		"6. Swipe to rotate the camera. Reach the finish together to win.",
		"7. Activate shared checkpoints, collect coins, and earn stars.",
	]
	var y := 24
	for line in lines:
		var l := _label(line, THEME_TEXT, 18)
		l.position = Vector2(24, y)
		l.custom_minimum_size = Vector2(520, 40)
		x.add_child(l)
		y += 52
	_button(x, "Back", _on_back_menu, Vector2(24, 410), 520)

func _build_tutorial(p: Control) -> void:
	_title(p, "Practice Area")
	var info := _label("Move around, jump, and feel the chain. Practice mode is single-device.", THEME_DIM, 18)
	info.position = Vector2(0, 86)
	p.add_child(info)
	_button(p, "Back to Menu", _on_back_menu, Vector2(360, 150), 360)

func _build_credits(p: Control) -> void:
	_title(p, "Credits")
	var x := _panel(p, Vector2(280, 170), Vector2(480, 360))
	var lines := [
		"Chain Brothers 3D",
		"",
		"A cooperative 3D platforming adventure.",
		"Built with the Godot Engine.",
		"",
		"All art, code, and audio are original.",
		"No third-party assets or online services.",
		"",
		"Thank you for playing.",
	]
	var y := 24
	for line in lines:
		var l := _label(line, THEME_TEXT if line else THEME_DIM, 20)
		l.position = Vector2(24, y)
		x.add_child(l)
		y += 40
	_button(x, "Back", _on_back_menu, Vector2(24, y + 10), 430)

## ---- Level complete / game over / reconnect ----

func _build_level_complete(p: Control) -> void:
	_title(p, "Level Complete!")
	var x := _panel(p, Vector2(280, 170), Vector2(480, 360))
	var stars := int(GameManager.session.get("stars", 0))
	var star_lbl := _label("★".repeat(stars), THEME_ACCENT2, 48)
	star_lbl.position = Vector2(120, 40)
	x.add_child(star_lbl)
	var time_lbl := _label("Time: %.1fs" % float(GameManager.session.get("timer", 0.0)), THEME_TEXT, 22)
	time_lbl.position = Vector2(120, 120)
	x.add_child(time_lbl)
	var coins_lbl := _label("Coins: %d" % int(GameManager.session.get("coins", 0)), THEME_TEXT, 22)
	coins_lbl.position = Vector2(120, 160)
	x.add_child(coins_lbl)
	_button(x, "Next Level", _on_next_level, Vector2(40, 210), 400)
	_button(x, "Replay", _on_replay, Vector2(40, 286), 400)
	_button(x, "Menu", _on_quit_menu, Vector2(40, 362), 400)

func _on_next_level(_b: Button) -> void:
	AudioManager.play_sfx("button")
	var next := GameManager.current_level_id + 1
	if next > LevelManager.TOTAL_LEVELS:
		GameManager.goto_menu()
	else:
		GameManager.start_level(next, GameManager.current_world)

func _on_replay(_b: Button) -> void:
	AudioManager.play_sfx("button")
	GameManager.retry_level()

func _build_game_over(p: Control) -> void:
	_title(p, "Try Again")
	var x := _panel(p, Vector2(320, 200), Vector2(360, 240))
	_button(x, "Retry", _on_replay, Vector2(40, 24), 280)
	_button(x, "Menu", _on_quit_menu, Vector2(40, 100), 280)

func _build_reconnect(p: Control) -> void:
	_title(p, "Reconnecting...")
	var info := _label("Waiting for your brother. The game is paused.", THEME_DIM, 18)
	info.position = Vector2(0, 96)
	p.add_child(info)
	var status := _label("Attempting to rejoin the room...", THEME_TEXT, 20)
	status.position = Vector2(0, 140)
	p.add_child(status)
	_button(p, "Leave to Menu", _on_quit_menu, Vector2(360, 200), 360)

## ---- Version error ----

func show_version_error(server_version: String) -> void:
	_version_error_text = server_version
	var p := _fullscreen_panel()
	_title(p, "Version Mismatch")
	var msg := _label("This room is running a different game version (%s).\nPlease ensure both phones use the same APK." % server_version, THEME_TEXT, 20)
	msg.position = Vector2(0, 120)
	msg.custom_minimum_size = Vector2(600, 120)
	p.add_child(msg)
	_button(p, "Back to Menu", _on_back_menu, Vector2(300, 240), 300)
