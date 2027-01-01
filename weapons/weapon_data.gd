class_name WeaponData
extends RefCounted
## The complete weapon state of one player. Like MoveData, it can be saved and
## restored for network prediction.

## Index in Classes.LOADOUTS.
var loadout: int = 0
## The weapon that the match put in hand, in modes that decide what everyone
## carries. Only the katana comes with it. -1 when the player's own picks count.
var issued_kit: int = -1
var kit: int = WeaponHolder.Kit.GUN
## What the swap key goes back to.
var previous_kit: int = WeaponHolder.Kit.SWORD
var previous_buttons: int = 0
var swap_ticks: int = 0

var ammo: int = 0
var fire_cooldown_ticks: int = 0
var reload_ticks: int = 0
## The same for the guns that are put away, in the order of WeaponHolder.GUNS.
## The place of the gun above is not used.
var stored_ammo: PackedInt32Array = []
var stored_cooldown: PackedInt32Array = []
## 1 for shotguns whose push shot is used.
var stored_push: PackedInt32Array = []
## Until each weapon in WeaponHolder.COOLING can be used again, in that order.
## Goes on while it is put away.
var cooling_ticks: PackedInt32Array = []
var ticks_since_shot: int = 1000
var burst_shots: int = 0
var total_shots: int = 0
## Radians added to the look angles. x = yaw, y = pitch.
var recoil: Vector2 = Vector2.ZERO
## The part of recoil the player already pulled back with the mouse. The aim
## settles to this and not further, or it would sink below the target.
var recoil_kept: Vector2 = Vector2.ZERO
## Extra spread from recent shots, in degrees.
var shot_spread: float = 0.0
## 1 when looking through the sight.
var aim: float = 0.0
## The push shot works once per reload of the shotgun. After it, the same
## button aims.
var push_used: bool = false
## A Shotgun.Click: what the button that is down right now is for.
var push_click: int = 0
## A click that came just before the rifle was ready.
var fire_buffer_ticks: int = 0
## 0 when idle, otherwise counts up from 1 while the railgun charges. See
## Railgun.charge_share().
var charge_ticks: int = 0


## Look yaw last tick. Block only covers the front.
var facing_yaw: float = 0.0
var facing_pitch: float = 0.0
var blocking: bool = false
## 0 when idle, otherwise counts up from 1 through the swing.
var swing_tick: int = 0
## The swing is a stab, not a slash.
var stabbing: bool = false
var stab_buffer_ticks: int = 0
## Instance ids already hit by the current swing.
var swing_hits: Array[int] = []
## Who the latest dash has cut already.
var dash_hits: Array[int] = []

var draw_ticks: int = 0
## Lowered with block. Fire must be let go before drawing again.
var draw_cancelled: bool = false
var nock_ticks: int = 0
var grenades: int = 0
var launcher_cooldown_ticks: int = 0
var projectiles: Array[ProjectileData] = []
var next_projectile_id: int = 1

## 0 when idle, otherwise counts up from 1 through a hit of the pen.
var pen_tick: int = 0
## The same for twirling the pen or the butterfly knife, only for show.
var flip_tick: int = 0
## 0 when idle, otherwise counts up from 1 while the dagger is out. See Dagger.
var dagger_tick: int = 0
var dagger_buffer_ticks: int = 0
## Instance ids already hit by this stab of it.
var dagger_hits: Array[int] = []
## Counts up from 1 while carrying the core of Core Run, with no weapon in hand.
## Below 0 the core is gone and the weapon is on its way back up.
var carry_ticks: int = 0
## The only weapon the mode allows right now, or -1 for any.
var only_kit: int = -1


func _init() -> void:
	stored_ammo.resize(WeaponHolder.GUNS.size())
	stored_cooldown.resize(WeaponHolder.GUNS.size())
	stored_push.resize(WeaponHolder.GUNS.size())
	cooling_ticks.resize(WeaponHolder.COOLING.size())


func copy() -> WeaponData:
	var other := WeaponData.new()
	other.loadout = loadout
	other.issued_kit = issued_kit
	other.kit = kit
	other.previous_kit = previous_kit
	other.previous_buttons = previous_buttons
	other.swap_ticks = swap_ticks
	other.ammo = ammo
	other.fire_cooldown_ticks = fire_cooldown_ticks
	other.reload_ticks = reload_ticks
	other.stored_ammo = stored_ammo.duplicate()
	other.stored_cooldown = stored_cooldown.duplicate()
	other.stored_push = stored_push.duplicate()
	other.cooling_ticks = cooling_ticks.duplicate()
	other.ticks_since_shot = ticks_since_shot
	other.burst_shots = burst_shots
	other.total_shots = total_shots
	other.recoil = recoil
	other.recoil_kept = recoil_kept
	other.shot_spread = shot_spread
	other.aim = aim
	other.push_used = push_used
	other.push_click = push_click
	other.fire_buffer_ticks = fire_buffer_ticks
	other.charge_ticks = charge_ticks
	other.facing_yaw = facing_yaw
	other.facing_pitch = facing_pitch
	other.blocking = blocking
	other.swing_tick = swing_tick
	other.stabbing = stabbing
	other.stab_buffer_ticks = stab_buffer_ticks
	other.swing_hits = swing_hits.duplicate()
	other.dash_hits = dash_hits.duplicate()
	other.draw_ticks = draw_ticks
	other.draw_cancelled = draw_cancelled
	other.nock_ticks = nock_ticks
	other.grenades = grenades
	other.launcher_cooldown_ticks = launcher_cooldown_ticks
	for projectile: ProjectileData in projectiles:
		other.projectiles.append(projectile.copy())
	other.next_projectile_id = next_projectile_id
	other.pen_tick = pen_tick
	other.flip_tick = flip_tick
	other.dagger_tick = dagger_tick
	other.dagger_buffer_ticks = dagger_buffer_ticks
	other.dagger_hits = dagger_hits.duplicate()
	other.carry_ticks = carry_ticks
	other.only_kit = only_kit
	return other
