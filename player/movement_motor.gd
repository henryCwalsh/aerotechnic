class_name MovementMotor
extends RefCounted
## Runs one player's movement, one tick at a time. Holds the state machine and
## the shared tools states use: jumping, crouching, colliding, finding ground.
## Knows nothing about cameras, input devices or UI.

enum StateId { GROUND, AIR, SLIDE, MANTLE, DASH, WALL_RUN, GRAPPLE, HOVER, POUND, GLIDE, WALL_CLIMB }

const WORLD_MASK: int = 1
const PEOPLE_MASK: int = 2
## How fast you slip out of someone you stopped inside of, in m/s.
const PART_SPEED: float = 4.0
const COLLISION_MARGIN: float = 0.001
const MAX_BOUNCES: int = 5
const LANDING_PROBE: float = 0.05
## A ramp this close still counts as touched.
const RAMP_PROBE: float = 0.2

var tuning: MovementTuning
var data: MoveData = MoveData.new()
var abilities: AbilityHolder
## Wall hit during the latest move, or zero. Points away from the wall.
var touched_wall: Vector3 = Vector3.ZERO
var _touched_ramp: Vector3 = Vector3.ZERO
## Where the head is hit while leaning, away from its place when upright. The
## host moves it back in time together with the body.
var hit_lean: Vector3 = Vector3.ZERO
## Which way they faced then.
var hit_yaw: float = 0.0

var _body: CharacterBody3D
var _collider: CollisionShape3D
var _capsule: CapsuleShape3D
var _pressed: int = 0
var _wish: Vector3 = Vector3.ZERO
var _states: Dictionary[int, MovementState] = {
	StateId.GROUND: GroundState.new(),
	StateId.AIR: AirState.new(),
	StateId.SLIDE: SlideState.new(),
	StateId.MANTLE: MantleState.new(),
	StateId.DASH: DashState.new(),
	StateId.WALL_RUN: WallRunState.new(),
	StateId.GRAPPLE: GrappleState.new(),
	StateId.HOVER: HoverState.new(),
	StateId.POUND: PoundState.new(),
	StateId.GLIDE: GlideState.new(),
	StateId.WALL_CLIMB: WallClimbState.new(),
}


func _init(body: CharacterBody3D, collider: CollisionShape3D, movement_tuning: MovementTuning) -> void:
	_body = body
	_collider = collider
	tuning = movement_tuning
	_capsule = CapsuleShape3D.new()
	_collider.shape = _capsule
	data.position = body.global_position
	set_body_height(tuning.stand_height)


func simulate(command: InputCommand) -> void:
	_pressed = command.buttons & ~data.previous_buttons
	data.coyote_ticks = maxi(0, data.coyote_ticks - 1)
	data.jump_buffer_ticks = maxi(0, data.jump_buffer_ticks - 1)
	data.climb_buffer_ticks = maxi(0, data.climb_buffer_ticks - 1)
	data.slide_boost_cooldown_ticks = maxi(0, data.slide_boost_cooldown_ticks - 1)
	if was_pressed(InputCommand.Action.JUMP):
		data.jump_buffer_ticks = Ticks.from_seconds(tuning.jump_buffer_time) + 1
		data.climb_buffer_ticks = Ticks.from_seconds(tuning.mantle_buffer_time) + 1

	_time_bunny_hop()
	_wish = command.wish_direction()
	_go_through_people()

	touched_wall = Vector3.ZERO
	_touched_ramp = Vector3.ZERO
	var before := data.velocity
	var was_grounded := data.grounded
	var next := _states[data.state].tick(self, command)
	next = abilities.react(next, before, command)
	if data.grounded and not was_grounded and data.state not in [StateId.MANTLE, StateId.DASH]:
		_land(command)
	if next != data.state:
		change_state(next, command)
	_end_streaks()
	_follow_ramp()

	data.previous_buttons = command.buttons
	data.position = _body.global_position


