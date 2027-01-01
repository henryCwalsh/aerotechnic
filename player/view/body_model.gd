class_name BodyModel
extends Node3D
## The soldier: legs that step, a torso and head that follow the aim, and upper
## arms that reach to wherever the elbows are. Only for show.

const MODEL: PackedScene = preload("res://models/body.tscn")

## Lengths of the model, in metres.
const THIGH: float = 0.43
const SHIN: float = 0.41
const UPPER_ARM: float = 0.30
## From wrist to elbow. The arms are modelled for your own view, where a longer
## one looks right, so on a body their sleeve is pushed together this much.
const FOREARM: float = 0.32
const SLEEVE: float = 0.47
const SQUEEZE: float = FOREARM / SLEEVE
const ARM: float = UPPER_ARM + FOREARM - 0.006
## The shoulder comes along this far when the arm is nearly straight.
const SHRUG: float = 0.05
## How far a wrist bends before the elbow gives way, and gives way fully.
const WRIST_EASY: float = deg_to_rad(50.0)
const WRIST_SORE: float = deg_to_rad(95.0)
const ANKLE: float = 0.09
const SPINE: float = 0.50
const NECK_BELOW_TOP: float = 0.30
const WAIST_ABOVE_HIPS: float = 0.07
const HIP: Vector3 = Vector3(0.104, -0.01, 0.0)
const SHOULDER: Vector3 = Vector3(0.203, 0.385, 0.0)
const STRIDE: float = 2.5
## Of somebody whose legs are tied.
const HOP: float = 0.075
## Knees and feet of the standing pose models/bola_wrapped.tscn was made around:
## the middle between both, and how far the right one is from there.
const TIED_KNEES: Array[Vector3] = [Vector3(-0.0006, 0.4946, -0.0440), Vector3(0.1269, 0.0050, -0.0332)]
const TIED_FEET: Array[Vector3] = [Vector3(0.0, 0.09, 0.011), Vector3(0.13, 0.0, -0.070)]
const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.0
## How far the chest turns to hold a gun, with the left shoulder ahead.
const STANCE: float = deg_to_rad(34.0)
## The end of each stock on its model. Guns are held out ahead of your own eyes;
## others hold theirs at the shoulder.
const STOCKS: Dictionary[int, Vector3] = {
	WeaponHolder.Kit.GUN: Vector3(0.0, 0.030, 0.270),
	WeaponHolder.Kit.SHOTGUN: Vector3(0.0, 0.020, 0.2825),
	WeaponHolder.Kit.SNIPER: Vector3(0.0, 0.030, 0.304),
	# These have none. The place behind them that brings them in front of the chest.
	WeaponHolder.Kit.DEAGLE: Vector3(0.085, 0.030, 0.300), WeaponHolder.Kit.GOLDEN: Vector3(0.085, 0.030, 0.300),
	WeaponHolder.Kit.UZIS: Vector3(-0.060, 0.110, 0.300), WeaponHolder.Kit.RAILGUN: Vector3(0.0, 0.030, 0.304)}
## Pistols come up in front of the eyes by this much while you aim.
const PISTOL_RISE: float = 0.13
## Where the end of the stock rests on the chest, from the hip and down the sight.
const POCKET: Vector3 = Vector3(0.150, 0.385, -0.150)
const POCKET_AIM: Vector3 = Vector3(0.135, 0.445, -0.135)

## From here on the arms are the cheap ones of models/far_arms.gd, in metres at
## an ordinary view. Looking through a scope moves it away as much as it brings
## things near.
const ARMS_FAR: float = 7.0
const ARMS_FAR_EDGE: float = 0.4
const ORDINARY_VIEW: float = 75.0

var height: float = STAND_HEIGHT

# What the body is doing, set before animate(). All seen from the body.
## The way of a dash, or zero.
var dash: Vector3 = Vector3.ZERO
## 1 while running along a wall on the right, -1 on the left.
var wall: float = 0.0
## Speed upwards.
var rise: float = 0.0
## 0 to 1: a gun is at the shoulder, and the cheek is on its stock.
var stance: float = 0.0
var aiming: float = 0.0

## Moves only the Avatar has. Set these before animate().
var gliding: bool = false
var pounding: bool = false
var climbing: bool = false

