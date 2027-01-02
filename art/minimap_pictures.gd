extends SceneTree
## Makes the pictures for the minimap: one of each floor of a map, seen from straight
## above, in ui/minimaps/<name of the scene>_<floor>.webp, and a .tres with the part of
## the world they show.
## After a map has changed, make its pictures again and then import them:
##   godot --headless --path . -s art/minimap_pictures.gd -- arena spire
##   godot --headless --path . --import
## Without names it makes all of them. A new map needs a line in FLOORS and is
## found by the tests if it has none (tests/run_minimap_tests.gd -- pictures).
## It needs no graphics card: it looks down with rays at what is solid, which is
## exactly what you can stand on and bump into, and leaves all decoration out.

const FOLDER: String = "res://ui/minimaps/"
const PIXELS_PER_METER: int = 8
## Free around the edge of the map.
const MARGIN: float = 1.0
## The height from which each floor counts. The last number is no floor: whatever is
## higher, like the top of the outer walls, is drawn as solid.
const FLOORS: Dictionary[String, Array] = {
	"arena": [0.0, 3.4, 7.5, 13.0],
	"twin_keeps": [0.0, 2.9, 7.5, 13.0],
	"spire": [0.0, 3.9, 7.4, 13.0],
	"foundry": [0.0, 3.4, 7.5, 13.0],
	"slipstream": [0.0, 4.4, 13.5, 18.0],
	"skyring": [0.0, 3.4, 10.0, 16.0],
	"thornwick": [0.0, 3.4, 6.5, 11.0],
	"brutal": [0.0, 3.4, 7.4, 11.0],
	"azulejo": [0.0, 5.5],
	"monolith": [0.0, 3.4, 8.5, 12.0],
	"paperwest": [0.0, 3.4, 8.5, 11.0],
	"inkwash": [0.0, 2.9, 10.0],
	"afterglow": [0.0, 3.4, 6.5, 12.0],
	"mirage": [0.0, 3.4, 7.4, 11.0],
	"sunken": [0.0, 2.9, 6.5, 11.0],
	"neon": [0.0, 3.4, 9.5, 12.5],
	"thornwick_open": [0.0, 3.4, 7.0],
	"thornwick_bomb": [0.0, 5.5],
	"brutal_open": [0.0, 4.0, 8.0],
	"brutal_bomb": [0.0, 5.5],
	"neon_open": [0.0, 3.4, 9.5],
	"neon_bomb": [0.0, 5.5],
}
## A floor ends this far below the next one.
const BELOW_NEXT: float = 0.55
## What is steeper than this is a wall. Surf ramps are not.
const LEAST_UP: float = 0.3
## Room that someone who crouches needs.
const ROOM: float = 1.1
const HIGHEST: float = 60.0
const LOWEST: float = -12.0

## Colors by how far something is below or above its floor, in meters.
const DEEP: Color = Color(0.15, 0.185, 0.25)
const LEVEL: Color = Color(0.34, 0.38, 0.45)
const HIGH: Color = Color(0.56, 0.60, 0.64)
const LINE: Color = Color(0.97, 0.98, 1.0)
## A step this high has a faint line, and one this high the full one.
const STEP: Vector2 = Vector2(0.45, 1.6)
## Steps on what is this far below the floor are faint, so that the floor stands out.
const BELOW: float = -1.5
const FAINT: float = 0.5
const SOLID: float = INF
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var wanted := OS.get_cmdline_user_args()
	for scene: String in FLOORS:
		if wanted.is_empty() or wanted.has(scene):
			await _make(scene)
	quit()


func _make(scene: String) -> void:
	var map := open(scene)
	root.add_child(map)
	for i: int in 3:
		await physics_frame
	var area := area_of(map)
	var size := Vector2i((area.size * PIXELS_PER_METER).round())
	var space := map.get_world_3d().direct_space_state
	var steps: Array = FLOORS[scene]
	var heights: Array[PackedFloat32Array] = []
	for i: int in steps.size() - 1:
		heights.append(PackedFloat32Array())
		heights[i].resize(size.x * size.y)
	for y: int in size.y:
		for x: int in size.x:
			var at := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / PIXELS_PER_METER
			var column := look_down(space, at, steps)
			for i: int in heights.size():
				heights[i][y * size.x + x] = column[i]
	map.free()
	for i: int in heights.size():
		_draw(heights[i], size, steps[i]).save_webp("%s%s_%d.webp" % [FOLDER, scene, i])
	var data := MapPicture.new()
	data.area = area
	data.floors = PackedFloat32Array(steps.slice(0, -1))
	ResourceSaver.save(data, "%s%s.tres" % [FOLDER, scene])
	print("made %s: %d pictures of %s, %s" % [scene, heights.size(), size, area])


