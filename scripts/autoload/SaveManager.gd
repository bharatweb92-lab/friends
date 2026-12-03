extends Node
## SaveManager (autoload)
##
## Resilient, versioned, local-only persistence using user:// JSON files.
## Writes are atomic (temp file + rename) and validated on load so a corrupt or
## missing save never breaks boot. No cloud, no accounts, fully offline.

const SAVE_VERSION := 1
const SAVE_FILE := "user://save/chain_brothers_save.json"
const TEMP_FILE := "user://save/chain_brothers_save.tmp"

## In-memory state, one dictionary per logical section.
var _sections: Dictionary = {}
var _dir: DirAccess

func _ready() -> void:
	_ensure_dirs()
	_sections = {
		"profile": {},
		"progression": {},
		"settings": {},
		"last_checkpoint": {},
	}
	load_save()

func _ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute("user://save")
	_dir = DirAccess.open("user://save")

## Load and validate the save file. Silent on missing/corrupt files.
func load_save() -> void:
	if not FileAccess.file_exists(SAVE_FILE):
		return
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if f == null:
		push_warning("SaveManager: could not open save file for reading.")
		return
	var text := f.get_as_text()
	f.close()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("SaveManager: save file is not a valid dictionary; keeping defaults.")
		return
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_warning("SaveManager: save version mismatch (%s vs %s); migrating to defaults." % [
			data.get("version", 0), SAVE_VERSION])
		return
	# Merge known sections, ignoring unknown keys defensively.
	for key in data.get("sections", {}).keys():
		if _sections.has(key):
			_sections[key] = data["sections"][key]

## Persist all sections atomically.
func write_save() -> void:
	var payload := {
		"version": SAVE_VERSION,
		"sections": _sections,
	}
	var text := JSON.stringify(payload, "\t")
	# Write to a temp file first, then rename over the target.
	var w := FileAccess.open(TEMP_FILE, FileAccess.WRITE)
	if w == null:
		push_error("SaveManager: failed to open temp file for writing.")
		return
	w.store_string(text)
	w.flush()
	w.close()
	var ok := _rename(TEMP_FILE, SAVE_FILE)
	if not ok:
		push_error("SaveManager: atomic save rename failed.")

func _rename(from: String, to: String) -> bool:
	if _dir == null:
		_dir = DirAccess.open("user://save")
	if _dir == null:
		return false
	return _dir.rename_absolute(from, to) == OK

## ---- Section helpers ----

func get_section(name: String) -> Dictionary:
	if not _sections.has(name):
		_sections[name] = {}
	return _sections[name]

func set_section(name: String, value: Dictionary) -> void:
	_sections[name] = value

func update_section(name: String, callback: Callable) -> void:
	var sec := get_section(name)
	callback.call(sec)
	# write_save() is called explicitly by mutating code to batch writes.

## Commit everything to disk.
func commit() -> void:
	write_save()

## Wipe the save (used by Settings > Reset).
func reset_save() -> void:
	_sections = {
		"profile": {},
		"progression": {},
		"settings": {},
		"last_checkpoint": {},
	}
	write_save()

## Convenience: record a last shared checkpoint for a level.
func store_checkpoint(level_id: int, data: Dictionary) -> void:
	get_section("last_checkpoint")[str(level_id)] = data
	commit()

func get_checkpoint(level_id: int) -> Dictionary:
	return get_section("last_checkpoint").get(str(level_id), {})
