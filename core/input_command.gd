class_name InputCommand
extends RefCounted
## Everything the simulation may know about a player's input for one tick.
## A server can later run the same simulation from these.

enum Action {
	JUMP = 1 << 0,
	CROUCH = 1 << 1,
	FIRE = 1 << 2,
	RELOAD = 1 << 3,
	SWAP_KIT = 1 << 4,
	BLOCK = 1 << 5,
	DASH = 1 << 6,
	GRAPPLE = 1 << 7,
	TAKE_GUN = 1 << 8,
	TAKE_SWORD = 1 << 9,
	TAKE_BOW = 1 << 10,
	TAKE_LAUNCHER = 1 << 11,
	SATCHEL = 1 << 12,
	CLASS_ORIGINAL = 1 << 13,
	CLASS_JUNKRAT = 1 << 14,
	## Not a key: the look angles now include the recoil that stays, see
	## WeaponHolder.settle_recoil().
	SETTLE = 1 << 17,
	HEAL = 1 << 18,
	TAKE_SNIPER = 1 << 19,
	CLASS_FALCON = 1 << 20,
	CLASS_AVATAR = 1 << 21,
	## The rest is only for classes with free moves, where every move has its own key.
	BLINK = 1 << 23,
	UPDRAFT = 1 << 24,
	POUND = 1 << 25,
	TAKE_SHOTGUN = 1 << 26,
	NEXT_KIT = 1 << 27,
	LAST_KIT = 1 << 28,
	CLASS_RIFLE = 1 << 29,
	CLASS_KATANA = 1 << 30,
	TAKE_PEN = 1 << 32,
	STAB = 1 << 33,
	TAKE_DEAGLE = 1 << 34,
	TAKE_GRIMOIRE = 1 << 35,
	TAKE_RAILGUN = 1 << 36,
	TAKE_UZIS = 1 << 37,
	TAKE_SHURIKEN = 1 << 38,
	TAKE_GOLDEN = 1 << 39,
	TAKE_BOLA = 1 << 40,
	## Only with a slow pace: walking without a sound, and planting or defusing.
	WALK = 1 << 41,
	USE = 1 << 42,
}

var tick: int = 0
## x = right, y = forward. Length is at most 1.
var move: Vector2 = Vector2.ZERO
## Look angles in radians.
var yaw: float = 0.0
var pitch: float = 0.0
## Buttons held this tick, as a bitmask of Action values.
var buttons: int = 0


func is_held(button: Action) -> bool:
	return (buttons & button) != 0


## Movement input as a flat world-space vector.
func wish_direction() -> Vector3:
	var clamped := move.limit_length(1.0)
	return Basis(Vector3.UP, yaw) * Vector3(clamped.x, 0.0, -clamped.y)


func facing() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD
