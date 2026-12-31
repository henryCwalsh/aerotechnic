class_name ClimbMotion
extends RefCounted
## Climbing a ledge: the weapon drops out of the way and the left hand is
## planted on the edge, where it stays while the body goes up and over.
## Only for show.

## The edge is this far in front of where the climb ends, see
## MovementMotor.find_ledge(). The wrist goes a little past it.
const EDGE_BEFORE_END: float = 0.45
const HAND_PAST_EDGE: float = 0.06
const HAND_TO_SIDE: float = 0.19
const HAND_ABOVE: float = 0.034
## The fingers point inwards a little.
const HAND_TURN: float = deg_to_rad(-20.0)
## The hand lets go after this share of the climb.
const LET_GO: float = 0.72
## And the weapon starts to come back here.
const BRING_BACK: float = 0.82
## A shot this recent keeps the weapon up.
const SHOOTING_TIME: float = 0.3

## 0 to 1: the weapon is out of the way.
var away: float = 0.0
## 0 to 1: the left hand is on the ledge.
var hand: float = 0.0
## Where the hand is planted, in the world.
var planted: Transform3D = Transform3D.IDENTITY
## True in the first frame of a climb.
var started: bool = false

## True while the weapon should be out of the way.
var stowed: bool = false

var _climbing: bool = false


func update(player: Player, delta: float) -> void:
	var move := player.motor.data
	var weapon := player.weapons.data
	var climbing := move.state == MovementMotor.StateId.MANTLE
	started = climbing and not _climbing
	_climbing = climbing
	var shooting := weapon.swing_tick > 0 or (weapon.kit in [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.SNIPER_SHOTGUN] and weapon.total_shots > 0
			and weapon.ticks_since_shot < Ticks.from_seconds(SHOOTING_TIME))
	if climbing:
		_plant(player)
	var progress := float(move.mantle_tick) / maxi(1, move.mantle_total_ticks)
	var holding := climbing and not shooting and progress < LET_GO
	stowed = climbing and not shooting and progress < BRING_BACK
	away = WeaponMotion._ease(away, 1.0 if stowed else 0.0, 22.0 if stowed else 10.0, delta)
	hand = WeaponMotion._ease(hand, 1.0 if holding else 0.0, 30.0 if holding else 13.0, delta)
	if hand < 0.004:
		hand = 0.0


func _plant(player: Player) -> void:
	var move := player.motor.data
	var ahead := MovementMotor.flatten(move.velocity).normalized()
	if ahead == Vector3.ZERO:
		ahead = Basis(Vector3.UP, player.input.yaw) * Vector3.FORWARD
	var right := ahead.cross(Vector3.UP)
	var place := Basis(right, Vector3.UP, -ahead).rotated(Vector3.UP, HAND_TURN)
	planted = Transform3D(place, move.mantle_to - ahead * (EDGE_BEFORE_END - HAND_PAST_EDGE) - right * HAND_TO_SIDE + Vector3.UP * HAND_ABOVE)


## An open hand, from the slightly bent fingers of the arm model.
static func open_hand(like: ArmPose) -> ArmPose:
	var pose := ArmPose.new()
	for bone: String in like.turns:
		var joint := int(bone.right(1))
		var bend: float = 0.0 if bone.begins_with("thumb") else [14.0, 34.0, 44.0][joint - 1]
		pose.turns[bone] = Quaternion(Vector3.RIGHT, deg_to_rad(bend))
	return pose
