class_name WeaponMotion
extends RefCounted
## How a held weapon moves along with the body: walking, turning, crouching,
## landing, climbing and dashing. Only for the eyes, never for the aim.

## Add these to the weapon's place and angles, in camera space.
var offset: Vector3 = Vector3.ZERO
var turn: Vector3 = Vector3.ZERO
## 0 to 1, eased.
var crouch: float = 0.0
var slide: float = 0.0
## Set from ClimbMotion.
var climb: float = 0.0
var dash: float = 0.0
var hover: float = 0.0
## Which side the wall is on during a wall run: 1 is right, -1 left. Eased.
var wall: float = 0.0
## Moves only the Avatar has. Eased, from 0 to 1.
var sprint: float = 0.0
var glide: float = 0.0
var pound: float = 0.0
var wall_climb: float = 0.0
## Crouched for a charged jump, more as it fills.
var tense: float = 0.0
## Where the feet are in their steps, in radians.
var stride: float = 0.0
## 1 right after a blink, when the weapon lags behind for a moment.
var blink: float = 0.0
## Goes below zero after a landing and springs back.
var dip: float = 0.0

var _dip_speed: float = 0.0
var _walking: float = 0.0
var _sway: Vector2 = Vector2.ZERO
var _last_look: Vector2 = Vector2.INF
var _last_fall: float = 0.0
var _was_grounded: bool = true
## Which way the dash goes, seen from the camera.
var _dash_way: Vector3 = Vector3.ZERO
var _time: float = 0.0


func update(player: Player, tuning: ViewTuning, delta: float) -> void:
	var move := player.motor.data
	var state := move.state
	_time += delta
	var speed := MovementMotor.flatten(move.velocity).length()
	var low := inverse_lerp(player.motor.tuning.stand_height, player.motor.tuning.crouch_height, move.body_height)
	crouch = _ease(crouch, clampf(low, 0.0, 1.0), 13.0, delta)
	slide = _ease(slide, 1.0 if state == MovementMotor.StateId.SLIDE else 0.0, 11.0, delta)
	var dashing := state == MovementMotor.StateId.DASH
	if dashing:
		_dash_way = Basis(Vector3.UP, -player.input.yaw) * player.abilities.data.dash_direction
	dash = _ease(dash, 1.0 if dashing else 0.0, 24.0 if dashing else 8.0, delta)

	hover = _ease(hover, 1.0 if state == MovementMotor.StateId.HOVER else 0.0, 10.0, delta)
	var wall_side := 0.0
	if state == MovementMotor.StateId.WALL_RUN:
		wall_side = -signf((Basis(Vector3.UP, -player.input.yaw) * player.abilities.data.wall_normal).x)
	wall = _ease(wall, wall_side, 11.0, delta)
	blink = _ease(blink, 0.0, 9.0, delta)

	_follow_free_moves(player, speed, delta)

	# Steps, longer the faster you run.
	var on_foot := state == MovementMotor.StateId.GROUND or state == MovementMotor.StateId.WALL_RUN \
			or state == MovementMotor.StateId.WALL_CLIMB
	if state == MovementMotor.StateId.WALL_CLIMB:
		speed = absf(move.velocity.y)
	_walking = _ease(_walking, clampf(speed / player.motor.tuning.run_speed, 0.0, 1.2) if on_foot else 0.0, 9.0, delta)
	stride += delta * (lerpf(7.0, 11.0, clampf(speed / player.motor.tuning.run_speed, 0.0, 1.0)) + 3.5 * sprint)
	var bob := _walking * tuning.weapon_bob * (1.0 - 0.4 * crouch)

	# The weapon trails a little behind a turn.
	var look := Vector2(player.input.yaw, player.input.pitch)
	if _last_look.is_finite() and delta > 0.0:
		var rate := Vector2(angle_difference(_last_look.x, look.x), look.y - _last_look.y) / delta
		_sway = _sway.lerp((rate * 0.012).limit_length(0.07) * tuning.weapon_sway, 1.0 - exp(-12.0 * delta))
	_last_look = look

	if move.grounded and not _was_grounded:
		_dip_speed -= clampf(-_last_fall * 0.055, 0.0, 0.8)
	_was_grounded = move.grounded
	if not move.grounded:
		_last_fall = move.velocity.y
	var step := minf(delta, 1.0 / 60.0)
	_dip_speed += (-220.0 * dip - 20.0 * _dip_speed) * step
	dip += _dip_speed * step

	var breath := sin(_time * 1.6) * 0.0018
	offset = Vector3(
			cos(stride) * 0.008 * bob + 0.07 * climb - 0.025 * crouch - 0.03 * slide - 0.055 * _dash_way.x * dash,
			-absf(sin(stride)) * 0.010 * bob + breath + dip - 0.012 * crouch - 0.25 * climb - 0.025 * dash,
			0.02 * crouch + 0.10 * climb - 0.06 * _dash_way.z * dash)
	# The jet pack holds you up: the weapon floats and shakes a little.
	var shake := Vector3(sin(_time * 61.0), sin(_time * 47.0 + 1.0), 0.0) * 0.0011
	offset += hover * (shake + Vector3(-0.006, 0.014 + 0.007 * sin(_time * 3.1), 0.012))
	# Away from the wall, so nothing scrapes along it.
	offset += Vector3(-0.030 * wall, 0.012 * absf(wall), 0.0)
	offset += Vector3(0.0, -0.025, -0.07) * blink
	# Lowered across the body, swinging from side to side.
	offset += sprint * Vector3(-0.045 + 0.022 * cos(stride), -0.045 - 0.014 * absf(sin(stride)), 0.03)
	offset += glide * Vector3(-0.02, -0.055 + 0.005 * sin(_time * 2.3), 0.07)
	offset += pound * Vector3(-0.03, 0.075, 0.05)
	offset += wall_climb * Vector3(0.02 * cos(stride), -0.05 + 0.02 * sin(stride), 0.06)
	offset += tense * (Vector3(0.0, -0.022, 0.03) + Vector3(sin(_time * 53.0), sin(_time * 41.0), 0.0) * 0.0012)
	turn = Vector3(
			-_sway.y - deg_to_rad(34.0) * climb + dip * 0.9 + deg_to_rad(3.0) * hover + deg_to_rad(6.0) * blink,
			-_sway.x - deg_to_rad(16.0) * climb + deg_to_rad(4.0) * _dash_way.x * dash,
			cos(stride) * 0.010 * bob + deg_to_rad(6.0) * crouch + deg_to_rad(7.0) * slide - deg_to_rad(20.0) * climb
					+ deg_to_rad(11.0) * wall - deg_to_rad(5.0) * blink
					- _sway.x * 0.8 - deg_to_rad(9.0) * _dash_way.x * dash)
	turn += sprint * Vector3(deg_to_rad(-13.0), deg_to_rad(24.0 + 4.0 * cos(stride)), deg_to_rad(10.0 + 3.0 * cos(stride)))
	turn += glide * Vector3(deg_to_rad(-8.0), deg_to_rad(14.0), deg_to_rad(20.0))
	turn += pound * Vector3(deg_to_rad(22.0), deg_to_rad(10.0), deg_to_rad(14.0))
	turn += wall_climb * Vector3(deg_to_rad(24.0), 0.0, deg_to_rad(8.0 + 5.0 * cos(stride)))
	turn += tense * Vector3(deg_to_rad(5.0), 0.0, deg_to_rad(4.0))