## Stays on a ramp that bends away, and flings you up where it ends.
func _follow_ramp() -> void:
	var last := data.surf_normal
	data.surf_normal = Vector3.ZERO
	if data.grounded:
		data.surfed = false
	if data.velocity.y <= 0.0 or data.grounded:
		data.flung = false
	if data.state != StateId.AIR or data.grounded:
		data.on_curve = data.on_curve and data.grounded
		return
	if _touched_ramp != Vector3.ZERO:
		data.surf_normal = _touched_ramp
	elif last != Vector3.ZERO and _wish.dot(flatten(last).normalized()) < 0.3:
		var hit := _body.move_and_collide(-last * RAMP_PROBE, true, COLLISION_MARGIN)
		if hit and is_surfable(hit.get_normal()) and _is_bend(last, hit.get_normal()) and _is_face(hit.get_position(), hit.get_normal()):
			_body.global_position += hit.get_travel()
			data.surf_normal = hit.get_normal()
			data.on_curve = hit.get_collider() is LaunchRamp
			data.velocity = _bend(data.velocity, data.surf_normal)
		elif data.velocity.y > (tuning.fling_min_speed if data.on_curve else tuning.surf_pop_from) and not data.flung:
			data.flung = true
			var up := data.velocity.y * tuning.fling_boost
			if not data.on_curve:
				up += tuning.surf_pop * smoothstep(tuning.surf_pop_from, tuning.surf_pop_from + 2.5, data.velocity.y)
			data.velocity.y = maxf(data.velocity.y, minf(up, tuning.fling_speed_cap))
	if data.surf_normal != Vector3.ZERO:
		data.surfed = true
		data.coyote_ticks = 0
	else:
		data.on_curve = false


func change_state(next: int, command: InputCommand) -> void:
	data.state = next
	_states[next].enter(self, command)


## Puts the player back into a saved state.
func restore(saved: MoveData) -> void:
	data = saved.copy()
	_body.global_position = data.position
	set_body_height(data.body_height)
	hit_lean = lean_offset()
	hit_yaw = data.look_yaw


## Moves the body so that others can already hit it there within this tick. The
## physics engine would otherwise wait for its next step. Leaves the state alone.
func place_now(position: Vector3, height: float, lean: Vector3, yaw: float) -> void:
	hit_lean = lean
	hit_yaw = yaw
	var body := _body.get_rid()
	var space := _body.get_world_3d().space
	PhysicsServer3D.body_set_space(body, RID())
	_capsule.height = height
	_collider.position.y = height * 0.5
	_body.global_position = position
	_body.force_update_transform()
	_collider.force_update_transform()
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, _body.global_transform)
	PhysicsServer3D.body_set_space(body, space)


func teleport(position: Vector3) -> void:
	var fresh := MoveData.new()
	fresh.position = position
	fresh.body_height = tuning.stand_height
	restore(fresh)


func set_tuning(movement_tuning: MovementTuning) -> void:
	tuning = movement_tuning
	set_body_height(tuning.crouch_height if is_crouched() else tuning.stand_height)


func state_name() -> String:
	if data.state == StateId.GROUND and is_crouched():
		return "Crouch"
	return (StateId.find_key(data.state) as String).capitalize()


func was_pressed(button: InputCommand.Action) -> bool:
	return (_pressed & button) != 0


# --- Jump and crouch ---

## Starts a jump if one is buffered and allowed. True if it happened.
func try_jump() -> bool:
	if data.jump_buffer_ticks == 0:
		return false
	if not data.grounded and data.coyote_ticks == 0:
		return false
	data.velocity.y = maxf(data.velocity.y, 0.0) * tuning.ramp_jump_carry + tuning.jump_speed()
	if data.hop_window_ticks > 0:
		_bunny_hop()
	data.hop_window_ticks = 0
	data.hop_buffer_ticks = 0
	data.jump_buffer_ticks = 0
	data.climb_buffer_ticks = 0
	data.coyote_ticks = 0
	data.grounded = false
	return true


## Runs down both sides of the hop timing. Holding jump does nothing: only a
## new press in the air counts, and only while still in free flight.
func _time_bunny_hop() -> void:
	data.hop_window_ticks = maxi(0, data.hop_window_ticks - 1)
	data.hop_buffer_ticks = maxi(0, data.hop_buffer_ticks - 1)
	if data.state != StateId.AIR or not abilities.mobility.bunny_hop:
		data.hop_buffer_ticks = 0
	elif was_pressed(InputCommand.Action.JUMP):
		data.hop_buffer_ticks = Ticks.from_seconds(tuning.bunny_hop_early_time) + 1


