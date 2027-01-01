class_name Flame
extends MeshInstance3D
## Fire that burns until its owner takes it away or sets strength to 0. All of
## its tongues are one mesh and one draw call. Visual only.
##   weapons/effects/hand_flame.tscn  12 cm, its foot at the origin. Held.
##   weapons/effects/burning.tscn     around a player whose feet are the origin.

enum Kind { HAND, BODY }

const BODY_TONGUES: int = 18
const BODY_HEIGHT: float = 1.40
const BODY_RADIUS: float = 0.25

@export var kind: Kind = Kind.HAND
## 0 is out, 1 is all of it. It costs nothing at 0.
@export_range(0.0, 1.0) var strength: float = 1.0:
	set(value):
		strength = value
		visible = value > 0.0
		set_instance_shader_parameter(&"strength", value)
## Where the tips are blown, as a share of their height. For a player who runs,
## about -velocity * 0.08.
@export var wind: Vector3 = Vector3.ZERO:
	set(value):
		wind = value
		set_instance_shader_parameter(&"wind", value.limit_length(1.2))

static var _meshes: Dictionary[Kind, Mesh] = {}


func _ready() -> void:
	if not _meshes.has(kind):
		_meshes[kind] = _build(_hand_tongues() if kind == Kind.HAND else _body_tongues())
	mesh = _meshes[kind]
	set_instance_shader_parameter(&"seed", randf())
	strength = strength
	wind = wind


## Foot and size of each tongue.
static func _hand_tongues() -> Array[Vector4]:
	return [Vector4(0.0, 0.0, 0.0, 0.150), Vector4(0.007, 0.0, 0.005, 0.115), Vector4(-0.008, 0.002, 0.003, 0.100)]


static func _body_tongues() -> Array[Vector4]:
	var tongues: Array[Vector4] = []
	for i: int in BODY_TONGUES:
		var share := (i + 0.5) / BODY_TONGUES
		var turn := i * 2.39996  # Golden angle: even all around.
		var high := share * BODY_HEIGHT
		var out := BODY_RADIUS * (0.75 + 0.35 * sin(share * PI))
		tongues.append(Vector4(cos(turn) * out, high, sin(turn) * out, lerpf(0.78, 0.60, share) * (0.85 + 0.3 * fmod(i * 0.618, 1.0))))
	return tongues


static func _build(tongues: Array[Vector4]) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in tongues.size():
		var tongue := tongues[i]
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(corner)
			tool.set_uv2(Vector2(tongue.w, fmod(i * 0.618 + 0.1, 1.0)))
			tool.add_vertex(Vector3(tongue.x, tongue.y, tongue.z))
	return tool.commit()