## The view and the weapon drop for a moment, like after a landing.
func bump(strength: float) -> void:
	_dip_speed -= strength


func _follow_free_moves(player: Player, speed: float, delta: float) -> void:
	var state := player.motor.data.state
	var ability := player.abilities.data
	var sprinting := is_sprinting(player, speed)
	# The weapon comes up quicker than it goes down.
	sprint = _ease(sprint, 1.0 if sprinting else 0.0, 8.0 if sprinting else 18.0, delta)
	glide = _ease(glide, 1.0 if state == MovementMotor.StateId.GLIDE and not _in_use(player) else 0.0, 8.0, delta)
	var pounding := state == MovementMotor.StateId.POUND
	pound = _ease(pound, 1.0 if pounding else 0.0, 16.0 if pounding else 24.0, delta)
	wall_climb = _ease(wall_climb, 1.0 if state == MovementMotor.StateId.WALL_CLIMB else 0.0, 13.0, delta)
	var charged := 0.0
	if ability.charge_ticks > 0:
		charged = clampf(ability.charge_ticks * Ticks.DELTA / maxf(player.abilities.avatar_tuning.charge_jump_time, 0.01), 0.0, 1.0)
	tense = _ease(tense, charged, 14.0, delta)


## Running clearly faster than a normal run by foot, with the weapon not in use.
static func is_sprinting(player: Player, speed: float) -> bool:
	var mobility := player.abilities.mobility
	if not (mobility.free_moves and (mobility.sprint or mobility.always_sprint)):
		return false
	var tuning := player.motor.tuning
	return (player.motor.data.state == MovementMotor.StateId.GROUND
			and player.motor.data.body_height > tuning.stand_height - 0.05
			and speed > tuning.run_speed * player.abilities.speed_boost() * 1.12 and not _in_use(player))


## Aiming, or a moment ago fired, swung, blocked or drawn.
static func _in_use(player: Player) -> bool:
	var weapon := player.weapons.data
	return (weapon.aim > 0.0 or weapon.blocking or weapon.swing_tick > 0 or weapon.draw_ticks > 0 or weapon.reload_ticks > 0
			or player.abilities.data.inject_ticks > 0 or player.abilities.data.harpoon != AbilityData.Harpoon.STOWED
			or player.weapons.holds_gun() and weapon.total_shots > 0 and weapon.ticks_since_shot < Ticks.from_seconds(0.4))


static func _ease(from: float, to: float, speed: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-speed * delta))
