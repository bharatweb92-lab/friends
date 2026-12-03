extends Node
## LevelManager (autoload)
##
## Owns the 45-level campaign data and progression. Provides level metadata,
## deterministic blueprint generation (so every level is distinct yet solvable
## using validated reusable modules), and the progression/save API
## (unlocking, stars, best times, coins, achievements). The actual scene
## assembly lives in LevelBuilder; this class is data + bookkeeping.

const LEVELS_PER_WORLD := 9
const WORLD_COUNT := 5
const TOTAL_LEVELS := WORLD_COUNT * LEVELS_PER_WORLD   # 45

## Theme palette per world: [sky_top, sky_bottom, fog, accent, ground].
const WORLD_THEMES: Dictionary = {
	0: {  # Sky Islands
		"name": "Sky Islands",
		"sky_top": Color(0.45, 0.72, 0.95, 1.0),
		"sky_bottom": Color(0.75, 0.88, 1.0, 1.0),
		"fog": Color(0.70, 0.82, 0.95, 1.0),
		"accent": Color(0.35, 0.75, 0.40, 1.0),
		"ground": Color(0.45, 0.62, 0.35, 1.0),
		"ambient": 0,
	},
	1: {  # Lava Kingdom
		"name": "Lava Kingdom",
		"sky_top": Color(0.18, 0.06, 0.04, 1.0),
		"sky_bottom": Color(0.55, 0.20, 0.08, 1.0),
		"fog": Color(0.30, 0.10, 0.05, 1.0),
		"accent": Color(1.0, 0.45, 0.10, 1.0),
		"ground": Color(0.30, 0.22, 0.22, 1.0),
		"ambient": 1,
	},
	2: {  # Frozen Kingdom
		"name": "Frozen Kingdom",
		"sky_top": Color(0.30, 0.50, 0.75, 1.0),
		"sky_bottom": Color(0.70, 0.82, 0.95, 1.0),
		"fog": Color(0.72, 0.84, 0.94, 1.0),
		"accent": Color(0.55, 0.80, 0.95, 1.0),
		"ground": Color(0.78, 0.85, 0.92, 1.0),
		"ambient": 2,
	},
	3: {  # Crazy Factory
		"name": "Crazy Factory",
		"sky_top": Color(0.25, 0.18, 0.30, 1.0),
		"sky_bottom": Color(0.45, 0.30, 0.45, 1.0),
		"fog": Color(0.35, 0.25, 0.40, 1.0),
		"accent": Color(1.0, 0.85, 0.20, 1.0),
		"ground": Color(0.40, 0.35, 0.45, 1.0),
		"ambient": 3,
	},
	4: {  # Cosmic Kingdom
		"name": "Cosmic Kingdom",
		"sky_top": Color(0.05, 0.05, 0.18, 1.0),
		"sky_bottom": Color(0.15, 0.12, 0.35, 1.0),
		"fog": Color(0.10, 0.10, 0.25, 1.0),
		"accent": Color(0.65, 0.55, 1.0, 1.0),
		"ground": Color(0.25, 0.22, 0.40, 1.0),
		"ambient": 4,
	},
}

## Per-world unlockable obstacle vocabulary. Each world introduces new mechanics.
const WORLD_MODULES: Dictionary = {
	0: ["platform", "moving_platform_h", "checkpoint", "coin", "pressure_plate", "gate", "balance_platform", "elevator", "jump_pad", "finish"],
	1: ["platform", "moving_platform_h", "checkpoint", "coin", "pressure_plate", "gate", "vanishing_tile", "rotating_platform", "elevator", "finish"],
	2: ["platform", "moving_platform_h", "checkpoint", "coin", "pressure_plate", "gate", "sliding_platform", "elevator", "jump_pad", "balance_platform", "finish"],
	3: ["platform", "moving_platform_h", "checkpoint", "coin", "pressure_plate", "gate", "conveyor", "rotating_platform", "elevator", "magnet_platform", "finish"],
	4: ["platform", "moving_platform_h", "checkpoint", "coin", "pressure_plate", "gate", "orbit_platform", "gravity_zone", "elevator", "jump_pad", "finish"],
}

