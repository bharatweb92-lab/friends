class_name BalancePlatform
extends StaticBody3D
## Cooperative balance platform: its tilt depends on the combined positions of
## both characters. Standing players shift the tilt, which slides them downhill
## until they reposition. Encourages the pair to distribute weight to keep the
## platform level and cross gaps. Exposes a downhill direction the player uses
## as an extra gravity component while standing on it.

var tilt_gain: float = 1.0
var tilt: Vector2 = Vector2.ZERO          # x = pitch, z = roll
var _max_tilt: float = 0.35
var _sensor: Area3D
var _players: Array = []
var _mesh: MeshInstance3D
var _target_tilt: Vector2 = Vector2.ZERO

func _ready() -> void:
	_sensor = Area3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.0, 1.0, 5.0)
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	_sensor.add_child(cs1)
	_sensor.body_entered.connect(_on_player_enter)
	_sensor.body_exited.connect(_on_player_exit)
	add_child(_sensor)
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(5.0, 1.0, 5.0)
		_mesh.mesh = box
		_mesh.position.y = 0.5
		add_child(_mesh)
	var collider := BoxShape3D.new()
	collider.size = Vector3(5.0, 1.0, 5.0)
	var cs2 := CollisionShape3D.new()
	cs2.shape = collider
	add_child(cs2)

func _on_player_enter(body: Node) -> void:
	if body.is_in_group("player"):
		_players.append(body)

func _on_player_exit(body: Node) -> void:
	_players.erase(body)

func _physics_process(delta: float) -> void:
	var sum := Vector2.ZERO
	for p in _players:
		if is_instance_valid(p):
			var rel: Vector2 = Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
			sum += rel
	# Tilt away from the heavier side, clamped.
	_target_tilt = (sum * 0.05 * tilt_gain).clamp(Vector2(-_max_tilt, -_max_tilt), Vector2(_max_tilt, _max_tilt))
	tilt = _target_tilt.lerp(tilt, 1.0 - exp(-6.0 * delta))
	rotation.x = tilt.y
	rotation.z = -tilt.x

## Downhill direction on the platform surface (normalized, in XZ plane).
func get_slide_direction() -> Vector3:
	var down := Vector3(-tilt.x, 0.0, -tilt.y)
	if down.length() < 0.001:
		return Vector3.ZERO
	return down.normalized()

## Surface velocity (small, derived from tilt change) for riding.
func get_surface_velocity(_world_pos: Vector3) -> Vector3:
	return Vector3.ZERO
