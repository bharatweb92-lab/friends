class_name LevelBuilder
extends Node
## Assembles a complete, playable level scene from a blueprint produced by
## LevelManager. Instantiates reusable obstacle modules, builds platforms and
## collision, configures the world environment/lighting, and spawns the
## authoritative gameplay controller (chain physics + network snapshots).
## Only the active level is built; nothing is loaded ahead of time.

var _blueprint: Dictionary
var _world: int
var _level_id: int
var _mode: int
var _switch_system: SwitchSystem

func build(level_id: int, world: int, mode: int, blueprint: Dictionary) -> Node3D:
	_level_id = level_id
	_world = world
	_mode = mode
	_blueprint = blueprint
	var root := Node3D.new()
	root.name = "Level_%d" % level_id
	_build_environment(root)
	_build_platforms(root)
	_build_obstacles(root)
	_build_checkpoints(root)
	_build_coins(root)
	_build_finish(root)
	_build_decorations(root)
	# Authoritative gameplay controller (host) + remote transform sync.
	var controller := GameplayController.new()
	controller.setup(root, _blueprint, _world, _level_id, _mode)
	root.add_child(controller)
	GameManager.set_host_controller(controller)
	return root

## ---- Environment ----

func _build_environment(root: Node3D) -> void:
	var theme: Dictionary = _blueprint["theme"]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = theme["sky_bottom"]
	# Add a large sky dome with a textured sky for visual depth.
	_build_sky_dome(root, theme)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = theme["fog"]
	env.fog_light_energy = 0.6
	env.fog_density = 0.012
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	# Lighting: one directional light. Ambient light is provided by the
	# WorldEnvironment (Environment.ambient_light_*), set above.
	var dir := DirectionalLight3D.new()
	dir.light_energy = 0.9
	dir.rotation = Vector3(deg_to_rad(-50.0), deg_to_rad(30.0), 0.0)
	root.add_child(dir)
	# Camera (set as current).
	var cam := Camera3D.new()
	cam.current = true
	root.add_child(cam)
	root.add_child(CameraRig.new_rig(cam))

## ---- Platforms ----

func _build_platforms(root: Node3D) -> void:
	var theme: Dictionary = _blueprint["theme"]
	for p in _blueprint["platforms"]:
		var body := StaticBody3D.new()
		body.position = p["pos"]
		var size: Vector3 = p["size"]
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mesh.mesh = box
		mesh.position.y = size.y * 0.5
		mesh.surface_override_material = _make_platform_material(theme)
		body.add_child(mesh)
		var shape := BoxShape3D.new()
		shape.size = size
		var cs1 := CollisionShape3D.new()
		cs1.shape = shape
		body.add_child(cs1)
		root.add_child(body)

## Build a shaded, textured material for platform blocks. Uses the world
## theme to pick the right texture (stone, grass, lava, ice, metal, wood).
func _make_platform_material(theme: Dictionary) -> BaseMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex_path := _platform_texture_path(theme)
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	var ground_color: Color = theme.get("ground", Color(0.5, 0.5, 0.5))
	mat.albedo_color = ground_color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_LAMBERT
	mat.roughness = 0.85
	return mat

## Map world theme to the correct platform texture path.
func _platform_texture_path(theme: Dictionary) -> String:
	var world: int = int(theme.get("ambient", 0))
	match world:
		0:
			return "res://assets/textures/grass.png"
		1:
			return "res://assets/textures/lava.png"
		2:
			return "res://assets/textures/ice.png"
		3:
			return "res://assets/textures/metal.png"
		4:
			return "res://assets/textures/stone.png"
	return "res://assets/textures/stone.png"

	return "res://assets/textures/stone.png"

## Map world theme to the correct sky texture path.
func _sky_texture_path(theme: Dictionary) -> String:
	var world: int = int(theme.get("ambient", 0))
	match world:
		0:
			return "res://assets/textures/sky_blue.png"
		1:
			return "res://assets/textures/sky_red.png"
		2:
			return "res://assets/textures/sky_blue.png"
		3:
			return "res://assets/textures/sky_purple.png"
		4:
			return "res://assets/textures/sky_stars.png"
	return "res://assets/textures/sky_blue.png"
	return "res://assets/textures/sky_blue.png"

## Build a large sky dome (sphere) with a themed sky texture for visual
## depth. Uses an unshaded material so the texture shows through cleanly.
func _build_sky_dome(root: Node3D, theme: Dictionary) -> void:
	var sky_path := _sky_texture_path(theme)
	if not ResourceLoader.exists(sky_path):
		return
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 200.0
	sphere.height = 200.0 * 2.0
	sphere.width_segments = 16
	sphere.height_segments = 12
	dome.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(sky_path)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_receive_shadows = true
	dome.surface_override_material = mat
	root.add_child(dome)
## Build a shaded, textured material for decorative pillars.
func _make_decoration_material(theme: Dictionary) -> BaseMaterial3D:
	var mat := StandardMaterial3D.new()
	var accent: Color = theme.get("accent", Color(0.7, 0.7, 0.7))
	mat.albedo_color = accent
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_LAMBERT
	mat.roughness = 0.7
	return mat

