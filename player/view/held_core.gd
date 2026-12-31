class_name HeldCore
extends Node3D
## The core in the right hand, and the sounds of catching, throwing and losing
## it. The arms place it, see ArmView. Only for show.

## Loaded late, because it cannot be compiled before Net is there.
const VIEW: String = "res://world/core_view.gd"
## Like everything held in first person: drawn in front of walls.
const Z_CLIP: float = 0.3

var _core: Node3D
var _tint: Color

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _motion: CoreMotion = ($"../../WeaponView" as WeaponView).core
@onready var _launcher: Node3D = $"../../AbilityView/Launcher"


func _ready() -> void:
	process_priority = 12  # After AbilityView.
	await _player.ready
	_player.weapons.core_taken.connect(_on_core.bind(^"Catch", false))
	_player.weapons.core_thrown.connect(func(_from: Vector3, _velocity: Vector3) -> void: _on_core(^"Throw", false))
	_player.weapons.core_lost.connect(_on_core.bind(^"Lost", true))


func _process(_delta: float) -> void:
	# AbilityView shows the harpoon launcher only next to some weapons. The left
	# arm is always free while the core is carried.
	if _motion.active and _player.abilities.can_grapple():
		_launcher.visible = true


## Called by the arms every frame while something is in hand.
func follow(at: Transform3D, size: float) -> void:
	var tint := _color()
	if _core == null or tint != _tint:
		_tint = tint
		if _core:
			_core.queue_free()
		_core = _make(tint)
		add_child(_core)
		if not _view.is_remote:
			_put_in_hand(_core)
	global_transform = at.scaled_local(Vector3.ONE * size)


func _on_core(sound: NodePath, knocked: bool) -> void:
	_motion.knocked = knocked
	get_node(sound).call(&"play")


func _color() -> Color:
	var net := get_node_or_null(^"/root/Net")
	return net.call(&"color_of", NetState.peer_of.get(_player.get_instance_id(), 0)) if net else Color.WHITE


static func _make(tint: Color) -> Node3D:
	return (load(VIEW) as GDScript).call(&"carried", tint)


## On the layer of the held weapons, without a shadow and never inside a wall.
static func _put_in_hand(root: Node3D) -> void:
	var halo := root.get_node_or_null(^"Halo")
	if halo:
		halo.free()  # So close to the eye it would be a fog over everything.
	var parts := root.find_children("*", "GeometryInstance3D", true, false)
	if root is GeometryInstance3D:
		parts.append(root)
	for part: GeometryInstance3D in parts:
		part.layers = 2
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.material_override:
			part.material_override = _close_up(part.material_override)
		elif part is MeshInstance3D and (part as MeshInstance3D).mesh:
			var shown := part as MeshInstance3D
			for i: int in shown.mesh.get_surface_count():
				if shown.get_active_material(i):
					shown.set_surface_override_material(i, _close_up(shown.get_active_material(i)))


static func _close_up(material: Material) -> Material:
	var copy := material.duplicate() as Material
	if copy is ShaderMaterial:
		(copy as ShaderMaterial).set_shader_parameter(&"z_clip", Z_CLIP)
	elif copy is BaseMaterial3D:
		(copy as BaseMaterial3D).use_z_clip_scale = true
		(copy as BaseMaterial3D).z_clip_scale = Z_CLIP
	return copy
