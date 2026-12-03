extends Control
## Main scene entry point. Runs the boot sequence (restore settings + saves
## from local storage) and shows the main menu. No network or downloads.

func _ready() -> void:
	# Boot: ensure saves are on disk, then restore settings and profile.
	SaveManager.load_save()
	SettingsManager.restore(SaveManager.get_section("settings"))
	LevelManager.set_player_name(LevelManager.get_player_name())
	UIManager.show_screen("main_menu")
	# Diagnostics overlay off by default; toggle with F1 for local testing.
	set_process_input(true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if GameManager.get_state() == GameManager.GameState.PLAYING:
			GameManager.pause_game()
		elif GameManager.get_state() == GameManager.GameState.PAUSED:
			GameManager.resume_game()
	elif event.is_action_pressed("camera_reset") and GameManager.get_state() == GameManager.GameState.PLAYING:
		# Recenter handled by InputManager on touch; keyboard reset here.
		pass
