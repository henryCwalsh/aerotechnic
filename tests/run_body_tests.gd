extends GameTest
## Checks how the arms of other players are put together, in every pose of
## body_pictures.gd. Works with any hands that keep their bones.
## Takes a little over a minute.
## Groups: arms guns far fallen effects

const Pictures: GDScript = preload("res://tests/body_pictures.gd")
const SIDES: Array[int] = [1, -1]
const GUNS: Array[String] = ["rifle", "rifle_run", "rifle_aim", "rifle_up", "rifle_down", "rifle_crouch",
	"sniper", "sniper_run", "sniper_aim", "shotgun", "shotgun_run", "shotgun_down",
	"deagle", "deagle_run", "deagle_aim", "deagle_up", "deagle_down", "deagle_crouch", "golden", "golden_run", "golden_aim",
	"railgun", "railgun_run", "railgun_aim", "uzis", "uzis_run", "uzis_up", "uzis_down", "uzis_crouch"]


func _groups() -> Dictionary[String, Callable]:
	return {"arms": _arms, "guns": _guns, "far": _far, "fallen": _fallen, "effects": _effects}


## Someone else, after holding a pose for a while.
func _show(pose: String) -> Player:
	await _flat_world()
	_player.free()
	_player = Pictures.new_person(_world, 0, Pictures.POSES[pose], root.get_node(^"Net"))
	for i: int in 50:
		Pictures.hold(_player, Pictures.POSES[pose], i)
		await physics_frame
		await process_frame
	return _player


func _body(player: Player) -> BodyModel:
	return player.find_children("*", "BodyModel", true, false)[0] as BodyModel


func _rig(of: Node, side: int) -> Skeleton3D:
	return of.find_child("RightRig" if side > 0 else "LeftRig", true, false).get_child(0) as Skeleton3D


func _arms() -> void:
	for pose: String in Pictures.POSES:
		var what: Dictionary = Pictures.POSES[pose]
		if not what.has("kit") or what.get("dead"):
			continue
		var player := await _show(pose)
		var body := _body(player)
		var points := body.arms()
		var upper := 0.0
		var lower := 0.0
		var wrist := 0.0
		var apart := 0.0
		for i: int in 2:
			var from := body.shoulder(SIDES[i])
			var rig := _rig(player, SIDES[i])
			upper = maxf(upper, from.distance_to(points[i]) - BodyModel.UPPER_ARM - BodyModel.SHRUG)
			lower = maxf(lower, absf(points[i].distance_to(points[i + 2]) - BodyModel.FOREARM))
			wrist = maxf(wrist, rad_to_deg(rig.global_basis.z.angle_to(points[i] - points[i + 2])))
			apart = maxf(apart, rig.global_position.distance_to(points[i + 2]))
		_check("%s: arms keep their length" % pose, upper < 0.01 and lower < 0.015, "%.3f %.3f m off" % [upper, lower])
		_check("%s: hands are on their arms and wrists bend no further than they can" % pose,
				apart < 0.001 and wrist <= rad_to_deg(ArmView.MOST_BEND) + 1.0, "%.0f degrees" % wrist)