## Difficulty name per level (derived from position in world).
func get_level_meta(level_id: int) -> Dictionary:
	var world := (level_id - 1) / LEVELS_PER_WORLD
	var idx := (level_id - 1) % LEVELS_PER_WORLD
	var names_world := [
		["First Connection", "Together We Jump", "Moving Islands", "Broken Bridge", "Double Switch", "Cloud Elevator", "Balance Island", "Sky Railway", "Sky Fortress"],
		["Lava Crossing", "Burning Bridges", "Magma Elevator", "Vanishing Tiles", "Twin Switches", "Lava Laboratory", "Rotating Rocks", "Volcanic Maze", "Fire Fortress"],
		["Frozen Path", "Ice Bridge", "Snowstorm", "Crystal Cave", "Sliding Platforms", "Frozen Elevator", "Ice Balance", "Blizzard Tower", "Frozen Palace"],
		["Conveyor Chaos", "Gear Garden", "Double Control", "Factory Elevator", "Mechanical Maze", "Timing Machine", "Magnetic Platforms", "Assembly Tower", "Factory Escape"],
		["Zero Gravity", "Planet Jump", "Cosmic Bridge", "Orbit Platforms", "Gravity Switch", "Star Maze", "Galaxy Tower", "Final Connection", "Brothers Forever"],
	]
	var name: String = names_world[world][idx]
	var difficulty: String
	if idx <= 1:
		difficulty = "Beginner"
	elif idx <= 4:
		difficulty = "Medium"
	elif idx <= 7:
		difficulty = "Hard"
	else:
		difficulty = "Expert"
	return {
		"id": level_id,
		"world": world,
		"index": idx,
		"name": name,
		"difficulty": difficulty,
		"theme": WORLD_THEMES[world],
	}

func get_world_of_level(level_id: int) -> int:
	return (level_id - 1) / LEVELS_PER_WORLD

func get_world_name(world: int) -> String:
	return WORLD_THEMES.get(world, {}).get("name", "Unknown")

## Deterministic, solvable blueprint generator.
## Returns a dictionary describing platforms, obstacles, spawns, checkpoints,
## coins and the finish. The same seed always yields the same layout.
func generate_blueprint(level_id: int, mode: int = 0) -> Dictionary:
	var meta := get_level_meta(level_id)
	var world: int = meta["world"]
	var seed := level_id * 2654435761
	var rng := _SeededRNG.new(seed)
	var modules: Array = WORLD_MODULES[world]

	# Build a forward path of platforms with a gap that requires cooperation.
	var platforms: Array = []
	var obstacles: Array = []
	var checkpoints: Array = []
	var coins: Array = []
	var spawn_a := Vector3(0.0, 2.0, 0.0)
	var spawn_b := Vector3(0.0, 2.0, 5.0)
	platforms.append({"pos": Vector3(0.0, 0.0, 0.0), "size": Vector3(8.0, 1.0, 8.0)})

	var z := 0.0
	var segments := 6 + world + int(meta["index"] / 2)   # longer/harder with world & level
	segments = clampi(segments, 7, 13)
	var finish_pos := Vector3(0.0, 0.0, -(segments * 6.0))
	var checkpoint_count := clampi(3 + int(meta["index"] / 3), 2, 5)
	if mode == int(GameManager.GameMode.HARDCORE):
		checkpoint_count = clampi(checkpoint_count - 2, 1, 3)

	var last_gap := 5.0
	for i in range(segments):
		z -= last_gap
		var size := Vector3(6.0, 1.0, 5.0)
		# Introduce vertical variety: later segments higher.
		var y := 0.0
		if i > 0:
			y = rng.randf_range(-1.0, 2.0) * (0.6 + float(world) * 0.2)
		var pos := Vector3(rng.randf_range(-2.0, 2.0), y, z)
		# Every 3rd segment gets a cooperative obstacle.
		var use_obstacle := (i % 3 == 2) and i < segments - 1
		if use_obstacle:
			var obstacle_type: String = modules[(int(i / 3) + world) % modules.size()]
			if obstacle_type == "finish":
				obstacle_type = "pressure_plate"
			var o_pos := Vector3(pos.x, pos.y + 1.0, pos.z - 2.0)
			obstacles.append({"type": obstacle_type, "pos": o_pos, "params": _obstacle_params(obstacle_type, rng)})
			# Companion pressure plate / gate for the partner.
			if obstacle_type == "pressure_plate":
				obstacles.append({"type": "pressure_plate", "pos": Vector3(pos.x + 3.0, pos.y + 1.0, pos.z - 2.0), "params": {}})
				obstacles.append({"type": "gate", "pos": Vector3(pos.x, pos.y + 2.0, pos.z - 4.0), "params": {}})
		platforms.append({"pos": pos, "size": size})
		# Coins along the path.
		coins.append({"pos": Vector3(pos.x, pos.y + 1.5, pos.z)})
		# Checkpoints spread along the route.
		var cp_index := checkpoints.size()
		if cp_index < checkpoint_count and i > 0 and i < segments - 1:
			checkpoints.append({"pos": Vector3(pos.x, pos.y + 1.0, pos.z)})
		# Gaps widen with difficulty.
		last_gap = 4.5 + float(world) * 0.5 + rng.randf_range(0.0, 1.5)

	# A mid-level moving platform to guarantee a cooperative traversal moment.
	obstacles.append({"type": "moving_platform_h", "pos": Vector3(0.0, 1.5, z * 0.5),
		"params": {"range": 4.0, "speed": 1.2}})
	# Final shared moving platform before the finish.
	obstacles.append({"type": "moving_platform_v", "pos": Vector3(0.0, 1.0, finish_pos.z + 4.0),
		"params": {"range": 3.0, "speed": 1.0}})

	return {
		"level_id": level_id,
		"world": world,
		"theme": meta["theme"],
		"spawns": [spawn_a, spawn_b],
		"platforms": platforms,
		"obstacles": obstacles,
		"checkpoints": checkpoints,
		"coins": coins,
		"finish": finish_pos,
	}