## 0 to 1: a bola holds the legs together. Set before animate(), see WrapView.
var tied: float = 0.0

var _tied: float = 0.0
## How high the tied feet are off the ground in the middle of a hop.
var _hop: float = 0.0
var _glide: float = 0.0
var _pound: float = 0.0
var _climb: float = 0.0
var _stance: float = 0.0
var _stride: float = 0.0
## Eased from 0 to 1.
var _walking: float = 0.0
var _low: float = 0.0
var _sliding: float = 0.0
var _in_air: float = 0.0
var _dash: Vector3 = Vector3.ZERO
var _wall: float = 0.0
var _rise: float = 0.0
## Sinks at the knees after a landing and springs back.
var _dip: float = 0.0
var _dip_speed: float = 0.0
## Jolts back when hit.
var _jolt: float = 0.0
var _time: float = 0.0
var _pace: Vector3 = Vector3.ZERO  # Smoothed.
var _shade: GroundShade = GroundShade.new()
var _cloth: ShaderMaterial
var _plate: ShaderMaterial
var _sleeve: ShaderMaterial
var _model: Node3D
var _parts: Dictionary[String, Node3D] = {}
## Where hold() put the elbows and hands, seen from here. The right one is first.
var _elbows: PackedVector3Array = [Vector3(0.25, 1.1, 0.0), Vector3(-0.25, 1.1, 0.0)]
var _near_arms: Array[MeshInstance3D] = []
var _far_arms: Array[MeshInstance3D] = []
var _arms_far: float = 0.0
var _hands: PackedVector3Array = [Vector3(0.27, 0.8, -0.05), Vector3(-0.27, 0.8, -0.05)]


func _init() -> void:
	_model = MODEL.instantiate() as Node3D
	add_child(_model)
	add_child(_shade)
	for part: String in ["Torso", "Pelvis", "Head"]:
		_parts[part] = _model.get_node(part)
	# Arms and legs are modelled once; the left ones are mirrored.
	for part: String in ["UpperArm", "Thigh", "Shin", "Foot"]:
		_parts[part + "1"] = _model.get_node(part)
		var left := _model.get_node(part).duplicate() as Node3D
		_model.add_child(left)
		_parts[part + "-1"] = left
	_cloth = _own_material(_model, &"body_cloth")
	_plate = _own_material(_model, &"body_plate")


## The arms that go with this body get sleeves in its colour.
func wear(arms: Node) -> void:
	for skeleton: Skeleton3D in arms.find_children("*", "Skeleton3D", true, false):
		var near := skeleton.get_child(0) as MeshInstance3D
		var far := skeleton.get_node_or_null(NodePath(near.name + "Far")) as MeshInstance3D
		if not far:
			continue
		for i: int in near.mesh.get_surface_count():
			var material := near.get_active_material(i)
			if material and material.resource_name == "arm_sleeve":
				far.set_surface_override_material(0, material)
		far.layers = near.layers
		far.cast_shadow = near.cast_shadow
		far.extra_cull_margin = near.extra_cull_margin
		near.visibility_range_end_margin = ARMS_FAR_EDGE
		far.visibility_range_begin_margin = ARMS_FAR_EDGE
		far.visible = true
		_near_arms.append(near)
		_far_arms.append(far)
	_arms_far = 0.0
	_change_arms_at(ARMS_FAR)
	_sleeve = _own_material(arms, &"arm_sleeve")
	if _sleeve:
		_sleeve.set_shader_parameter(&"rim_strength", _cloth.get_shader_parameter(&"rim_strength"))
		_sleeve.set_shader_parameter(&"least_light", _cloth.get_shader_parameter(&"least_light"))


func _change_arms_at(distance: float) -> void:
	if absf(distance - _arms_far) < 0.05 * distance:
		return
	_arms_far = distance
	for near: MeshInstance3D in _near_arms:
		near.visibility_range_end = distance
	for far: MeshInstance3D in _far_arms:
		far.visibility_range_begin = distance


## flash goes from 0 to 1 and turns everything white.
func paint(color: Color, flash: float) -> void:
	_plate.set_shader_parameter(&"finish_color", color.lerp(Color.WHITE, flash))
	_cloth.set_shader_parameter(&"finish_color", (color * 0.42).lerp(Color.WHITE, flash))
	for material: ShaderMaterial in [_plate, _cloth, _sleeve]:
		if material:
			material.set_shader_parameter(&"rim_color", color.lerp(Color.WHITE, 0.35))
	if _sleeve:
		_sleeve.set_shader_parameter(&"color", (color * 0.42).lerp(Color.WHITE, flash))