## The gun may move with the body, but never within the hands.
func _guns() -> void:
	var first: Dictionary[int, Array] = {}
	for pose: String in GUNS:
		var player := await _show(pose)
		var body := _body(player)
		var kit: int = Pictures.POSES[pose].kit
		var gun := player.get_node(^"PlayerView/Camera3D/WeaponView").get_node(
				{WeaponHolder.Kit.GUN: ^"Gun/Model", WeaponHolder.Kit.SHOTGUN: ^"Shotgun/Model", WeaponHolder.Kit.SNIPER: ^"Sniper/Model",
				WeaponHolder.Kit.DEAGLE: ^"NewGuns/Deagle/Model", WeaponHolder.Kit.GOLDEN: ^"NewGuns/Golden/Model",
				WeaponHolder.Kit.RAILGUN: ^"NewGuns/Railgun/Model", WeaponHolder.Kit.UZIS: ^"NewGuns/Uzi/Model"}[kit]) as Node3D
		var left_gun := player.get_node(^"PlayerView/Camera3D/WeaponView/NewGuns/UziLeft/Model") as Node3D if kit == WeaponHolder.Kit.UZIS else gun
		var grips: Array = SIDES.map(func(side: int) -> Vector3: return (gun if side > 0 else left_gun).global_transform.affine_inverse() * _rig(player, side).global_position)
		if not first.has(kit):
			first[kit] = grips
		var slip := maxf((grips[0] as Vector3).distance_to(first[kit][0]), (grips[1] as Vector3).distance_to(first[kit][1]))
		_check("%s: both hands stay where they hold the gun" % pose, slip < 0.015, "%.3f m" % slip)
		var stock: Vector3 = BodyModel.stock_of(kit, Pictures.POSES[pose].get("aim", 0.0))
		var gap := (gun.global_transform * stock).distance_to(body.pocket())
		_check("%s: the stock is at the shoulder" % pose, gap < 0.09, "%.3f m" % gap)
		if not pose.ends_with("up"):
			var points := body.arms()
			_check("%s: elbows hang below the shoulders" % pose,
					maxf(points[0].y - body.shoulder(1).y, points[1].y - body.shoulder(-1).y) < 0.0, points[0].y - body.shoulder(1).y)


