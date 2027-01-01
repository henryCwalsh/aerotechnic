extends GameTest
## Checks how the hands hold things and how the fingers move. Only looks.
## Groups: poses fingers trigger reload new magic cost

const FIRE: int = InputCommand.Action.FIRE


func _groups() -> Dictionary[String, Callable]:
	return {"poses": _poses, "fingers": _fingers, "trigger": _trigger, "reload": _reload, "new": _new_guns, "magic": _magic, "cost": _cost}


func _arms() -> ArmView:
	return _player.get_node(^"PlayerView/Camera3D/Arms")


## Every grip that is drawn has a shape of the glove and a looser version.
func _poses() -> void:
	await _range(20.0)
	var arms := _arms()
	var left: Dictionary[StringName, ArmPose] = arms.left_poses.duplicate()
	left[&"magazine"] = ReloadMotion.ON_MAGAZINE
	left[&"bolt"] = ReloadMotion.ON_BOLT
	left[&"shell"] = ReloadMotion.ON_SHELL
	left[&"ledge"] = ClimbMotion.ON_LEDGE
	left[&"fist"] = ArmView.FIST
	for arm: Skeleton3D in [arms._right, arms._left]:
		var poses := arms.right_poses if arm == arms._right else left
		var mesh := arm.get_child(0) as MeshInstance3D
		var missing: Array[StringName] = []
		var furthest := 0.0
		for grip: StringName in poses:
			var pose := poses[grip]
			if mesh.find_blend_shape_by_name(grip) < 0 or pose.turns.size() < 15 or pose.loose.size() != pose.turns.size():
				missing.append(grip)
			for bone: String in pose.loose:
				furthest = maxf(furthest, rad_to_deg(pose.loose[bone].angle_to(pose.turns[bone])))
		_check("%s: every grip has its shape and its loose version" % arm.get_parent().name, missing.is_empty(), missing)
		_check("%s: at ease is close to the grip" % arm.get_parent().name, furthest > 3.0 and furthest < 32.0, "%.0f degrees" % furthest)
	_check("the rifle grip knows the pulled trigger", not arms.right_poses[&"rifle"].squeeze.is_empty(), "")


## The bones end up where the pose says, through all the steps in between.
func _fingers() -> void:
	await _range(20.0)
	var arms := _arms()
	arms.set_process(false)
	var fingers := arms._right_fingers
	for grip: StringName in arms.right_poses:
		_hold(fingers, arms.right_poses[grip], grip)
		_check("%s: a tight hand has exactly the solved grip" % grip, _off(arms._right, arms.right_poses[grip].turns) < 0.2, _off(arms._right, arms.right_poses[grip].turns))
	# Taking hold of something: open first, and closed soon after.
	var pose := arms.right_poses[&"katana"]
	fingers.take_hold()
	var before := 1000.0
	var backwards := 0.0
	var first := 0.0
	for frame: int in 60:
		_hold(fingers, pose, &"katana", 1.0 / 60.0)
		var off := _off(arms._right, pose.turns)
		if frame == 0:
			first = off
		backwards = maxf(backwards, off - before)
		before = off
	_check("the fingers close around a new weapon", first > 15.0 and before < 0.2 and backwards < 0.5, "%.0f to %.1f degrees" % [first, before])
	# At ease they move, but hardly.
	var last: Array[Quaternion] = []
	var fastest := 0.0
	var moved := 0.0
	for frame: int in 60 * 30:
		fingers.start(pose, &"katana")
		fingers.settle(0.0, 0.0, true, 1.0 / 60.0)
		fingers.finish()
		for i: int in fingers._bones.size():
			var now := arms._right.get_bone_pose_rotation(fingers._bones[i])
			if frame > 60:
				fastest = maxf(fastest, rad_to_deg(now.angle_to(last[i])) * 60.0)
				moved += now.angle_to(last[i])
			if frame == 0 or last.size() <= i:
				last.append(now)
			last[i] = now
	_check("idle fingers move, slowly", moved > 0.1 and fastest < 90.0, "at most %.0f degrees a second" % fastest)
	arms.set_process(true)