## Moves the legs, torso and head. pace is the speed over the ground, seen from
## the body, so forward is -Z.
func animate(delta: float, pace: Vector3, wanted_height: float, on_foot: bool, sliding: bool, pitch: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera and _far_arms:
		_change_arms_at(ARMS_FAR * tan(deg_to_rad(ORDINARY_VIEW) * 0.5) / tan(deg_to_rad(camera.fov) * 0.5))
	if on_foot and _rise < -2.0 and rise > _rise + 2.0:
		_dip_speed -= clampf(-_rise * 0.16, 0.0, 1.7)
	_rise = rise if on_foot else lerpf(_rise, rise, 1.0 - exp(-14.0 * delta))
	_dash = _dash.lerp(dash, 1.0 - exp(-(26.0 if dash != Vector3.ZERO else 9.0) * delta))
	_wall = _ease(_wall, wall, 11.0, delta)
	_jolt = _ease(_jolt, 0.0, 9.0, delta)
	var step := minf(delta, 1.0 / 60.0)
	_dip_speed += (-190.0 * _dip - 19.0 * _dip_speed) * step
	_dip = clampf(_dip + _dip_speed * step, -0.16, 0.02)
	_pace = _pace.lerp(pace, 1.0 - exp(-12.0 * delta))
	height = _ease(height, wanted_height, 13.0, delta)
	_low = clampf(inverse_lerp(STAND_HEIGHT, CROUCH_HEIGHT, height), 0.0, 1.0)
	_sliding = _ease(_sliding, 1.0 if sliding else 0.0, 12.0, delta)
	_in_air = _ease(_in_air, 0.0 if on_foot else 1.0, 10.0, delta)
	_walking = _ease(_walking, clampf(pace.length() / 6.0, 0.0, 1.0) if on_foot and not sliding else 0.0, 12.0, delta)
	_glide = _ease(_glide, 1.0 if gliding else 0.0, 9.0, delta)
	_pound = _ease(_pound, 1.0 if pounding else 0.0, 18.0, delta)
	_climb = _ease(_climb, 1.0 if climbing else 0.0, 14.0, delta)
	_stance = _ease(_stance, stance, 12.0, delta)
	_tied = _ease(_tied, tied, 22.0 if tied > _tied else 9.0, delta)
	var steps := pace.length() / lerpf(STRIDE, STRIDE * 0.6, _low)
	# Tied legs take small hops, and wriggle a little when they stand.
	steps = lerpf(steps, 2.1 * clampf(pace.length() / 1.2, 0.0, 1.0), _tied)
	_stride = fposmod(_stride + maxf(steps, 2.6 * _climb) * delta, 1.0)
	_hop = HOP * _tied * maxf(0.0, sin(_stride * TAU)) * clampf(pace.length() / 1.2, 0.0, 1.0) * (1.0 - _in_air)
	_pose(pitch)


## Where models/bola_wrapped.tscn goes, seen from here: around the shins, however
## they lean.
func tie_place() -> Transform3D:
	var mirrored := _stance > 0.5
	var side := -1.0 if mirrored else 1.0
	var knees: Array[Vector3] = [_parts["Shin1"].position, _parts["Shin-1"].position]
	var feet: Array[Vector3] = [_parts["Foot1"].position, _parts["Foot-1"].position]
	var now := _shins((knees[0] + knees[1]) * 0.5, (feet[0] + feet[1]) * 0.5, feet[0] - feet[1])
	# A gun turns the feet the other way around, and the cords with them.
	var made := _shins(TIED_KNEES[0], TIED_FEET[0], TIED_FEET[1] * Vector3(1.0, 1.0, side))
	return now * made.affine_inverse() * Transform3D(Basis.from_scale(Vector3(side, 1.0, 1.0)), Vector3.ZERO)


static func _shins(knee: Vector3, foot: Vector3, right: Vector3) -> Transform3D:
	var up := (knee - foot).normalized()
	right = (right - up * up.dot(right)).normalized()
	return Transform3D(Basis(right, up, right.cross(up)), foot)


## Someone hit this body.
func jolt() -> void:
	_jolt = 1.0


## Neck, head, shoulders and hips, in the world. The right one comes first.
func joints() -> PackedVector3Array:
	var chest: Transform3D = (_parts["Torso"] as Node3D).global_transform
	var hips: Transform3D = (_parts["Pelvis"] as Node3D).global_transform
	var points := PackedVector3Array([chest * Vector3(0, SPINE, 0), (_parts["Head"] as Node3D).global_transform * Vector3(0, 0.15, 0)])
	for side: int in [1, -1]:
		points.append(chest * Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z))
	for side: int in [1, -1]:
		points.append(hips * Vector3(HIP.x * side, HIP.y, HIP.z))
	return points


