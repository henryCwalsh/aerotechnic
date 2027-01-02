class_name RiverSound
extends AudioStreamPlayer3D
## Running water along a line: it sounds from the spot of the stream that is nearest to you.

const LOOP: StringName = &"ambience/stream"

@export var from: Vector3
@export var to: Vector3


func _ready() -> void:
	stream = Sounds.loop(LOOP)
	bus = Sounds.AMBIENCE
	volume_db = -17.0
	unit_size = 5.0
	max_distance = 34.0
	position = (from + to) * 0.5
	if stream:
		play()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = Geometry3D.get_closest_point_to_segment(camera.global_position, from, to)
