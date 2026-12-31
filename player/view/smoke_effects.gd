class_name SmokeEffects
## Smoke and ash of a cigarette. Visual only.

const BREATH_TIME: float = 1.2
## Seen on others it is small, thin and short, or it would be cover.
const OTHER_BREATH_TIME: float = 0.8
const BREATH_PUFFS: int = 12
const WISP_PUFFS: int = 40
const WISP_TIME: float = 0.9
const ASH_SOUND: String = "res://audio/ash_fall.wav"

## Every effect of a kind shares one mesh and one material.
static var _puff: Mesh = _shape(QuadMesh.new(), preload("res://player/view/smoke_puff.gdshader"))
static var _heap: Mesh = _shape(_half_ball(), preload("res://player/view/smoke_heap.gdshader"))
static var _cloud: MultiMesh = _puffs(_shape(QuadMesh.new(), preload("res://player/view/smoke_cloud.gdshader")), BREATH_PUFFS)
static var _small_cloud: MultiMesh = _puffs(_shape(QuadMesh.new(), preload("res://player/view/smoke_breath.gdshader")), 1)
static var _thread: Mesh = _shape(QuadMesh.new(), preload("res://player/view/smoke_wisp.gdshader"))
static var _rising: ParticleProcessMaterial = _rise()
static var _ash_sound: AudioStream = load(ASH_SOUND) if ResourceLoader.exists(ASH_SOUND) else null


## Copies of pieces hang for a blink, snap apart, fall and crumble on the floor.
## from is at the lips end. The originals are left alone.
static func drop_ash(from: Node3D, pieces: Array[MeshInstance3D], velocity: Vector3) -> void:
	if pieces.is_empty() or not from.is_inside_tree():
		return
	var ash := Ash.new()
	_home(from).add_child(ash)
	ash.take(from, pieces, velocity)


## One big breath of smoke along -Z of mouth.
static func exhale(from: Node3D, mouth: Transform3D, first_person: bool) -> void:
	if not from.is_inside_tree():
		return
	var breath := Breath.new()
	breath.multimesh = _cloud if first_person else _small_cloud
	breath.custom_aabb = AABB(Vector3(-1.6, -1.6, -2.6), Vector3(3.2, 3.2, 3.2))
	breath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_home(from).add_child(breath)
	breath.global_transform = mouth.orthonormalized()
	breath.set_instance_shader_parameter(&"seed", randf() * 10.0)
	if first_person:
		breath.follow(from, BREATH_TIME, true)
	else:
		# The hand goes down right after, and must not take the smoke with it.
		var smoker := from.owner as Node3D
		breath.follow(smoker if smoker else from, OTHER_BREATH_TIME, false)


## A thin thread of smoke. Put it on the ember, and call set_strength.
static func tip_smoke() -> Node3D:
	var wisp := Wisp.new()
	wisp.amount = WISP_PUFFS
	wisp.lifetime = WISP_TIME
	wisp.local_coords = false
	wisp.fixed_fps = 0
	wisp.process_material = _rising
	wisp.draw_pass_1 = _thread
	wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wisp.visibility_aabb = AABB(Vector3(-2.0, -1.0, -2.0), Vector3(4.0, 3.0, 4.0))
	wisp.set_strength(0.0)
	return wisp


## The world keeps it, not the one who smokes.
static func _home(from: Node3D) -> Node:
	var scene := from.get_tree().current_scene
	return scene if scene else from.get_tree().root


static func _half_ball() -> SphereMesh:
	var ball := SphereMesh.new()
	ball.is_hemisphere = true
	ball.radius = 1.0
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 4
	return ball