## The map alone, without a player in it.
static func open(scene: String) -> Node3D:
	var map := (load("res://world/%s.tscn" % scene) as PackedScene).instantiate() as Node3D
	var rig := map.get_node(^"TestRig")
	map.remove_child(rig)
	rig.free()
	return map


## Up to the invisible walls around every map.
static func area_of(map: Node3D) -> Rect2:
	var all := map.find_children("*", "StaticBody3D", true, false).filter(func(one: Node) -> bool: return one is SkyWalls)
	# Monolith has a smaller ring of them along its eaves as well.
	all.sort_custom(func(a: SkyWalls, b: SkyWalls) -> bool: return a.half_size.x > b.half_size.x)
	var walls := all[0] as SkyWalls
	var half := walls.half_size + Vector2.ONE * MARGIN
	return Rect2(Vector2(walls.global_position.x, walls.global_position.z) - half, half * 2.0)


## The height that each floor shows at a place, or SOLID where nobody can stand.
## at is x and z.
static func look_down(space: PhysicsDirectSpaceState3D, at: Vector2, steps: Array) -> PackedFloat32Array:
	var shown := PackedFloat32Array()
	shown.resize(steps.size() - 1)
	shown.fill(SOLID)
	var from := Vector3(at.x, HIGHEST, at.y)
	var ray := PhysicsRayQueryParameters3D.create(from, Vector3(at.x, LOWEST, at.y), MovementMotor.WORLD_MASK)
	for i: int in 40:
		ray.from = from
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		var height: float = hit.position.y
		if (hit.normal as Vector3).y > LEAST_UP and height < float(steps[-1]) and _has_room(space, hit.position):
			for level: int in shown.size():
				if shown[level] == SOLID and height < float(steps[level + 1]) - (BELOW_NEXT if level < shown.size() - 1 else 0.0):
					shown[level] = height
			if shown[0] != SOLID:
				break
		from.y = height - 0.02
	return shown


static func _has_room(space: PhysicsDirectSpaceState3D, foot: Vector3) -> bool:
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.05, foot + Vector3.UP * ROOM, MovementMotor.WORLD_MASK)).is_empty():
		return false
	# A ray that starts inside of something does not notice it.
	var inside := PhysicsPointQueryParameters3D.new()
	inside.collision_mask = MovementMotor.WORLD_MASK
	inside.position = foot + Vector3.UP * 0.6
	return space.intersect_point(inside, 1).is_empty()


static func color_of(height: float, level: float) -> Color:
	var above := height - level
	# In small steps, which keeps the files small.
	if above < 0.0:
		return LEVEL.lerp(DEEP, snappedf(clampf(-above / 7.0, 0.0, 1.0), 0.05))
	return LEVEL.lerp(HIGH, snappedf(clampf(above / 3.5, 0.0, 1.0), 0.05))


## The color of a pixel, from its height and the heights on its four sides.
static func pixel_color(here: float, sides: PackedFloat32Array, level: float) -> Color:
	var line := 0.0
	# Two pixels wide: one on each side of an edge.
	for there: float in sides:
		if here != there:
			line = maxf(line, 1.0 if here == SOLID or there == SOLID else 0.75 * smoothstep(STEP.x, STEP.y, absf(here - there))
					* (1.0 if maxf(here, there) > level + BELOW else FAINT))
	line = snappedf(line, 0.05)
	var color := color_of(here, level) if here != SOLID else Color(LINE, 0.0)
	return Color(color.lerp(LINE, line), maxf(color.a, line))


func _draw(heights: PackedFloat32Array, size: Vector2i, level: float) -> Image:
	var picture := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var sides := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for y: int in size.y:
		for x: int in size.x:
			for i: int in 4:
				var to := Vector2i(x, y) + SIDES[i]
				sides[i] = heights[to.y * size.x + to.x] if Rect2i(Vector2i.ZERO, size).has_point(to) else SOLID
			picture.set_pixel(x, y, pixel_color(heights[y * size.x + x], sides, level))
	return picture
