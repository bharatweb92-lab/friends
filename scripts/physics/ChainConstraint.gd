class_name ChainConstraint
extends Node
## Authoritative, lightweight chain constraint.
##
## Instead of dozens of rigid-body links (CPU-heavy, unstable, hard to sync),
## this solves a single distance constraint between the two brothers with a
## bounded number of iterations per physics tick. It enforces the max chain
## length, applies balanced pulling forces, smooths slack/tension, limits
## correction velocity to prevent oscillation and teleporting through platforms,
## guards against invalid numeric states, and provides a cooperative recovery
## mechanic when one brother falls. Runs authoritatively on the host only.

signal tension_changed(tension: float)

# Tunables (overridable via configure(); defaults are conservative for 2 GB).
var max_length: float = 3.0
var pull_strength: float = 1.0
var tension_softness: float = 0.5
var max_correction_speed: float = 14.0     # m/s cap on correction to avoid tunneling
var iterations: int = 4
var slack_ratio: float = 0.7                # below this fraction of max, chain is slack
var recovery_strength: float = 1.0          # extra pull when a brother is falling

var tension: float = 0.0
var _prev_tension: float = 0.0

func configure(new_max: float, new_pull: float, new_softness: float) -> void:
	max_length = maxf(new_max, 0.5)
	pull_strength = new_pull
	tension_softness = clampf(new_softness, 0.01, 2.0)

## Solve one physics tick. `a` and `b` are the two PlayerControllers.
## Returns the current tension (0..1) for the indicator.
func solve(a: Node, b: Node, dt: float) -> float:
	if not is_instance_valid(a) or not is_instance_valid(b):
		return tension
	var pa: Vector3 = a.global_position
	var pb: Vector3 = b.global_position
	# Guard against NaN/Inf from a broken physics step.
	if not is_finite(pa.x) or not is_finite(pa.y) or not is_finite(pa.z) or not is_finite(pb.x) or not is_finite(pb.y) or not is_finite(pb.z):
		return tension

	var delta: Vector3 = pb - pa
	var dist: float = delta.length()
	if dist < 1e-4:
		tension = 0.0
		return tension
	var dir: Vector3 = delta / dist

	# Tension: 0 while slack, rising to 1 at full stretch.
	var slack_threshold: float = max_length * slack_ratio
	if dist <= slack_threshold:
		tension = 0.0
	else:
		var t: float = (dist - slack_threshold) / max(max_length - slack_threshold, 1e-3)
		tension = clampf(t, 0.0, 1.0)

	# Apply the constraint over a bounded number of iterations for stability.
	var correction_budget: float = max_correction_speed * dt * pull_strength
	for it in iterations:
		if correction_budget <= 0.0:
			break
		var d: Vector3 = b.global_position - a.global_position
		var dl: float = d.length()
		if dl < 1e-4:
			break
		var dn: Vector3 = d / dl
		if dl <= max_length:
			break
		var overshoot: float = dl - max_length
		# Each brother is pulled halfway toward the other, capped by budget.
		var move: float = minf(overshoot * 0.5, correction_budget)
		_safe_move(a, -dn * move, dt)
		_safe_move(b, dn * move, dt)
		correction_budget -= move * 2.0

	# Cooperative recovery: if a brother is falling, add a gentle pull toward
	# the other so a teammate can haul them back up (capped, no teleport).
	_apply_recovery(a, b, dir, dist, dt)

	_prev_tension = tension
	return tension

## Move a player by `offset`, guarding against NaN and clamping to a sane max
## per-frame displacement so the chain can never teleport a brother through a
## platform.
func _safe_move(player: Node, offset: Vector3, dt: float) -> void:
	if not is_finite(offset.x) or not is_finite(offset.y) or not is_finite(offset.z):
		return
	var cap: Vector3 = Vector3(max_correction_speed, max_correction_speed, max_correction_speed) * dt
	var clamped: Vector3 = offset.clamp(-cap, cap)
	player.global_position += clamped

## When a brother is falling, pull them toward the other with a bounded force,
## giving the teammate a cooperative recovery tool. Respects the correction cap.
func _apply_recovery(a: Node, b: Node, dir: Vector3, dist: float, dt: float) -> void:
	var a_falling := _is_falling(a)
	var b_falling := _is_falling(b)
	if not a_falling and not b_falling:
		return
	# Pull the falling brother toward the standing one.
	var pull_force: float = recovery_strength * 6.0 * dt
	pull_force = minf(pull_force, max_correction_speed * dt)
	if a_falling:
		_safe_move(a, dir * pull_force, dt)
	if b_falling:
		_safe_move(b, -dir * pull_force, dt)

func _is_falling(player: Node) -> bool:
	if not is_instance_valid(player) or not player.has_method("is_falling"):
		return false
	return bool(player.is_falling())

## Tension indicator color band.
func tension_color() -> Color:
	if tension < 0.34:
		return Color(0.3, 0.9, 0.35)      # green - relaxed
	if tension < 0.67:
		return Color(1.0, 0.85, 0.25)     # yellow - moderate
	return Color(0.95, 0.25, 0.25)       # red - maximum

## Whether the chain is fully stretched (for the optional vibration).
func is_max_tension() -> bool:
	return tension >= 0.92
