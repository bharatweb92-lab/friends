class_name Elevator
extends MovingPlatform
## Cooperative elevator: only travels when both players are present (standing
## on it or within a small activation radius). Encourages the pair to board
## together. Inherits vertical travel from MovingPlatform.

var _active: bool = false
var _activation_radius: float = 3.0
var _sensor: Area3D

func _ready() -> void:
	super._ready()
	mode = MovingPlatform.Mode.VERTICAL
	_sensor = Area3D.new()
	var shape := SphereShape3D.new()
	shape.radius = _activation_radius
	var cs1 := CollisionShape3D.new()
	cs1.shape = shape
	_sensor.add_child(cs1)
	_sensor.body_entered.connect(_on_player_enter)
	_sensor.body_exited.connect(_on_player_exit)
	add_child(_sensor)

func _on_player_enter(body: Node) -> void:
	if body.is_in_group("player"):
		_active = true

func _on_player_exit(body: Node) -> void:
	if body.is_in_group("player"):
		_active = false

func _physics_process(delta: float) -> void:
	if not _active:
		# Hold position when nobody is on board.
		velocity = Vector3.ZERO
		return
	super._physics_process(delta)
