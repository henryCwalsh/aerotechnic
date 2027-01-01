extends GameTest
## Balls that fly around by themselves. See game_test.gd for how to run.

const HOOP_MAPS: Array[String] = ["skyring", "thornwick", "brutal"]


func _groups() -> Dictionary[String, Callable]:
	var all: Dictionary[String, Callable] = {}
	for title: String in HOOP_MAPS:
		all[title] = _fly.bind(title)
	return all


func _fly(title: String) -> void:
	var scene := (load("res://world/%s.tscn" % title) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	for i: int in 5:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var points := scene as MatchPoints
	if points == null:
		points = scene.find_children("*", "MatchPoints", true, false)[0]
	var map := FlightMap.new(points.core_start)
	var ticks := 0
	var slowest_tick := 0
	while not map.ready and ticks < 2000:
		var began := Time.get_ticks_usec()
		map.build(space)
		slowest_tick = maxi(slowest_tick, Time.get_ticks_usec() - began)
		ticks += 1
	print("%s: %d places in %d ticks, at most %d us" % [title, map.size(), ticks, slowest_tick])
	_check("%s has room to fly" % title, map.ready and map.size() > 500 and map.size() < FlightMap.MOST, map.size())

	var flights: Array[BallFlight] = []
	for i: int in 3:
		flights.append(BallFlight.new(map, 0.28, 11.0, 19.0, 42.0, 7 if i < 2 else 8))
		flights[i].start(points.core_start + Vector3.UP * 0.3)
	var ball := flights[0]
	var box := AABB(ball.position, Vector3.ZERO)
	var least := INF
	var most := 0.0
	var slow := 0
	var through := 0
	var routes := 0
	var dearest := 0
	var cells: Dictionary[Vector3i, bool] = {}
	for i: int in 60 * 60:
		var was := ball.position
		var number := ball.route_number
		var began := Time.get_ticks_usec()
		for flight: BallFlight in flights:
			flight.tick(space)
		dearest = maxi(dearest, Time.get_ticks_usec() - began)
		routes += int(ball.route_number != number)
		box = box.expand(ball.position)
		cells[Vector3i((ball.position / 12.0).floor())] = true
		through += int(not space.intersect_ray(PhysicsRayQueryParameters3D.create(was, ball.position, 1)).is_empty())
		if i > 60:
			var speed := ball.velocity.length()
			least = minf(least, speed)
			most = maxf(most, speed)
			slow += int(speed < 8.0)
	print("%s: %s, %d parts, %d routes, speed %.1f to %.1f, %d slow ticks, at most %d us" % [title, box, cells.size(), routes, least, most, slow, dearest])
	_check("%s: it gets all around" % title, box.size.x > 30.0 and box.size.z > 60.0 and cells.size() >= 20, box)
	_check("%s: it is hardly ever slow" % title, slow < 360 and most <= 19.1, [slow, most])
	_check("%s: never through a wall" % title, through == 0, through)
	_check("%s: and is never lost" % title, flights.all(func(one: BallFlight) -> bool: return not one.is_lost), "")
	_check("%s: the next route starts where this one ends" % title, not ball.next_route.is_empty(), "")
	_check("%s: the same seed flies the same" % title, flights[0].position == flights[1].position and flights[0].position != flights[2].position, "")
	scene.queue_free()
	await process_frame