## Knees, then feet, in the world.
func legs() -> PackedVector3Array:
	var points := PackedVector3Array()
	for part: String in ["Shin1", "Shin-1", "Foot1", "Foot-1"]:
		points.append((_parts[part] as Node3D).global_position)
	return points


## Puts every part where a fallen body has it. Pairs have the right one first.
func lie(neck: Vector3, head: Vector3, shoulders: PackedVector3Array, hips: PackedVector3Array,
		knees: PackedVector3Array, feet: PackedVector3Array) -> void:
	var middle := (hips[0] + hips[1]) * 0.5
	_shade.global_transform = Transform3D(Basis.IDENTITY, middle)
	var up := (neck - middle).normalized()
	var right := (shoulders[0] - shoulders[1])
	right = (right - up * up.dot(right)).normalized()
	var chest := Basis(right, up, right.cross(up))
	(_parts["Torso"] as Node3D).global_transform = Transform3D(chest, neck - up * SPINE)
	var skull := (head - neck).normalized()
	var ear := (right - skull * skull.dot(right)).normalized()
	(_parts["Head"] as Node3D).global_transform = Transform3D(Basis(ear, skull, ear.cross(skull)), neck)
	var across := (hips[0] - hips[1])
	across = (across - up * up.dot(across)).normalized()
	(_parts["Pelvis"] as Node3D).global_transform = Transform3D(Basis(across, up, across.cross(up)), middle)
	var ahead := -across.cross(up)
	for i: int in 2:
		var side := 1 if i == 0 else -1
		(_parts["Thigh%d" % side] as Node3D).global_transform = _limb(hips[i], knees[i], ahead, side, 1.0)
		var shin := _limb(knees[i], feet[i], ahead, side, 1.0)
		(_parts["Shin%d" % side] as Node3D).global_transform = shin
		# The toes fall forwards.
		(_parts["Foot%d" % side] as Node3D).global_transform = Transform3D(shin.basis * Basis(Vector3.RIGHT, -0.5), feet[i])


## Where the end of a stock goes, in the world.
func pocket() -> Vector3:
	return (_parts["Torso"] as Node3D).global_transform * POCKET.lerp(POCKET_AIM, aiming)


func shoulder(side: int) -> Vector3:
	return (_parts["Torso"] as Node3D).global_transform * Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)


## The way a hand at this place has to move until its arm is long enough.
func too_far(side: int, hand: Vector3) -> Vector3:
	var way := shoulder(side) - hand
	var over := way.length() - ARM - SHRUG
	return way.normalized() * over if over > 0.0 else Vector3.ZERO


## Bends one arm so its hand is there, in the world. No part of it ever gets
## longer. pole is the way the elbow likes to point; how the wrist feels about it
## counts too, but with low the elbow stays down even then. Call after animate().
## Works with any arms that have the same bones.
func hold(arm: Skeleton3D, side: int, hand: Transform3D, pole: Vector3, low: bool = false) -> void:
	hand.origin += too_far(side, hand.origin)
	var from := shoulder(side)
	var way := hand.origin - from
	from += way.normalized() * clampf(way.length() - ARM + 0.03, 0.0, SHRUG)
	way = hand.origin - from
	var length := clampf(way.length(), absf(UPPER_ARM - FOREARM) + 0.10, ARM)
	var along := way.normalized() if way.length() > 0.001 else Vector3.FORWARD
	var share := (UPPER_ARM * UPPER_ARM - FOREARM * FOREARM + length * length) / (2.0 * length)
	var middle := from + along * share
	var out := sqrt(maxf(0.0, UPPER_ARM * UPPER_ARM - share * share))
	pole = (pole - along * along.dot(pole)).normalized()
	var elbow := middle + pole * out
	# If that hurts the wrist, the elbow goes to where the hand points back to.
	# But never up: that looks like a broken wing.
	var back := hand.basis.z.normalized()
	var pain := smoothstep(WRIST_EASY, WRIST_SORE, back.angle_to(elbow - hand.origin))
	if pain > 0.0:
		var easy := hand.origin + back * FOREARM - middle
		easy.y = minf(easy.y, 0.0)
		easy -= along * along.dot(easy)
		if low:
			easy *= clampf(1.0 - 3.0 * easy.normalized().y, 0.0, 1.0)
		elbow = middle + (pole + easy.normalized() * 1.4 * pain).normalized() * out
	lay_arm(arm, side, from, elbow, hand)