func _far() -> void:
	var own := (load("res://models/arms.tscn") as PackedScene).instantiate()
	for side: int in SIDES:
		var rig := _rig(own, side)
		var near := rig.get_child(0) as MeshInstance3D
		var far := rig.get_node_or_null(NodePath(near.name + "Far")) as MeshInstance3D
		_check("%s has a cheap copy, hidden from your own view" % near.name, far != null and not far.visible, far)
		if not far:
			continue
		var triangles := 0
		for i: int in far.mesh.get_surface_count():
			triangles += (far.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		_check("It is cheap", triangles < 4000 and far.mesh.get_surface_count() <= 2, triangles)
		_check("It bends the same way", far.skin == near.skin and far.get_node(far.skeleton) == rig, far.skeleton)
		var off := (far.get_aabb().position - near.get_aabb().position).length() + (far.get_aabb().end - near.get_aabb().end).length()
		_check("It is as big as the real one", off < 0.02, off)
	own.free()
	var player := await _show("rifle")
	var rig := _rig(player, 1)
	var near := rig.get_child(0) as MeshInstance3D
	var far := rig.get_child(1) as MeshInstance3D
	_check("Others show one or the other, never both or none", far.visible and near.visibility_range_end > 0.0
			and is_equal_approx(near.visibility_range_end, far.visibility_range_begin), near.visibility_range_end)
	var sleeve := near.mesh.get_surface_count()
	for i: int in near.mesh.get_surface_count():
		if near.get_active_material(i).resource_name == "arm_sleeve":
			sleeve = i
	_check("Both sleeves have the player's colour", near.get_active_material(sleeve) == far.get_active_material(0), sleeve)


func _fallen() -> void:
	for pose: String in ["dead_rifle", "dead_katana", "dead_pen", "dead_core", "dead_air", "dead_deagle", "dead_uzis", "dead_railgun", "dead_book", "dead_star", "dead_bola"]:
		var player := await _show(pose)
		player.health.current = 0.0
		player.health.died.emit()
		for i: int in 240:
			await physics_frame
			await process_frame
		var body: Node = null
		for one: Node in get_nodes_in_group(&"fallen"):
			body = one if not one.is_queued_for_deletion() else body
		var lowest := INF
		var highest := -INF
		var stretched := 0.0
		var points := (body.get(&"_body") as BodyModel).arms()
		for i: int in 2:
			var hand := _rig(body, SIDES[i]).global_position
			lowest = minf(lowest, hand.y)
			highest = maxf(highest, hand.y)
			stretched = maxf(stretched, absf(points[i].distance_to(hand) - BodyModel.FOREARM))
		_check("%s: hands lie on the floor, not in it" % pose, lowest > 0.02 and highest < 0.30, "%.2f to %.2f m" % [lowest, highest])
		if pose in ["dead_book", "dead_star", "dead_bola"]:
			var dropped := (body.get(&"_weapons") as Array)[0] as Node3D
			_check("%s: it lies on the floor" % pose, dropped != null and dropped.global_position.y > 0.0 and dropped.global_position.y < 0.06, dropped)
		_check("%s: arms are whole" % pose, stretched < 0.06, stretched)
		if Pictures.POSES[pose].get("kit", -1) in NewGunsView.KITS:
			var dropped := (body.get(&"_weapons") as Array).filter(func(one: Node3D) -> bool: return one != null)
			var resting := dropped.all(func(one: Node3D) -> bool: return one.global_position.y > 0.0 and one.global_position.y < 0.3)
			_check("%s: what was in the hands lies there too" % pose, dropped.size() == (2 if pose == "dead_uzis" else 1) and resting, dropped.size())
		body.free()


## Fire and cords come and go with the simulation, for everybody who sees them.
func _effects() -> void:
	# An onlooker sees somebody else.
	var other := await _show("rifle")
	var body := _body(other).get_parent()
	var fire := body.find_children("*", "BurnView", true, false)[0] as BurnView
	var cords := body.find_children("*", "WrapView", true, false)[0] as WrapView
	_check("nothing is there before", not fire.is_lit() and not cords.is_shown(), "")
	await _hurt(other, 3)
	_check("others see the fire and the cords", fire.is_lit() and cords.is_shown(), "%s %s" % [fire.is_lit(), cords.is_shown()])
	_check("their legs are held together", _body(other).tied == 1.0, _body(other).tied)
	other.health.burn_ticks = 0
	other.abilities.data.bola_ticks = 0
	await _wait(60)
	_check("both end by themselves", not fire.is_lit() and not cords.is_shown() and _body(other).tied == 0.0, "%s %s" % [fire.is_lit(), cords.is_shown()])
	await _hurt(other, 3)
	other.health.current = 0.0
	other.health.died.emit()
	await _wait(3)
	_check("and with death", not fire.is_lit() and not cords.is_shown(), "%s %s" % [fire.is_lit(), cords.is_shown()])
	other.health.reset(5.0)
	other.health.put_out()
	other.abilities.reset()
	await _wait(30)
	_check("a new life starts without them", not fire.is_lit() and not cords.is_shown(), "%s %s" % [fire.is_lit(), cords.is_shown()])
	# The one it happens to.
	await _flat_world()
	var burn := BurnScreen.new()
	var sign := TiedSign.new()
	for one: Control in [burn, sign]:
		one.set(&"player", _player)
		one.size = Vector2(1920, 1080)
		root.add_child(one)
	_player.health.reset(5.0)
	await _wait(3)
	_check("your screen is clear", not burn.visible and not sign.visible, "")
	await _hurt(_player, 20)
	_check("you see that you burn and are tied", burn.visible and sign.visible, "%s %s" % [burn.visible, sign.visible])
	_check("the middle of the screen stays clear", BurnScreen.REACH.x < 0.15 and BurnScreen.REACH.y + BurnScreen.REACH.z < 0.25, BurnScreen.REACH)
	_player.health.current = 0.0
	await _wait(2)
	_check("death clears the screen", not burn.visible and not sign.visible, "%s %s" % [burn.visible, sign.visible])
	_player.health.reset(5.0)
	_player.health.put_out()
	_player.abilities.reset()
	await _wait(30)
	_check("and a new life keeps it clear", not burn.visible and not sign.visible, "%s %s" % [burn.visible, sign.visible])
	await _hurt(_player, 20)
	_player.health.burn_ticks = 0
	_player.abilities.data.bola_ticks = 0
	await _wait(90)
	_check("both go when it is over", not burn.visible and not sign.visible, "%s %s" % [burn.visible, sign.visible])
	burn.free()
	sign.free()
	# A dummy burns too.
	var dummy := (load("res://world/target_dummy.tscn") as PackedScene).instantiate() as TargetDummy
	_world.add_child(dummy)
	await _wait(3)
	var flames := dummy.find_children("*", "BurnView", true, false)[0] as BurnView
	var before := flames.is_lit()
	dummy.health.burn_ticks = 60
	await _wait(3)
	_check("a dummy burns as well", not before and flames.is_lit(), flames.is_lit())


## Burning and caught, without moving on in time.
func _hurt(who: Player, frames: int) -> void:
	for i: int in frames:
		who.health.burn_ticks = 100
		who.abilities.data.bola_ticks = 60
		await process_frame


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