func _obstacle_params(type: String, rng: _SeededRNG) -> Dictionary:
	match type:
		"moving_platform_h":
			return {"range": rng.randf_range(3.0, 6.0), "speed": rng.randf_range(0.8, 1.8)}
		"moving_platform_v":
			return {"range": rng.randf_range(2.5, 4.5), "speed": rng.randf_range(0.7, 1.5)}
		"rotating_platform":
			return {"radius": rng.randf_range(2.0, 4.0), "speed": rng.randf_range(0.3, 0.8)}
		"vanishing_tile":
			return {"delay": rng.randf_range(1.5, 3.0)}
		"conveyor":
			return {"speed": rng.randf_range(1.0, 2.5)}
		"sliding_platform":
			return {"range": rng.randf_range(3.0, 6.0), "speed": rng.randf_range(1.0, 2.0)}
		"elevator":
			return {"range": rng.randf_range(3.0, 5.0), "speed": rng.randf_range(1.0, 1.8)}
		"balance_platform":
			return {"tilt_gain": rng.randf_range(0.6, 1.2)}
		"orbit_platform":
			return {"radius": rng.randf_range(3.0, 5.0), "speed": rng.randf_range(0.4, 1.0)}
		"magnet_platform":
			return {"range": rng.randf_range(2.0, 4.0), "speed": rng.randf_range(1.0, 2.0)}
		"gravity_zone":
			return {"gravity_scale": rng.randf_range(0.4, 0.7)}
		"jump_pad":
			return {"force": rng.randf_range(8.0, 12.0)}
		_:
			return {}

## ---- Progression (persisted in SaveManager "progression" section) ----

func _progression() -> Dictionary:
	return SaveManager.get_section("progression")

## Level 1 is always unlocked; each completed level unlocks the next.
func is_unlocked(level_id: int) -> bool:
	if level_id <= 1:
		return true
	var prog := _progression()
	return bool(prog.get("completed_%d" % level_id, false)) or bool(prog.get("completed_%d" % (level_id - 1), false))

func is_completed(level_id: int) -> bool:
	return bool(_progression().get("completed_%d" % level_id, false))

func get_stars(level_id: int) -> int:
	return int(_progression().get("stars_%d" % level_id, 0))

func get_best_time(level_id: int) -> float:
	return float(_progression().get("best_%d" % level_id, -1.0))

func get_total_coins() -> int:
	return int(_progression().get("coins", 0))

func set_player_name(name: String) -> void:
	SaveManager.get_section("profile")["player_name"] = name

func get_player_name() -> String:
	return String(SaveManager.get_section("profile").get("player_name", "Brother"))