func _land(command: InputCommand) -> void:
	if not abilities.mobility.bunny_hop:
		return
	data.landing_velocity = flatten(data.velocity)
	data.hop_window_ticks = Ticks.from_seconds(tuning.bunny_hop_late_time) + 1
	var by_itself := abilities.mobility.auto_hop and command.is_held(InputCommand.Action.JUMP)
	if data.hop_buffer_ticks > 0 or by_itself:
		data.jump_buffer_ticks = maxi(data.jump_buffer_ticks, 2)  # Jumps next tick.
		data.hop_window_ticks = maxi(data.hop_window_ticks, 2)


## Ends what only counts while one move follows another.
func _end_streaks() -> void:
	if data.state != StateId.SLIDE:
		abilities.data.power_sliding = false
	if data.state != StateId.GROUND:
		abilities.data.charge_ticks = 0
	if data.grounded and data.hop_window_ticks == 0:
		abilities.data.hop_chain = 0


## Part of a jump just after landing. Gives back what the ground slowed in the
## meantime, but only along the way you are going now, and adds the gain.
## Pulling back against it is braking, and just jumps.
func _bunny_hop() -> void:
	var flat := flatten(data.velocity)
	var heading := (flat if flat.length() > 0.5 else data.landing_velocity).normalized()
	var speed := maxf(flat.length(), data.landing_velocity.dot(heading))
	if speed < tuning.bunny_hop_min_speed or _wish.dot(heading) < -0.3:  # Or braking.
		return
	var gain := tuning.bunny_hop_gain
	if abilities.mobility.free_moves:
		var more := abilities.avatar_tuning
		gain += more.hop_chain_gain * mini(abilities.data.hop_chain, more.hop_chain_most)
		abilities.data.hop_chain += 1
		if _wish.length() > 0.1:
			heading = heading.rotated(Vector3.UP, heading.signed_angle_to(_wish, Vector3.UP) * more.hop_turn)
	speed = maxf(speed, minf(speed + gain, tuning.bunny_hop_speed_cap))
	data.velocity = heading * speed + Vector3.UP * data.velocity.y
	abilities.bunny_hopped.emit()


func is_crouched() -> bool:
	return _capsule.height < tuning.stand_height - 0.01


func update_crouch(wants_crouch: bool) -> void:
	if wants_crouch:
		set_body_height(tuning.crouch_height)
	elif is_crouched() and has_room(_body.global_position, tuning.stand_height):
		set_body_height(tuning.stand_height)


func set_body_height(height: float) -> void:
	data.body_height = height
	_capsule.radius = tuning.body_radius
	_capsule.height = height
	_collider.position.y = height * 0.5


## The height bullets hit right now, which the host may have moved back in time.
func body_height() -> float:
	return _capsule.height


func has_room(feet: Vector3, height: float) -> bool:
	var probe := CapsuleShape3D.new()
	# Slightly smaller, so touching the floor or a wall does not count as blocked.
	probe.radius = tuning.body_radius - 0.02
	probe.height = height - 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * height * 0.5)
	query.collision_mask = WORLD_MASK
	return _space().intersect_shape(query, 1).is_empty()


func eye_position() -> Vector3:
	return upright_eye_position() + lean_offset()


func upright_eye_position() -> Vector3:
	return _body.global_position + Vector3.UP * (data.body_height - tuning.eye_offset_from_top)


func lean_offset() -> Vector3:
	return lean_offset_at(data.lean, data.look_yaw)


func lean_offset_at(lean: float, yaw: float) -> Vector3:
	var share := eased_lean(lean)
	return Basis(Vector3.UP, yaw) * Vector3(share * tuning.lean_distance, -share * share * tuning.lean_drop, 0.0)


## Starts and stops gently.
static func eased_lean(lean: float) -> float:
	return signf(lean) * smoothstep(0.0, 1.0, absf(lean))


## The opposite of eased_lean.
static func lean_for(eased: float) -> float:
	return signf(eased) * (0.5 - sin(asin(1.0 - 2.0 * minf(1.0, absf(eased))) / 3.0))


## How much of the way a ball can go before it touches a wall, from 0 to 1.
func free_share(from: Vector3, way: Vector3, radius: float) -> float:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = way
	query.collision_mask = WORLD_MASK
	return _space().cast_motion(query)[0]


func can_slide() -> bool:
	return data.velocity.length() >= tuning.slide_min_start_speed