func _hold(fingers: HandFingers, pose: ArmPose, grip: StringName, delta: float = 1.0) -> void:
	fingers.tension = 1.0
	fingers.start(pose, grip)
	fingers.settle(1.0, 0.0, false, delta)
	fingers.finish()


## Furthest a finger bone is from where these turns put it, in degrees.
func _off(arm: Skeleton3D, turns: Dictionary[String, Quaternion]) -> float:
	var worst := 0.0
	for name: String in turns:
		var bone := arm.find_bone(name)
		var wanted := Basis(turns[name]) * arm.get_bone_global_rest(bone).basis
		worst = maxf(worst, rad_to_deg(wanted.get_rotation_quaternion().angle_to(arm.get_bone_global_pose(bone).basis.get_rotation_quaternion())))
	return worst


func _trigger() -> void:
	await _range(20.0)
	_steps(40, NONE)
	await _frames(60)
	var fingers := _arms()._right_fingers
	var before := fingers.squeeze
	_step(NONE, FIRE)
	var most := 0.0
	for i: int in 6:
		await process_frame
		most = maxf(most, fingers.squeeze)
	_step(NONE)
	await _frames(60)
	_check("the finger pulls the trigger and lets go", before == 0.0 and most > 0.5 and fingers.squeeze < 0.02, "%.2f, %.2f, %.2f" % [before, most, fingers.squeeze])


## While the magazine is out, it is in the hand and the fingers are closed.
func _reload() -> void:
	var motion := ReloadMotion.new()
	var worst := 0.0
	var opened := 0.0
	for i: int in 101:
		motion.update(i / 100.0, ReloadMotion.Way.MAGAZINE)
		opened = maxf(opened, motion.open)
		if motion.magazine.length() > 0.002 and i > 20 and i < 56:
			worst = maxf(worst, motion.open)
	_check("the hand opens for the magazine and closes around it", opened > 0.9 and worst < 0.15, "%.2f, %.2f" % [opened, worst])
	_check("open stays between 0 and 1", opened <= 1.001, opened)
	# Three shells, then the hand goes back. And cut short at every moment, and
	# started again right after: nothing ever jumps.
	var fastest := 0.0
	var cuts := 0.0
	for cut: int in range(0, 64, 3):
		motion = ReloadMotion.new()
		motion.update(-1.0, ReloadMotion.Way.SHELLS, 1.0 / 60.0)
		var place := motion.hand.origin * motion.grab
		for i: int in 110:
			var loads := i < cut or i > cut + 4 and i < cut + 30
			motion.update(fposmod(i if i < cut else i - cut - 5, 21.0) / 21.0 if loads else -1.0, ReloadMotion.Way.SHELLS, 1.0 / 60.0)
			if motion.grab > 0.0 and i > 0:
				cuts = maxf(cuts, motion.hand.origin.distance_to(place) * motion.grab)
			place = motion.hand.origin
			fastest = maxf(fastest, motion.open)
		_check("cut after %d ticks, the hand gets back to the pump" % cut, motion.grab == 0.0 and motion.tilt == 0.0 and not motion.shell_shown, motion.grab)
	_check("the hand never jumps", cuts < 0.09, "%.3f m in a frame" % cuts)
	_check("open stays between 0 and 1 with shells", fastest <= 1.001, fastest)