## Load the character definition by id from the bundled JSON.
func get_character(char_id: int) -> Dictionary:
	var f := FileAccess.open("res://resources/character_data/characters.json", FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return {}
	for c in data:
		if int(c["id"]) == char_id:
			return c
	return {}

## The currently selected character for this device (local save).
func get_selected_character() -> Dictionary:
	var id := int(SaveManager.get_section("profile").get("character_id", 0))
	return get_character(id)

## Record a level completion; returns the awarded coin count.
func record_completion(level_id: int, stars: int, time: float, coins: int) -> Dictionary:
	var prog := _progression()
	prog["completed_%d" % level_id] = true
	var prev_stars := int(prog.get("stars_%d" % level_id, 0))
	if stars > prev_stars:
		prog["stars_%d" % level_id] = stars
	var prev_time := float(prog.get("best_%d" % level_id, -1.0))
	if time > 0 and (prev_time < 0.0 or time < prev_time):
		prog["best_%d" % level_id] = time
	var total_coins := int(prog.get("coins", 0))
	prog["coins"] = total_coins + coins
	# Unlock the next level.
	if level_id < TOTAL_LEVELS:
		prog["completed_%d" % (level_id + 1)] = true
	_update_achievements(prog)
	SaveManager.set_section("progression", prog)
	return {"coins": coins, "unlocked_next": level_id < TOTAL_LEVELS, "stars": stars}

## ---- Achievements ----

const ACHIEVEMENTS := [
	"first_connection", "perfect_teamwork", "sky_masters", "lava_legends",
	"frozen_brothers", "factory_champions", "cosmic_explorers", "unbreakable_team",
	"all_45_completed",
]

func unlock_achievement(id: String) -> void:
	var prog := _progression()
	if prog.get("achievement_%s" % id, false):
		return
	prog["achievement_%s" % id] = true
	SaveManager.set_section("progression", prog)

func get_achievements() -> Dictionary:
	return _progression().get("achievements", {})

func _update_achievements(prog: Dictionary) -> void:
	if prog.get("completed_1", false):
		prog["achievement_first_connection"] = true
	var completed_count := 0
	for i in range(1, TOTAL_LEVELS + 1):
		if prog.get("completed_%d" % i, false):
			completed_count += 1
	if completed_count >= TOTAL_LEVELS:
		prog["achievement_all_45_completed"] = true
	for w in range(WORLD_COUNT):
		var all_done := true
		for i in range(1, LEVELS_PER_WORLD + 1):
			var lid := w * LEVELS_PER_WORLD + i
			if not prog.get("completed_%d" % lid, false):
				all_done = false
				break
		match w:
			0:
				if all_done:
					prog["achievement_sky_masters"] = true
			1:
				if all_done:
					prog["achievement_lava_legends"] = true
			2:
				if all_done:
					prog["achievement_frozen_brothers"] = true
			3:
				if all_done:
					prog["achievement_factory_champions"] = true
			4:
				if all_done:
					prog["achievement_cosmic_explorers"] = true
		# Unbreakable team: complete a level with zero checkpoint resets.
	if prog.get("perfect_teamwork_flag", false):
		prog["achievement_perfect_teamwork"] = true
		prog["perfect_teamwork_flag"] = false
	SaveManager.set_section("progression", prog)

## Compute the three-star rating from time, resets and cooperative objectives.
func compute_stars(level_id: int, time: float, resets: int, objectives_done: int, objectives_total: int) -> int:
	var stars := 0
	var best := get_best_time(level_id)
	var meta := get_level_meta(level_id)
	# Base: completion.
	stars = 1
	# Time: beat or match best time (or a par time for first completion).
	var par := 120.0 + float(meta["world"]) * 20.0 + float(meta["index"]) * 8.0
	if best < 0.0:
		if time <= par:
			stars += 1
	else:
		if time <= best * 1.05:
			stars += 1
	# Cooperative objectives + no resets.
	if resets == 0 and objectives_total > 0 and objectives_done >= ceili(objectives_total * 0.75):
		stars += 1
	return clampi(stars, 1, 3)

## Build a level scene via the LevelBuilder.
func build_level(level_id: int, world: int, mode: int) -> Node3D:
	var builder := LevelBuilder.new()
	return builder.build(level_id, world, mode, generate_blueprint(level_id, mode))

## Minimal deterministic RNG (xorshift32) so blueprints are reproducible.
class _SeededRNG:
	var _state: int
	func _init(seed: int) -> void:
		_state = (seed | 0) if (seed | 0) != 0 else 1
	func randf() -> float:
		var x := _state
		x ^= x << 13
		x ^= x >> 17
		x ^= x << 5
		_state = x
		return float((x & 0x7FFFFFFF) % 100000) / 100000.0
	func randf_range(from: float, to: float) -> float:
		return from + randf() * (to - from)