static func _puffs(mesh: Mesh, count: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = count
	for i: int in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	return many


static func _rise() -> ParticleProcessMaterial:
	var rise := ParticleProcessMaterial.new()
	rise.direction = Vector3.UP
	rise.spread = 3.0
	rise.initial_velocity_min = 0.26
	rise.initial_velocity_max = 0.30
	rise.gravity = Vector3.ZERO
	# Smoke drifts along with a runner, or it would be a row of dots.
	rise.inherit_velocity_ratio = 0.95
	return rise


static func _shape(mesh: PrimitiveMesh, shader: Shader) -> Mesh:
	var material := ShaderMaterial.new()
	material.shader = shader
	mesh.material = material
	return mesh


## Smoke from the ember. The puffs stay where they are in the world.
class Wisp extends GPUParticles3D:
	## 0 is off, 1 is heavy.
	func set_strength(share: float) -> void:
		share = clampf(share, 0.0, 1.0)
		emitting = share > 0.01
		if emitting:
			set_instance_shader_parameter(&"strength", share)


## Smoke that was breathed out. Moves itself in the shader.
class Breath extends MultiMeshInstance3D:
	var _age: float = 0.0
	var _from: Node3D
	var _was: Vector3
	var _time: float
	var _left_behind: bool

	## It takes on some of the speed of whoever breathed it out.
	## left_behind: less and less of it.
	func follow(from: Node3D, time: float, left_behind: bool) -> void:
		_from = from
		_was = from.global_position
		_time = time
		_left_behind = left_behind

	func _process(delta: float) -> void:
		_age += delta / _time
		if _age >= 1.0:
			queue_free()
			return
		set_instance_shader_parameter(&"age", _age)
		if is_instance_valid(_from) and _from.is_inside_tree():
			var now := _from.global_position
			# A jump that far is a respawn.
			if now.distance_squared_to(_was) < 4.0:
				global_position += (now - _was) * (1.0 - smoothstep(0.3, 1.0, _age) if _left_behind else 0.95)
			_was = now


## Pieces of ash on their way down. Where each one lands is found once, when it
## lets go; after that everything follows from the time.
class Ash extends Node3D:
	const HANG: float = 0.20
	## Between one piece letting go and the next, the tip first.
	const GAP: float = 0.045
	const GRAVITY: float = 11.0
	const GROW: float = 2.5
	const GROW_TIME: float = 0.4
	## How far the tip has bent down when the column snaps.
	const DROOP: float = 1.1
	const DEEPEST: float = 30.0
	const STEP: float = 1.0 / 15.0
	const HOP_TIME: float = 0.20
	const HOP_HEIGHT: float = 0.055
	const CRUMBLE_TIME: float = 0.10
	const PUFF_TIME: float = 0.65
	const PUFF_SIZE: float = 0.34
	const HEAP_TIME: float = 2.0
	const HEAP_SIZE: Vector3 = Vector3(0.065, 0.032, 0.065)
	const MOST_SOUNDS: int = 3
	## Without a floor they shrink away after this long.
	const LOST_TIME: float = 1.0

	var _age: float = 0.0
	var _velocity: Vector3
	var _copies: Array[MeshInstance3D] = []
	var _puffs: Array[MeshInstance3D] = []
	var _heaps: Array[MeshInstance3D] = []
	var _first: Array[Transform3D] = []
	## Where and when each let go, and with which speed.
	var _start: Array[Transform3D] = []
	var _speeds: PackedVector3Array = []
	var _spins: PackedVector3Array = []
	## Seconds in the air until the floor. Below 0 is still hanging, INF is no floor.
	var _air: PackedFloat32Array = []
	## Seconds until a wall stops it from going sideways.
	var _wall: PackedFloat32Array = []
	var _floors: PackedVector3Array = []
	var _normals: PackedVector3Array = []
	var _bend_axis: Vector3
	var _long: Vector3
	var _thick: float
	var _sounds: int = 0
	var _landed: int = 0

	func take(from: Node3D, pieces: Array[MeshInstance3D], velocity: Vector3) -> void:
		_velocity = velocity
		# The tip comes last.
		var lips := from.global_position
		if lips.distance_squared_to(pieces[0].global_position) > lips.distance_squared_to(pieces[-1].global_position):
			pieces = pieces.duplicate()
			pieces.reverse()
		for piece: MeshInstance3D in pieces:
			var copy := piece.duplicate(0) as MeshInstance3D
			for child: Node in copy.get_children():
				child.free()
			copy.visible = true
			add_child(copy)
			copy.global_transform = piece.global_transform
			_copies.append(copy)
			_first.append(piece.global_transform)
		WorldLook.apply(self)
		for copy: MeshInstance3D in _copies:
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var count := pieces.size()
		_start = _first.duplicate()
		_speeds.resize(count)
		_spins.resize(count)
		_wall.resize(count)
		_floors.resize(count)
		_normals.resize(count)
		_air.resize(count)
		_air.fill(-1.0)
		_puffs.resize(count)
		_heaps.resize(count)
		var box := pieces[0].get_aabb()
		_long = box.get_longest_axis()
		_thick = box.get_shortest_axis_size() * 0.5 * _first[0].basis.get_scale().x
		var along := _first[-1].origin - _first[0].origin
		_bend_axis = along.cross(Vector3.DOWN)
		_bend_axis = _bend_axis.normalized() if _bend_axis.length() > 0.002 else Vector3.ZERO
		_keep_out_of_wall(from)

	## Up close, the cigarette can reach into a wall.
	func _keep_out_of_wall(from: Node3D) -> void:
		var eye := from.global_position
		var tip := _first[-1].origin
		eye.y = tip.y
		var hit := _look(eye, tip)
		if hit.is_empty():
			return
		var back: Vector3 = hit.position - tip + (hit.normal as Vector3) * 0.03
		for i: int in _first.size():
			_first[i].origin += back

	func _process(delta: float) -> void:
		_age += delta
		var count := _copies.size()
		var busy := false
		var hang := _velocity * _age
		var bend := DROOP * pow(minf(_age / HANG, 1.0), 2.0) + 0.05 * sin(_age * 55.0)
		var at := _first[0].origin
		for i: int in count:
			if _air[i] < 0.0:
				# Bends more and more towards the tip.
				var turn := bend * float(i + 1) / count
				var bent := Basis(_bend_axis, turn) if _bend_axis != Vector3.ZERO else Basis.IDENTITY
				if i > 0:
					at += bent * (_first[i].origin - _first[i - 1].origin)
				_copies[i].global_transform = Transform3D(bent * _first[i].basis, at + hang)
				if _age >= _lets_go(i):
					_let_go(i)
				busy = true
			elif _draw_piece(i, _age - _lets_go(i)):
				busy = true
		if not busy:
			queue_free()

	func _lets_go(i: int) -> float:
		return HANG + GAP * (_copies.size() - 1 - i)

	func _let_go(i: int) -> void:
		_start[i] = _copies[i].global_transform
		_speeds[i] = _velocity + Vector3(randf_range(-0.09, 0.09), randf_range(0.1, 0.4), randf_range(-0.09, 0.09))
		_spins[i] = Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)).normalized() * randf_range(8.0, 15.0)
		_wall[i] = INF
		_air[i] = INF
		# While it hung there it may have been carried into a wall.
		var passed := _look(_first[i].origin, _start[i].origin)
		if not passed.is_empty():
			_start[i].origin = passed.position + (passed.normal as Vector3) * 0.03
			if absf((passed.normal as Vector3).y) < 0.35:
				_wall[i] = 0.0
				_start[i].origin += (passed.normal as Vector3).cross(Vector3.UP) * randf_range(-0.05, 0.05)
		var before := _start[i].origin
		var time := 0.0
		while before.y > _start[i].origin.y - DEEPEST:
			var next := _fly(i, time + STEP)
			var hit := _look(before, next)
			if hit.is_empty():
				time += STEP
				before = next
				continue
			var spot: Vector3 = hit.position
			var normal: Vector3 = hit.normal
			var when := time + STEP * before.distance_to(spot) / maxf(before.distance_to(next), 0.0001)
			if normal.y > 0.35:
				_air[i] = when
				_floors[i] = spot
				_normals[i] = normal
				return
			if _wall[i] < INF:
				return
			# Slides down the wall from here.
			_wall[i] = maxf(when - 0.02 / maxf(_velocity.length(), 0.02), 0.0)
			time = when
			before = _fly(i, time)

	func _fly(i: int, time: float) -> Vector3:
		var speed := _speeds[i]
		var sideways := minf(time, _wall[i])
		return _start[i].origin + Vector3(speed.x * sideways, speed.y * time - 0.5 * GRAVITY * time * time, speed.z * sideways)

	func _look(a: Vector3, b: Vector3) -> Dictionary:
		var ray := PhysicsRayQueryParameters3D.create(a, b, MovementMotor.WORLD_MASK)
		return get_world_3d().direct_space_state.intersect_ray(ray)

	## Returns false once nothing of it is left. time counts from letting go.
	func _draw_piece(i: int, time: float) -> bool:
		var size := lerpf(1.0, GROW, smoothstep(0.0, GROW_TIME, time))
		var spin := _spins[i]
		var turned := Basis(spin.normalized(), spin.length() * minf(time, _air[i])) * _start[i].basis
		var copy := _copies[i]
		if time < _air[i]:
			if _air[i] == INF:
				size *= 1.0 - smoothstep(LOST_TIME, LOST_TIME + 0.5, time)
				if size < 0.01:
					copy.visible = false
					return false
			copy.global_transform = Transform3D(turned.scaled(Vector3.ONE * size), _fly(i, time))
			return true
		var since := time - _air[i]
		var crumbled := (since - HOP_TIME) / CRUMBLE_TIME
		if copy.visible:
			if crumbled >= 1.0:
				copy.visible = false
			else:
				_draw_landed(i, since, crumbled, turned, size)
		if since >= HOP_TIME:
			if _heaps[i] == null:
				_crumble(i)
			_draw_remains(i, since - HOP_TIME)
		return since < HOP_TIME + HEAP_TIME

	## One small squashy hop, onto its side, then flat.
	func _draw_landed(i: int, since: float, crumbled: float, turned: Basis, size: float) -> void:
		var up := _normals[i]
		var hop := clampf(since / HOP_TIME, 0.0, 1.0)
		var way := (turned * _long).normalized()
		var flat := way.slide(up)
		if flat.length() > 0.05:
			var over := Quaternion(way, flat.normalized())
			turned = Basis(Quaternion.IDENTITY.slerp(over, hop)) * turned
		var tall := 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.35, hop)) + 0.25 * sin(hop * PI)
		if crumbled > 0.0:
			tall = lerpf(0.7, 0.15, crumbled)
		var wide := 1.0 / sqrt(tall)
		var height := _thick * size * tall + HOP_HEIGHT * 4.0 * hop * (1.0 - hop)
		_copies[i].global_transform = Transform3D(turned.scaled(Vector3.ONE * size).scaled(Vector3(wide, tall, wide)), _floors[i] + up * height)

	func _crumble(i: int) -> void:
		_puffs[i] = _add(SmokeEffects._puff)
		_puffs[i].global_transform = Transform3D(Basis.from_scale(Vector3.ONE * PUFF_SIZE * randf_range(0.8, 1.2)), _floors[i] + _normals[i] * 0.03)
		_heaps[i] = _add(SmokeEffects._heap)
		_landed += 1
		# The first, one in the middle and the last.
		var every := maxi(1, ceili(_copies.size() / float(MOST_SOUNDS)))
		if SmokeEffects._ash_sound and _sounds < MOST_SOUNDS and (_landed - 1) % every == 0:
			_sounds += 1
			var sound := AudioStreamPlayer3D.new()
			sound.stream = SmokeEffects._ash_sound
			sound.volume_db = -12.0
			sound.pitch_scale = randf_range(0.85, 1.2)
			sound.max_distance = 15.0
			sound.bus = Sounds.EFFECTS
			add_child(sound)
			sound.global_position = _floors[i]
			sound.play()

	func _draw_remains(i: int, since: float) -> void:
		var puff := _puffs[i]
		if puff.visible:
			puff.visible = since < PUFF_TIME
			puff.set_instance_shader_parameter(&"age", minf(since / PUFF_TIME, 1.0))
		var up := _normals[i]
		var gone := smoothstep(HEAP_TIME * 0.6, HEAP_TIME, since)
		var size := HEAP_SIZE * smoothstep(-0.03, 0.15, since)
		size.y *= 1.0 - 0.6 * gone
		var tilt := Basis(Quaternion(Vector3.UP, up))
		_heaps[i].global_transform = Transform3D(tilt * Basis.from_scale(size), _floors[i] + up * 0.001)
		_heaps[i].set_instance_shader_parameter(&"strength", 1.0 - gone)

	func _add(mesh: Mesh) -> MeshInstance3D:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		part.set_instance_shader_parameter(&"seed", randf() * 10.0)
		return part