## The two pistols, the railgun and the pair. Their left hands have no shape of the glove.
func _new_guns() -> void:
	for pose: ArmPose in [NewGunsView.LEFT_SUPPORT, NewGunsView.LEFT_UZI, NewGunReload.ON_PISTOL_MAGAZINE, NewGunReload.ON_BULLET]:
		var furthest := 0.0
		for bone: String in pose.loose:
			furthest = maxf(furthest, rad_to_deg(pose.loose[bone].angle_to(pose.turns[bone])))
		_check("%s has every finger and a looser version close to it" % pose.resource_path.get_file(),
				pose.turns.size() >= 15 and pose.loose.size() == pose.turns.size() and furthest > 3.0 and furthest < 32.0, "%.0f degrees" % furthest)
	_check("the left machine pistol knows the pulled trigger", not NewGunsView.LEFT_UZI.squeeze.is_empty(), "")
	for kit: int in NewGunsView.KITS:
		await _take_gun(kit)
		var title := WeaponHolder.Kit.find_key(kit) as String
		var guns: NewGunsView = _player.get_node(^"PlayerView/Camera3D/WeaponView/NewGuns")
		var held := guns.held()
		_check("%s: it is in the hands, and nothing else is" % title, held.size() == (2 if kit == WeaponHolder.Kit.UZIS else 1)
				and not _player.get_node(^"PlayerView/Camera3D/WeaponView/Gun").visible, held.size())
		_check("%s: both hands are on it" % title, _slip(guns) < 0.004, "%.4f m" % _slip(guns))
		if kit != WeaponHolder.Kit.RAILGUN:
			_player.weapons.data.recoil = Vector2.ZERO
			_step(NONE, FIRE)
			await _frames(2)
			_check("%s: both hands stay on it while it kicks" % title, _slip(guns) < 0.004 and guns._kick(0) + guns._kick(1) > 0.2, "%.4f m" % _slip(guns))
		await _reload_one(kit, title, guns)


func _take_gun(kit: int) -> void:
	await _range(20.0)
	var build := AvatarBuild.new()
	build.kits = [kit, WeaponHolder.Kit.SWORD] as Array[int]
	_player.use_build(build)
	_step(NONE, Classes.LOADOUT_ACTIONS[Classes.AVATAR])
	_player.use_build(build)
	_step(NONE)
	_step(NONE, WeaponHolder.TAKE_ACTIONS.find_key(kit))
	_steps(50, NONE)
	await _frames(90)


## How far the hands are from where the poses put them on the gun.
func _slip(guns: NewGunsView) -> float:
	var arms := _arms()
	var left := guns.left_model() if guns.kit == WeaponHolder.Kit.UZIS else guns.model()
	var right := (guns.model().global_transform * NewGunsView.RIGHT.hand).origin
	return maxf(arms._right.global_position.distance_to(right),
			arms._left.global_position.distance_to((left.global_transform * NewGunsView.left_pose(guns.kit).hand).origin))


## Nothing jumps, and everything is back in its place at the end.
func _reload_one(kit: int, title: String, guns: NewGunsView) -> void:
	var motion := ReloadMotion.new()
	var parts := NewGunReload.new()
	var last := Vector3.ZERO
	var jump := 0.0
	var clicks := 0
	for i: int in 401:
		parts.update(motion, kit, i / 400.0, true)
		if motion.grab > 0.5 and last:
			jump = maxf(jump, last.distance_to(motion.hand.origin))
		last = motion.hand.origin if motion.grab > 0.5 else Vector3.ZERO
		_check_quietly(motion.open <= 1.001 and motion.open >= 0.0 and motion.grab <= 1.001, title)
		clicks = maxi(clicks, parts.clicks)
	_check("%s: the left hand moves without a jump" % title, jump < 0.03, "%.3f m" % jump)
	_check("%s: everything is back at the end of a reload" % title, motion.tilt < 0.001 and motion.grab < 0.001 and parts.magazine.length() < 0.001
			and parts.barrel < 0.001 and parts.lever < 0.001 and parts.held_back < 0.001 and parts.lowered + parts.tipped < 0.001 and parts.magazine_shown, "")
	_check("%s: every click has its sound" % title, clicks == (guns._clicking[kit] as Array).size(), clicks)


