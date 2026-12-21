extends Node2D

# Tutorial level. Keeps the camera inside the level and sets up Gebura for the start of the story.

@export var area_name: String = "Tutorial"   # shown on the pause menu map
@export var level_width: float = 1280.0
@export var level_height: float = 360.0
@export var intro_lines: Array = []          # dialogue played when the level starts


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