## Puts an arm where its joints are known, all in the world.
func lay_arm(arm: Skeleton3D, side: int, from: Vector3, elbow: Vector3, hand: Transform3D) -> void:
	# A wrist that would have to bend too far turns the hand instead.
	var back := hand.basis.z.normalized()
	var to := (elbow - hand.origin).normalized()
	var over := back.angle_to(to) - ArmView.MOST_BEND
	if over > 0.0:
		var axis := back.cross(to)
		if axis.length() > 0.001:
			hand.basis = Basis(axis.normalized(), over) * hand.basis
	ArmView.place_arm(arm, hand, elbow)
	arm.set_bone_pose_scale(arm.find_bone("wrist"), Vector3(1.0, SQUEEZE, 1.0))
	var fold := hand.origin - (from + elbow) * 0.5
	var limb := elbow - from
	fold -= limb * fold.dot(limb) / maxf(limb.length_squared(), 0.0001)
	if fold.length() < 0.01:
		fold = -(_parts["Torso"] as Node3D).global_basis.z
	(_parts["UpperArm%d" % side] as Node3D).global_transform = _limb(from, elbow, fold.normalized(), side, 1.0)
	var i := 0 if side > 0 else 1
	var here := global_transform.affine_inverse()
	_elbows[i] = here * elbow
	_hands[i] = here * hand.origin


## Right and left elbow, then right and left hand, in the world.
func arms() -> PackedVector3Array:
	return global_transform * (_elbows + _hands)


## A hand with nothing to do, that swings along with the steps. In the world.
func idle_hand(side: int) -> Transform3D:
	var swing := sin(_stride * TAU) * _walking * side
	var turn := Basis.from_euler(Vector3(deg_to_rad(-62.0 + 34.0 * swing), deg_to_rad(8.0 * side), deg_to_rad(-72.0 * side)))
	var chest := (_parts["Torso"] as Node3D).transform
	var from := chest * Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
	return global_transform * Transform3D(turn, from + Vector3(0.05 * side, -0.575 + 0.07 * absf(swing), -0.05 - 0.22 * swing))


## Fingers of a hand that does nothing, a little bent. loose is 0 for tidy ones,
## and 1 for those of someone who fell.
static func rest_fingers(arm: Skeleton3D, loose: float = 0.0) -> void:
	var pose := ArmPose.new()
	var fingers: Array[String] = ["index", "middle", "ring", "little"]
	for i: int in fingers.size():
		var bend := 14.0 + 5.0 * i + loose * randf_range(-8.0, 22.0)
		for joint: int in [1, 2, 3]:
			pose.turns["%s_%d" % [fingers[i], joint]] = Quaternion(Vector3.RIGHT, -deg_to_rad(bend * [0.8, 1.2, 0.8][joint - 1]))
	ArmView.close_hand(arm, pose, &"")


## The way elbows like to point: down, out and a little back.
func elbow_way(side: int, out: float = 0.45) -> Vector3:
	return (_parts["Torso"] as Node3D).global_basis * Vector3(out * side, -1.0, 0.25)


func show_upper_arms(on: bool) -> void:
	_parts["UpperArm1"].visible = on
	_parts["UpperArm-1"].visible = on