## ---- Obstacles ----

func _build_obstacles(root: Node3D) -> void:
	_switch_system = SwitchSystem.new()
	root.add_child(_switch_system)
	var group_counter := 0
	var plates: Dictionary = {}   # group_id -> Array[SwitchSystem.PressurePlate]
	for o in _blueprint["obstacles"]:
		var type: String = o["type"]
		var pos: Vector3 = o["pos"]
		var params: Dictionary = o["params"]
		match type:
			"pressure_plate":
				var plate := SwitchSystem.PressurePlate.new()
				plate.position = pos
				plate.group_id = group_counter
				root.add_child(plate)
				_switch_system.register_plate(plate)
				if not plates.has(group_counter):
					plates[group_counter] = []
				plates[group_counter].append(plate)
			"gate":
				var gate := SwitchSystem.Gate.new()
				gate.position = pos
				gate.group_id = group_counter
				root.add_child(gate)
				_switch_system.register_gate(gate)
				group_counter += 1
			"moving_platform_h":
				_make_moving(root, pos, MovingPlatform.Mode.HORIZONTAL, params, Vector3(1.0, 0.0, 0.0))
			"moving_platform_v":
				_make_moving(root, pos, MovingPlatform.Mode.VERTICAL, params, Vector3.UP)
			"sliding_platform":
				_make_moving(root, pos, MovingPlatform.Mode.SLIDE, params, Vector3(1.0, 0.0, 0.0))
			"magnet_platform":
				_make_moving(root, pos, MovingPlatform.Mode.MAGNET, params, Vector3(0.0, 0.0, 1.0))
			"elevator":
				var elev := Elevator.new()
				elev.position = pos
				elev.configure(MovingPlatform.Mode.VERTICAL, params.get("range", 4.0), params.get("speed", 1.2))
				elev.capture_start()
				root.add_child(elev)
			"rotating_platform":
				var rot := RotatingPlatform.new()
				rot.position = pos
				rot.configure(params.get("radius", 3.0), params.get("speed", 0.5))
				rot.capture_start()
				root.add_child(rot)
			"orbit_platform":
				var orb := RotatingPlatform.new()
				orb.position = pos
				orb.configure(params.get("radius", 4.0), params.get("speed", 0.7))
				orb.capture_start()
				root.add_child(orb)
			"vanishing_tile":
				var tile := VanishingTile.new()
				tile.position = pos
				tile.delay = params.get("delay", 2.0)
				root.add_child(tile)
			"conveyor":
				var conv := Conveyor.new()
				conv.position = pos
				conv.configure(params.get("speed", 1.5), Vector3(0.0, 0.0, -1.0))
				root.add_child(conv)
			"balance_platform":
				var bal := BalancePlatform.new()
				bal.position = pos
				bal.tilt_gain = params.get("tilt_gain", 1.0)
				root.add_child(bal)
			"gravity_zone":
				var gz := GravityZone.new()
				gz.position = pos
				gz.gravity_scale = params.get("gravity_scale", 0.5)
				root.add_child(gz)
			"jump_pad":
				var pad := JumpPad.new()
				pad.position = pos
				pad.force = params.get("force", 10.0)
				root.add_child(pad)
			_:
				pass

func _make_moving(root: Node3D, pos: Vector3, mode: int, params: Dictionary, axis: Vector3) -> void:
	var mp := MovingPlatform.new()
	mp.position = pos
	mp.configure(mode, params.get("range", 4.0), params.get("speed", 1.2))
	mp._axis = axis
	mp.capture_start()
	root.add_child(mp)

## ---- Checkpoints / coins / finish ----

func _build_checkpoints(root: Node3D) -> void:
	var cp_list: Array = _blueprint["checkpoints"]
	for i in cp_list.size():
		var cp := Checkpoint.new()
		cp.position = cp_list[i]["pos"]
		cp.set_index(i)
		root.add_child(cp)

func _build_coins(root: Node3D) -> void:
	for c in _blueprint["coins"]:
		var coin := Coin.new()
		coin.position = c["pos"]
		root.add_child(coin)

func _build_finish(root: Node3D) -> void:
	var finish := Finish.new()
	finish.position = _blueprint["finish"]
	root.add_child(finish)

## ---- Decorations (lightweight, world-themed) ----

func _build_decorations(root: Node3D) -> void:
	var theme: Dictionary = _blueprint["theme"]
	# A ring of simple decorative pillars/cones around the play area.
	var count := 14
	for i in count:
		var angle := (i / float(count)) * TAU
		var radius := 34.0
		var deco := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.radius = 1.2
		cone.top_radius = 0.0
		cone.height = 3.0
		deco.mesh = cone
		deco.position = Vector3(cos(angle) * radius, 1.5, sin(angle) * radius)
		deco.surface_override_material = _make_decoration_material(theme)
		root.add_child(deco)