# --- Velocity ---

## Flat direction of travel, with the full speed along the slope.
func flat_velocity() -> Vector3:
	return flatten(data.velocity).normalized() * data.velocity.length()


static func flatten(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


## Bends a vector to follow a floor, keeping its length and flat heading.
static func follow_floor(vector: Vector3, normal: Vector3) -> Vector3:
	var flat := flatten(vector)
	if flat.length_squared() < 1e-8:
		return vector.slide(normal)
	flat.y = -(normal.x * flat.x + normal.z * flat.z) / normal.y
	return flat.normalized() * vector.length()


func is_walkable(normal: Vector3) -> bool:
	return normal.y >= cos(deg_to_rad(tuning.max_floor_angle_degrees))


## Too steep to stand on, but not a wall.
func is_surfable(normal: Vector3) -> bool:
	return not is_walkable(normal) and normal.y > cos(deg_to_rad(tuning.surf_max_angle_degrees))


# --- Collision ---

func body_position() -> Vector3:
	return _body.global_position


func set_body_position(position: Vector3) -> void:
	_body.global_position = position


## People are solid, except in a dash and while you are inside one. That holds
## for both of them, so nobody gets shoved or stuck.
func _go_through_people() -> void:
	var other := _person_inside()
	set_people_solid(data.state != StateId.DASH and other == null)
	if data.state == StateId.DASH or not abilities.data.passing:
		return
	if other == null:
		abilities.data.passing = false
		return
	# Whoever dashed slips out, to the side if a wall is in the way.
	var away := flatten(_body.global_position - other.global_position)
	away = away.normalized() if away.length() > 0.05 else abilities.data.dash_direction
	var side := away.cross(Vector3.UP)
	for way: Vector3 in [away, side, -side]:
		if not _body.test_move(_body.global_transform, way * 0.1):
			_body.move_and_collide(way * PART_SPEED * Ticks.DELTA, false, COLLISION_MARGIN)
			return


func set_people_solid(solid: bool) -> void:
	_body.collision_mask = _body.collision_mask | PEOPLE_MASK if solid else _body.collision_mask & ~PEOPLE_MASK


func _person_inside() -> Node3D:
	var probe := CapsuleShape3D.new()
	# Slightly smaller, so standing against somebody does not count.
	probe.radius = tuning.body_radius - 0.03
	probe.height = data.body_height - 0.06
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, _body.global_position + Vector3.UP * data.body_height * 0.5)
	query.collision_mask = PEOPLE_MASK
	query.exclude = [_body.get_rid()]
	var found := _space().intersect_shape(query, 1)
	return null if found.is_empty() else found[0].collider as Node3D


## Moves by the current velocity for one tick, sliding along whatever it hits.
func move_and_slide_along() -> void:
	var motion := data.velocity * Ticks.DELTA
	var walls: Array[Vector3] = []
	for i: int in MAX_BOUNCES:
		if motion.length_squared() < 1e-10:
			return
		var hit := _body.move_and_collide(motion, false, COLLISION_MARGIN)
		if hit == null:
			return
		var normal := hit.get_normal()
		var remainder := hit.get_remainder()
		if _rides_onto(hit, normal):
			_touched_ramp = normal if is_surfable(normal) else _touched_ramp
			data.on_curve = hit.get_collider() is LaunchRamp
			data.velocity = _bend(data.velocity, normal)
			motion = _bend(remainder, normal)
			continue
		if is_walkable(normal):
			var surface := _surface_normal(hit.get_position(), normal)
			if data.grounded:
				data.velocity = follow_floor(data.velocity, surface)
				motion = follow_floor(remainder, normal)
			else:
				data.velocity = _remove_into(data.velocity, surface)
				motion = _remove_into(remainder, normal)
			continue
		if data.grounded and normal.y > 0.0:
			# Too steep to walk: treat it as a plain wall so running never climbs it.
			normal = flatten(normal).normalized()
		walls.append(normal)
		var ramp := not data.grounded and is_surfable(normal) and _is_face(hit.get_position(), normal)
		if absf(normal.y) < 0.2 and not ramp and HealthComponent.of(hit.get_collider()) == null:
			touched_wall = flatten(normal).normalized()
		var speed := data.velocity.length()
		data.velocity = _clip(data.velocity, walls)
		if ramp:
			_touched_ramp = normal
			data.on_curve = hit.get_collider() is LaunchRamp
			data.velocity = _soften(data.velocity, speed)
		motion = _clip(remainder, walls)