func _pose(pitch: float) -> void:
	var bob := 0.035 * _walking * (1.0 - _tied) * cos(_stride * TAU * 2.0) + 0.004 * sin(_time * 1.8) + _dip + _hop
	# Bends at the hips to get low, and leans into a run.
	var bend := deg_to_rad(42.0) * _low * (1.0 - _sliding) - deg_to_rad(24.0) * _sliding
	bend += deg_to_rad(10.0) * _walking * clampf(-_pace.z / 6.0, -0.6, 1.6) - 0.18 * pitch
	bend += deg_to_rad(11.0) * _in_air * clampf(-_pace.z / 8.0, -0.8, 1.6) * (1.0 - _sliding)
	bend += -deg_to_rad(34.0) * _dash.z - deg_to_rad(14.0) * _jolt - 1.6 * _dip
	bend += deg_to_rad(62.0) * _glide + deg_to_rad(20.0) * _pound - deg_to_rad(6.0) * _climb
	var sideways := -deg_to_rad(6.0) * _walking * clampf(_pace.x / 6.0, -1.0, 1.0)
	sideways += deg_to_rad(17.0) * _wall - deg_to_rad(26.0) * _dash.x
	var twist := 0.10 * sin(_stride * TAU) * _walking * (1.0 - _tied)
	# Struggles for balance.
	sideways += 0.075 * _tied * sin(_time * 7.0)
	twist += 0.11 * _tied * sin(_time * 9.3)
	var turned := STANCE * _stance * (1.0 - 0.5 * _sliding)
	var chest := Basis(Vector3.UP, -turned) * Basis.from_euler(Vector3(-bend, twist * 0.4, sideways))
	var neck := Vector3(0.0, height - NECK_BELOW_TOP + bob, 0.02)
	var waist := neck - chest * Vector3(0, SPINE, 0)
	_parts["Torso"].transform = Transform3D(chest, waist)
	var head := Basis.from_euler(Vector3(pitch * 0.75, 0.0, sideways * 0.3 - 0.24 * aiming))
	_parts["Head"].transform = Transform3D(head, neck)
	var hips := Basis.from_euler(Vector3(-bend * 0.45, -twist - turned * 0.45, sideways * 0.5))
	var hip_center := waist - hips * Vector3(0, WAIST_ABOVE_HIPS, 0)
	_parts["Pelvis"].transform = Transform3D(hips, hip_center)
	for side: int in [1, -1]:
		_pose_leg(side, Transform3D(hips, hip_center))


