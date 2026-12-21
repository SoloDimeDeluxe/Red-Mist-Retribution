extends Node2D

# Tutorial level. Keeps the camera inside the level and sets up Gebura for the start of the story.

@export var area_name: String = "Tutorial"   # shown on the pause menu map
@export var level_width: float = 1280.0
@export var level_height: float = 360.0
@export var intro_lines: Array = []          # dialogue played when the level starts
# Music while playing the tutorial: "Little Apprentice" - Tim Beek
@export var music: AudioStream = preload("res://assets/audio/music/little_apprentice_tim_beek.ogg")

var music_player: AudioStreamPlayer


func _ready() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(level_width)
	camera.limit_bottom = int(level_height)

	# Opening cutscene (Gebura arriving at the Hana branch in the rain) with her first lines
	if intro_lines.size() > 0:
		await get_tree().process_frame
		await IntroCutscene.play(get_tree(), intro_lines)
	start_music()


func start_music() -> void:
	if music == null:
		return
	if "loop" in music:
		music.loop = true
	music_player = AudioStreamPlayer.new()
	music_player.stream = music
	music_player.bus = "Music"
	music_player.process_mode = Node.PROCESS_MODE_ALWAYS   # keeps playing in dialogues and the pause menu
	music_player.volume_db = -40.0
	add_child(music_player)
	music_player.play()
	create_tween().tween_property(music_player, "volume_db", -10.0, 2.0)