## Whether this surface carries on from the ramp or curved floor you are on, so
## that you follow it without losing speed.
func _rides_onto(hit: KinematicCollision3D, normal: Vector3) -> bool:
	if data.state not in [StateId.AIR, StateId.GROUND, StateId.SLIDE]:
		return false
	if data.grounded:
		if (not is_surfable(normal) or data.velocity.length() < tuning.surf_enter_speed or not _is_bend(data.ground_normal, normal)
				or not _is_face(hit.get_position(), normal)):
			return false
		data.grounded = false
		return true
	var last := _touched_ramp if _touched_ramp != Vector3.ZERO else data.surf_normal
	if is_surfable(normal):
		return last != Vector3.ZERO and _is_bend(last, normal) and _is_face(hit.get_position(), normal)
	# Flying into the foot of a curved ramp.
	if is_walkable(normal) and hit.get_collider() is LaunchRamp and normal.y < 0.99:
		var speed := data.velocity.length()
		return data.velocity.slide(normal).length() > speed * 0.75 and data.velocity.y > -0.5 * speed and speed > tuning.surf_enter_speed
	return false


func _is_bend(from: Vector3, to: Vector3) -> bool:
	return from.angle_to(to) < deg_to_rad(tuning.surf_bend_degrees)


## Turns a vector along a surface and keeps its length.
static func _bend(vector: Vector3, normal: Vector3) -> Vector3:
	return vector.slide(normal).normalized() * vector.length()


## Gives back a part of the speed that a landing on a ramp took.
func _soften(velocity: Vector3, before: float) -> Vector3:
	var speed := velocity.length()
	return velocity.normalized() * lerpf(speed, before, tuning.surf_landing_keep) if speed > before * 0.4 else velocity


## Looks for floor below, sticks to it, and updates data.grounded.
func update_ground() -> bool:
	var was_grounded := data.grounded
	data.grounded = false
	var reach := tuning.ground_snap_distance if was_grounded else LANDING_PROBE
	var hit := _body.move_and_collide(Vector3.DOWN * reach, true, COLLISION_MARGIN, false, 4)
	if hit == null:
		return false
	for i: int in hit.get_collision_count():
		var contact := hit.get_normal(i)
		if not is_walkable(contact):
			continue
		var surface := _surface_normal(hit.get_position(i), contact)
		var leaving_speed := data.velocity.dot(surface)
		if was_grounded:
			if data.velocity.y > 0.0 and leaving_speed > tuning.ramp_launch_speed:
				return false
			data.velocity = follow_floor(data.velocity, surface)
		else:
			if leaving_speed > 0.1:
				return false
			data.velocity = _remove_into(data.velocity, surface)
		_body.global_position.y += minf(hit.get_travel().y, 0.0)
		data.grounded = true
		data.ground_normal = surface
		data.on_curve = hit.get_collider(i) is LaunchRamp
		return true
	return false


## Jumps straight through the air along the floor, through people but not walls.
## Returns the distance covered.
func blink(direction: Vector3, distance: float) -> float:
	set_people_solid(false)
	var start := _body.global_position
	var motion := direction * distance
	for i: int in MAX_BOUNCES:
		var hit := _body.move_and_collide(motion, false, COLLISION_MARGIN)
		if hit == null or not is_walkable(hit.get_normal()):
			break
		motion = follow_floor(hit.get_remainder(), hit.get_normal())
	return start.distance_to(_body.global_position)


## The normal of a flat, upright wall in this direction, or zero if there is none.
func find_wall(reach: Vector3) -> Vector3:
	var hit := _body.move_and_collide(reach, true, COLLISION_MARGIN)
	if hit == null or HealthComponent.of(hit.get_collider()):
		return Vector3.ZERO
	# The wall must be right beside the legs. Touching only the
	# corner at its end would give a slanted normal and fling you sideways.
	var legs := _body.global_position + Vector3.UP * 0.5
	var side := reach.normalized() * (tuning.body_radius + reach.length()) * 1.5
	var face := _ray(legs, legs + side)
	if face.is_empty() or absf((face.normal as Vector3).y) > 0.2:
		return Vector3.ZERO
	return flatten(face.normal as Vector3).normalized()