func _pose_leg(side: int, hips: Transform3D) -> void:
	var hip := hips * Vector3(HIP.x * side, HIP.y, HIP.z)
	# Standing: feet apart, one a little ahead, more so when low.
	var ahead_by := 0.07 * lerpf(1.0, -1.0, _stance) + 0.16 * _low
	var foot := Vector3(0.13 * side + hips.origin.x * absf(_wall), ANKLE, hips.origin.z * 0.55 - ahead_by * side)
	var toes := 0.0
	# Walking: back along the ground for half a step, then lifted forward.
	var phase := fposmod(_stride + (0.5 if side < 0 else 0.0), 1.0)
	var way := _pace.normalized() if _pace.length() > 0.3 else Vector3.ZERO
	var reach := lerpf(0.40, 0.24, _low) * clampf(_pace.length() / 7.0, 0.0, 1.15)
	var step := Vector3(0.09 * side + (hips.origin.x + 0.16 * _wall) * absf(_wall), ANKLE + 0.10 * absf(_wall), hips.origin.z * 0.7)
	if phase < 0.5:
		step += way * reach * lerpf(1.0, -1.0, phase * 2.0)
		toes = -0.5 * smoothstep(0.3, 0.5, phase)
	else:
		var swing := (phase - 0.5) * 2.0
		step += way * reach * -cos(swing * PI)
		step.y += lerpf(0.27, 0.13, _low) * sin(swing * PI)
		toes = lerpf(-0.8, 0.25, swing)
	foot = foot.lerp(step, _walking)
	toes *= _walking
	# In the air: pulled up on the way up, reaching for the ground on the way down.
	var falling := smoothstep(3.0, -6.0, _rise)
	var tucked := Vector3(0.04 * side, -0.50 if side > 0 else -0.66, -0.26 if side > 0 else 0.30)
	var reaching := Vector3(0.09 * side, -0.70 if side > 0 else -0.77, -0.16 if side > 0 else 0.10)
	foot = foot.lerp(hip + tucked.lerp(reaching, falling), _in_air)
	toes = lerpf(toes, lerpf(-0.7, -0.25, falling), _in_air)
	# A dash leaves the legs behind.
	var trailing := hip - _dash * (0.52 if side > 0 else 0.30) + Vector3(0.05 * side, -0.56 if side > 0 else -0.62, 0.0)
	var dashing := minf(_dash.length(), 1.0)
	foot = foot.lerp(trailing, dashing)
	toes = lerpf(toes, -0.8, dashing)
	# Gliding: both legs trail behind. Slamming down: both feet first, knees
	# a little bent. On a wall: stepping up it.
	foot = foot.lerp(hip + Vector3(0.03 * side, -0.30, 0.74 + 0.03 * side), _glide)
	toes = lerpf(toes, -1.35, _glide)
	foot = foot.lerp(hip + Vector3(0.06 * side, -0.70, -0.24 - 0.05 * side), _pound)
	toes = lerpf(toes, 0.15, _pound)
	var lift := 0.5 + 0.5 * sin(phase * TAU)
	foot = foot.lerp(hip + Vector3(0.04 * side, lerpf(-0.72, -0.28, lift), -0.36), _climb)
	toes = lerpf(toes, 0.9, _climb)
	# Sliding: one leg out in front, the other folded under.
	var out := Vector3(0.10 * side, ANKLE + 0.02, hips.origin.z - (0.76 if side > 0 else 0.30))
	foot = foot.lerp(out, _sliding)
	toes = lerpf(toes, 1.15 if side > 0 else 0.35, _sliding)
	if _tied > 0.001:
		var held := Vector3(0.13 * side, ANKLE + _hop, hips.origin.z * 0.55 - 0.07 * lerpf(1.0, -1.0, _stance) * side)
		if _in_air > 0.0:
			held = held.lerp(Vector3(held.x, maxf(held.y, hip.y - 0.80), held.z), _in_air)
		foot = foot.lerp(held, _tied)
		toes = lerpf(toes, -3.0 * _hop, _tied)

	var limb := foot - hip
	var length := clampf(limb.length(), 0.12, THIGH + SHIN - 0.005)
	foot = hip + limb.normalized() * length
	var along := limb.normalized()
	var ahead := Vector3(0.16 * side, 0.0, -1.0).normalized()
	var knee_way := (ahead - along * ahead.dot(along))
	if knee_way.length() < 0.05:
		knee_way = Vector3.UP - along * along.y
	var share := (THIGH * THIGH - SHIN * SHIN + length * length) / (2.0 * length)
	var out_by := sqrt(maxf(0.0, THIGH * THIGH - share * share))
	var knee := hip + along * share + knee_way.normalized() * out_by
	_parts["Thigh%d" % side].transform = _limb(hip, knee, knee_way, side, 1.0)
	_parts["Shin%d" % side].transform = _limb(knee, foot, knee_way, side, 1.0)
	var turned := Basis.from_euler(Vector3(toes, -0.14 * side, 0.0))
	turned.x *= side
	_parts["Foot%d" % side].transform = Transform3D(turned, foot)


## A part that hangs from one joint to the next, with its front towards ahead.
static func _limb(from: Vector3, to: Vector3, ahead: Vector3, side: int, stretch: float) -> Transform3D:
	var up := (from - to).normalized()
	var right := up.cross(-ahead).normalized()
	return Transform3D(Basis(right * side, up * stretch, right.cross(up)), from)


## A copy of one material for this player alone, so it can have their colour.
static func _own_material(root: Node, title: StringName) -> ShaderMaterial:
	var own: ShaderMaterial = null
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i: int in part.get_surface_override_material_count():
			var material := part.get_surface_override_material(i)
			if material and material.resource_name == title:
				own = own if own else material.duplicate() as ShaderMaterial
				part.set_surface_override_material(i, own)
	return own


static func _ease(from: float, to: float, speed: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-speed * delta))


## The place on the model of this weapon that belongs at the shoulder.
static func stock_of(kit: int, aim: float) -> Vector3:
	var rise := PISTOL_RISE * aim if kit in [WeaponHolder.Kit.DEAGLE, WeaponHolder.Kit.GOLDEN] else 0.0
	return STOCKS[kit] + Vector3.DOWN * rise
