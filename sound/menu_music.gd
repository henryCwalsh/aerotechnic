class_name MenuMusic
extends AudioStreamPlayer
## Plays over and over while nobody plays yet, and fades out when a game starts.
## The song is audio/music/menu.ogg. It is not in the repository, so without the
## file it is simply quiet.

const SONG: String = "res://audio/music/menu.ogg"
const FADE_IN: float = 1.5
const FADE_OUT: float = 1.0

var _share: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not ResourceLoader.exists(SONG):
		set_process(false)
		return
	stream = load(SONG)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	volume_linear = 0.0


func _process(delta: float) -> void:
	var wanted := 0.0 if Net.started or Net.rejoining else 1.0
	_share = move_toward(_share, wanted, delta / (FADE_IN if wanted else FADE_OUT))
	var loud := GameSettings.value(GameSettings.MUSIC_VOLUME) / 100.0
	volume_linear = _share * loud * loud  # As for the other sliders.
	if playing != (_share > 0.0):
		if playing:
			stop()
		else:
			play()
