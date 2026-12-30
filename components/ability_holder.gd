class_name AbilityHolder
extends Node
## Decides when movement abilities may start, and keeps their cooldowns.
## The moves themselves are movement states in player/states.
## The signals are for effects and sound only.

signal dashed
signal grapple_fired
signal grapple_missed

const SWORD_STATES: Array[int] = [
	MovementMotor.StateId.DASH, MovementMotor.StateId.WALL_RUN, MovementMotor.StateId.GRAPPLE]
const ENEMY_MASK: int = 2

@export var sword_tuning: SwordMovementTuning

var data: AbilityData = AbilityData.new()

var _body: CharacterBody3D
var _motor: MovementMotor
var _weapons: WeaponHolder


func setup(body: CharacterBody3D, motor: MovementMotor, weapons: WeaponHolder) -> void:
	_body = body
	_motor = motor
	_weapons = weapons
	motor.abilities = self


func reset() -> void:
	data = AbilityData.new()


## Runs before movement each tick.
func simulate(command: InputCommand) -> void:
	data.dash_cooldown_ticks = maxi(0, data.dash_cooldown_ticks - 1)
	data.grapple_cooldown_ticks = maxi(0, data.grapple_cooldown_ticks - 1)
	if _motor.data.grounded:
		data.wall_normal = Vector3.ZERO  # Touching the ground makes every wall fresh.
	if not has_sword_moves():
		if _motor.data.state in SWORD_STATES:
			_motor.change_state(MovementMotor.StateId.AIR, command)
		return
	if _motor.data.state == MovementMotor.StateId.MANTLE:
		return
	var pressed := command.buttons & ~_motor.data.previous_buttons
	if pressed & InputCommand.Action.GRAPPLE:
		_press_grapple(command)
	elif pressed & InputCommand.Action.DASH and can_dash():
		data.dash_cooldown_ticks = Ticks.from_seconds(sword_tuning.dash_cooldown)
		_motor.change_state(MovementMotor.StateId.DASH, command)
		dashed.emit()


## Sword in hand and ready.
func has_sword_moves() -> bool:
	return _weapons.data.kit == WeaponHolder.Kit.SWORD and _weapons.data.swap_ticks == 0


func can_dash() -> bool:
	return data.dash_cooldown_ticks == 0 and not _weapons.data.blocking


## What the grapple would grab: {} for nothing, otherwise "point" and "enemy",
## where enemy is an instance id or 0 for a surface.
func find_grapple_target(yaw: float, pitch: float) -> Dictionary:
	var eye := _motor.eye_position()
	var direction := Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD
	var space := _body.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
			eye, eye + direction * sword_tuning.grapple_range, Hitscan.HIT_MASK, [_body.get_rid()])
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and _is_enemy(hit.collider as Node):
		return {"point": hit.position, "enemy": (hit.collider as Object).get_instance_id()}

	# A near miss still catches an enemy, as long as nothing is in the way.
	var free_distance := sword_tuning.grapple_range
	if not hit.is_empty():
		free_distance = eye.distance_to(hit.position as Vector3)
	var ball := SphereShape3D.new()
	ball.radius = sword_tuning.grapple_enemy_assist
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = ball
	sweep.transform = Transform3D(Basis.IDENTITY, eye)
	sweep.motion = direction * free_distance
	sweep.collision_mask = ENEMY_MASK
	sweep.exclude = [_body.get_rid()]
	var fractions := space.cast_motion(sweep)
	if fractions[1] < 1.0:
		sweep.transform.origin = eye + sweep.motion * fractions[1]
		sweep.motion = Vector3.ZERO
		sweep.margin = 0.05
		for overlap: Dictionary in space.intersect_shape(sweep, 4):
			var enemy := overlap.collider as Node3D
			var middle := enemy.global_position + Vector3.UP * 0.9
			var sight := PhysicsRayQueryParameters3D.create(eye, middle, MovementMotor.WORLD_MASK)
			if _is_enemy(enemy) and space.intersect_ray(sight).is_empty():
				return {"point": middle, "enemy": enemy.get_instance_id()}
	if hit.is_empty():
		return {}
	return {"point": hit.position, "enemy": 0}


func _press_grapple(command: InputCommand) -> void:
	if _motor.data.state == MovementMotor.StateId.GRAPPLE:
		GrappleState.release(_motor)
		_motor.change_state(MovementMotor.StateId.AIR, command)
		return
	if data.grapple_cooldown_ticks > 0:
		return
	var target := find_grapple_target(command.yaw, command.pitch)
	if target.is_empty():
		grapple_missed.emit()
		return
	data.grapple_point = target.point
	data.grapple_enemy = target.enemy
	data.grapple_cooldown_ticks = Ticks.from_seconds(sword_tuning.grapple_cooldown)
	_motor.change_state(MovementMotor.StateId.GRAPPLE, command)
	grapple_fired.emit()


static func _is_enemy(node: Node) -> bool:
	var health := HealthComponent.of(node)
	return health != null and health.is_alive()