func _check_quietly(passed: bool, title: String) -> void:
	if not passed:
		_check("%s: open and grab stay between 0 and 1" % title, false, "")


## The book, the star and the bola say themselves where the hands go.
func _magic() -> void:
	await _range(20.0)
	var arms := _arms()
	var weapon := _player.get_node(^"PlayerView/Camera3D/WeaponView") as WeaponView
	for line: Array in [[MagicView.CUPPED, true], [MagicView.THROWN, true], [MagicView.LEFT, false], [ThrownView.STAR_HOLD, true], [ThrownView.BOLA_HOLD, true]]:
		var pose := line[0] as ArmPose
		var title := pose.resource_path.get_file()
		_check("%s: whole, with a loose version" % title, pose.turns.size() >= 15 and pose.loose.size() == pose.turns.size(), pose.turns.size())
		arms.set_process(false)
		_hold(arms._right_fingers if line[1] else arms._left_fingers, pose, &"")
		var off := _off(arms._right if line[1] else arms._left, pose.turns)
		_check("%s: a tight hand has exactly the solved grip" % title, off < 0.2, off)
		arms.set_process(true)
	for kit: int in [WeaponHolder.Kit.GRIMOIRE, WeaponHolder.Kit.SHURIKEN, WeaponHolder.Kit.BOLA]:
		var build := _player.build.copy()
		build.kits = [WeaponHolder.Kit.GUN, kit] as Array[int]
		_player.use_build(build)
		_player.weapons.data.kit = kit
		_player.weapons.data.swap_ticks = 0
		for i: int in 90:
			_step(NONE)
			await process_frame
		var thing: Node3D = weapon.grimoire.book if kit == WeaponHolder.Kit.GRIMOIRE else weapon.thrown.star if kit == WeaponHolder.Kit.SHURIKEN else weapon.thrown.bola
		var hand := arms._left if kit == WeaponHolder.Kit.GRIMOIRE else arms._right
		var away := (hand.global_transform * HandsView.PALM).distance_to(thing.global_position)
		_check("kit %d: in the hand and seen" % kit, thing.is_visible_in_tree() and away < 0.14, "%.3f m" % away)
		_check("kit %d: no other weapon is seen" % kit, weapon.grimoire.visible == (kit == WeaponHolder.Kit.GRIMOIRE)
				and weapon.thrown.visible == (kit != WeaponHolder.Kit.GRIMOIRE) and not weapon.pen.visible, "")
		var from := Time.get_ticks_usec()
		for i: int in 1000:
			arms._process(1.0 / 144.0)
			weapon._process(1.0 / 144.0)
		var each := (Time.get_ticks_usec() - from) / 1000.0
		_check("kit %d: hands and weapon take well under a tenth of a frame" % kit, each < 600.0, "%.0f us" % each)


func _cost() -> void:
	await _range(20.0)
	await _frames(30)
	var arms := _arms()
	var from := Time.get_ticks_usec()
	for i: int in 2000:
		arms._process(1.0 / 144.0)
	var each := (Time.get_ticks_usec() - from) / 2000.0
	_check("both arms take well under a tenth of a frame at 144 fps", each < 600.0, "%.0f us" % each)
	await _take_gun(WeaponHolder.Kit.UZIS)
	var guns: NewGunsView = _player.get_node(^"PlayerView/Camera3D/WeaponView/NewGuns")
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	from = Time.get_ticks_usec()
	for i: int in 2000:
		guns.pose(1.0 / 144.0)
	each = (Time.get_ticks_usec() - from) / 2000.0
	_check("the pair of machine pistols takes hardly any time", each < 200.0, "%.0f us" % each)
	nodes = guns.find_children("*", "", true, false).size()
	_steps(60, NONE, FIRE)
	_check("and a second of fire adds nothing to it", guns.find_children("*", "", true, false).size() == nodes, nodes)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