func is_floor_within(distance: float) -> bool:
	return _body.test_move(_body.global_transform, Vector3.DOWN * distance)


## Whether the body fits at these feet and can fly this far from there.
func is_way_free(feet: Vector3, way: Vector3) -> bool:
	return has_room(feet, data.body_height) and not _body.test_move(Transform3D(_body.global_basis, feet), way)


## Finds a ledge to climb in the given flat direction.
## Returns the feet position on top, or Vector3.INF if there is none.
func find_ledge(direction: Vector3) -> Vector3:
	var feet := _body.global_position
	var hit := _body.move_and_collide(direction * tuning.mantle_reach, true, COLLISION_MARGIN)
	if hit == null or is_walkable(hit.get_normal()):
		return Vector3.INF
	var into_wall := -flatten(hit.get_normal()).normalized()
	if into_wall.dot(direction) < 0.5:
		return Vector3.INF

	var above := hit.get_position() + into_wall * 0.1
	above.y = feet.y + tuning.mantle_max_height
	var below := above
	below.y = feet.y + tuning.mantle_min_height
	var top := _ray(above, below)
	if top.is_empty() or not is_walkable(top.normal as Vector3):
		return Vector3.INF

	var ledge_y := (top.position as Vector3).y
	var target := hit.get_position() + into_wall * (tuning.body_radius + 0.05)
	target.y = ledge_y + 0.02
	if not has_room(target, tuning.crouch_height):
		return Vector3.INF
	# The way up, then over, must be clear.
	var rise := Vector3.UP * (target.y - feet.y)
	if _body.test_move(_body.global_transform, rise):
		return Vector3.INF
	var raised := _body.global_transform.translated(rise)
	if _body.test_move(raised, flatten(target - feet)):
		return Vector3.INF
	return target


## Whether a wall touched in this flat direction ends low enough to climb or
## clear, now or at the top of the current jump.
func can_get_over(direction: Vector3) -> bool:
	if find_ledge(direction) != Vector3.INF:
		return true
	var feet := _body.global_position
	var up := maxf(data.velocity.y, 0.0)
	var rise := Vector3.UP * up * up / (2.0 * tuning.gravity)
	if _body.test_move(_body.global_transform, rise):
		return false
	_body.global_position = feet + rise
	var over := (not _body.test_move(_body.global_transform, direction * tuning.mantle_reach)
			or find_ledge(direction) != Vector3.INF)
	_body.global_position = feet
	return over


## Capsule contacts on a box edge report a tilted normal. This finds the real
## surface next to the contact, so edges do not bend your velocity.
func _surface_normal(point: Vector3, contact: Vector3) -> Vector3:
	var start := point - flatten(contact).normalized() * 0.03 + Vector3.UP * 0.1
	var hit := _ray(start, start + Vector3.DOWN * 0.3)
	if hit.is_empty() or not is_walkable(hit.normal as Vector3):
		return contact
	return hit.normal


## The edge of a box also reports a slanted normal. This is only true for a
## surface that really faces that way.
func _is_face(point: Vector3, normal: Vector3) -> bool:
	var hit := _ray(point + normal * 0.1, point - normal * 0.1)
	return not hit.is_empty() and (hit.normal as Vector3).dot(normal) > 0.98


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK))


func _space() -> PhysicsDirectSpaceState3D:
	return _body.get_world_3d().direct_space_state


static func _remove_into(vector: Vector3, normal: Vector3) -> Vector3:
	return vector.slide(normal) if vector.dot(normal) < 0.0 else vector


## Slides a vector along every wall hit this tick without entering any of them.
static func _clip(vector: Vector3, walls: Array[Vector3]) -> Vector3:
	for wall: Vector3 in walls:
		if vector.dot(wall) >= -1e-6:
			continue
		var slid := vector.slide(wall)
		var blocker := Vector3.ZERO
		for other: Vector3 in walls:
			if slid.dot(other) < -1e-5:
				blocker = other
				break
		if blocker == Vector3.ZERO:
			return slid
		var crease := wall.cross(blocker).normalized()
		slid = crease * vector.dot(crease)
		for other: Vector3 in walls:
			if slid.dot(other) < -1e-5:
				return Vector3.ZERO
		return slid
	return vector
