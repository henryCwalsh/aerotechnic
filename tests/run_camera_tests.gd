extends GameTest
## Checks the shakes, pushes and head bob of the first-person view.
## Groups: aim still rates limits new


func _groups() -> Dictionary[String, Callable]:
	return {"aim": _aim, "still": _still, "rates": _rates, "limits": _limits, "new": _new_guns}


func _view() -> PlayerView:
	return _player.get_node(^"PlayerView")


## Everything that can happen, all at once.
func _everything() -> void:
	var weapons := _player.weapons
	var shot := ShotResult.new()
	weapons.fired.emit(shot)
	var none: Array[ShotResult] = []
	weapons.volley_fired.emit(none)
	weapons.flint_fired.emit()
	weapons.bolt_cast.emit(shot)
	weapons.projectile_launched.emit(ProjectileData.Kind.SHURIKEN)
	weapons.projectile_launched.emit(ProjectileData.Kind.BOLA)
	_player.abilities.legs_wrapped.emit()
	_player.health.burn_changed.emit(true)
	weapons.bullet_blocked.emit()
	weapons.block_broken.emit()
	_player.health.damaged.emit(5.0)
	_player.abilities.grapple_hit.emit()
	_player.abilities.wall_kicked.emit(Vector3.RIGHT)
	_player.abilities.pounded.emit(_player.global_position, false, false)
	_player.abilities.satchel_exploded.emit(_player.global_position + Vector3(2, 0, 0), false, false)


func _aim() -> void:
	await _flat_world()
	_player.add_to_group(&"local_player")
	GameSettings.slide(GameSettings.CAMERA_SHAKE, 100.0)
	await process_frame
	_everything()
	var worst := 0.0
	var moved := 0.0
	var rolled := 0.0
	for i: int in 30:
		_view()._process(1.0 / 60.0)
		var recoil := _player.weapons.data.recoil
		var way := Vector3.FORWARD.rotated(Vector3.RIGHT, _player.input.pitch + recoil.y).rotated(Vector3.UP, _player.input.yaw + recoil.x)
		worst = maxf(worst, (-_view().global_basis.z).angle_to(way))
		moved = maxf(moved, _view().feel.place.length())
		rolled = maxf(rolled, absf(_view().rotation.z))
	_check("nothing turns where you aim", worst < 0.001, "%.5f degrees" % rad_to_deg(worst))
	_check("but it does shake", moved > 0.005 and rolled > 0.005, "%.1f cm, %.1f degrees" % [moved * 100.0, rad_to_deg(rolled)])
	_check("and never far from the eye", moved < 0.065, "%.1f cm" % (moved * 100.0))
	for i: int in 180:
		_view()._process(1.0 / 60.0)
	var feel := _view().feel
	_check("it settles to exactly nothing", feel.place == Vector3.ZERO and feel.roll == 0.0 and feel.opened == 0.0,
			"%s %s %s" % [feel.place, feel.roll, feel.opened])


func _still() -> void:
	await _flat_world()
	_player.add_to_group(&"local_player")
	GameSettings.slide(GameSettings.CAMERA_SHAKE, 0.0)
	GameSettings.turn(GameSettings.HEAD_BOB, false)
	GameSettings.turn(GameSettings.SPEED_VIEW, false)
	for i: int in 60:
		_view()._process(1.0 / 60.0)
	var place := _view().global_position
	_everything()
	var worst := 0.0
	var opened := 0.0
	for i: int in 30:
		_view()._process(1.0 / 60.0)
		worst = maxf(worst, maxf(absf(_view().rotation.z), Vector2(_view().global_position.x, _view().global_position.z).distance_to(Vector2(place.x, place.z))))
		opened = maxf(opened, absf((_view().get_node(^"Camera3D") as Camera3D).fov - _view().base_view()))
	_check("0% keeps the view still", worst < 0.0001, worst)
	_check("and the view does not open", opened < 0.01, opened)
	GameSettings.slide(GameSettings.CAMERA_SHAKE, 100.0)
	GameSettings.turn(GameSettings.HEAD_BOB, true)
	GameSettings.turn(GameSettings.SPEED_VIEW, true)


## The same after the same time, whatever the frame rate.
func _rates() -> void:
	var ends: Array[Array] = []
	for rate: int in [30, 60, 240]:
		var feel := CameraFeel.new()
		feel.push(Vector3.BACK * 0.01)
		feel.open(5.0)
		feel.shake(0.8)
		var most := 0.0
		for i: int in roundi(rate * 0.1):
			feel.update(1.0 / rate, 1.0)
			most = maxf(most, feel._push.length())
		ends.append([feel._push.z, feel._open, feel.trauma, most])
	var first: Array = ends[0]
	var same := true
	for end: Array in ends:
		same = same and absf(end[0] - first[0]) < 0.00001 and absf(end[1] - first[1]) < 0.001 and absf(end[2] - first[2]) < 0.001
	_check("the same at 30, 60 and 240 frames per second", same, ends)
	_check("a push goes as far as it says", absf(ends[2][3] - 0.01) < 0.0005, ends[2][3])


func _limits() -> void:
	var feel := CameraFeel.new()
	for i: int in 40:
		feel.shake(CameraFeel.tuning.rifle, CameraFeel.tuning.rifle_most)
	_check("holding the trigger never builds up a strong shake", feel.trauma <= CameraFeel.tuning.rifle_most, feel.trauma)
	feel.shake(0.6)
	var before := feel.trauma
	feel.shake(CameraFeel.tuning.rifle, CameraFeel.tuning.rifle_most)
	_check("and a small shake does not cut a big one short", feel.trauma == before, feel.trauma)
	await _flat_world()
	await process_frame
	_view().is_remote = true
	_everything()
	_view()._process(1.0 / 60.0)
	_check("others' views stay plain", _view().feel.place == Vector3.ZERO, _view().feel.place)


## Each of the new guns shakes the view, and none of them turns the aim with it.
func _new_guns() -> void:
	await _flat_world()
	_player.add_to_group(&"local_player")
	GameSettings.slide(GameSettings.CAMERA_SHAKE, 100.0)
	await process_frame
	var felt: Dictionary[int, float] = {}
	for kit: int in NewGunsView.KITS:
		var feel := _view().feel
		feel.trauma = 0.0
		_player.weapons.data.kit = kit
		_player.weapons.fired.emit(ShotResult.new())
		felt[kit] = feel.trauma
		for i: int in 20 if kit == WeaponHolder.Kit.UZIS else 0:
			_player.weapons.fired.emit(ShotResult.new())
		if kit == WeaponHolder.Kit.UZIS:
			_check("holding the trigger of the pair never builds up a strong shake", feel.trauma <= CameraFeel.tuning.uzis_most, feel.trauma)
		var worst := 0.0
		for i: int in 30:
			_view()._process(1.0 / 60.0)
			var recoil := _player.weapons.data.recoil
			var way := Vector3.FORWARD.rotated(Vector3.RIGHT, _player.input.pitch + recoil.y).rotated(Vector3.UP, _player.input.yaw + recoil.x)
			worst = maxf(worst, (-_view().global_basis.z).angle_to(way))
		_check("%s: a shot shakes, and does not turn where you aim" % WeaponHolder.Kit.find_key(kit), felt[kit] > 0.0 and worst < 0.001, worst)
	_check("the railgun is felt the most and the pair the least", felt[WeaponHolder.Kit.RAILGUN] > felt[WeaponHolder.Kit.DEAGLE]
			and felt[WeaponHolder.Kit.UZIS] < felt[WeaponHolder.Kit.DEAGLE], felt)
