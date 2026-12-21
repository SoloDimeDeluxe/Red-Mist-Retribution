extends Node2D

# Tutorial level. Keeps the camera inside the level and sets up Gebura for the start of the story.

@export var area_name: String = "Tutorial"   # shown on the pause menu map
@export var level_width: float = 1280.0
@export var level_height: float = 360.0
@export var intro_lines: Array = []          # dialogue played when the level starts
# Music while playing the tutorial: "Little Apprentice" - Tim Beek
@export var music: AudioStream = preload("res://assets/audio/music/little_apprentice_tim_beek.ogg")

var music_player: AudioStreamPlayer


const HANA_HALL = preload("res://assets/backgrounds/hana_hq_hall.png")
const HANA_LOGO = preload("res://assets/ui/hana_logo.png")


func _ready() -> void:
	build_hana_look()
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
		await IntroCutscene.play(self, intro_lines)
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


# ---------- Hana Association look: white hall behind, black walls, the logo around ----------

func build_hana_look() -> void:
	# The Hana headquarters hall far behind, scrolling slower than the level (parallax)
	var parallax = Parallax2D.new()
	parallax.scroll_scale = Vector2(0.15, 0.0)
	parallax.repeat_size = Vector2(640, 0)
	parallax.repeat_times = 3
	var hall = Sprite2D.new()
	hall.texture = HANA_HALL
	hall.centered = false
	hall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hall.scale = Vector2(640.0 / HANA_HALL.get_width(), 360.0 / HANA_HALL.get_height())
	# Toned down so Gebura, the walls and the dummies stand out in front of it
	hall.modulate = Color(0.6, 0.6, 0.66)
	parallax.add_child(hall)
	add_child(parallax)
	move_child(parallax, 0)

	# Gold line on top of floors, walls and platforms (gold from the Hana logo):
	# it marks the edges, so gaps and pits are easy to see
	for child in get_children():
		if child is StaticBody2D and not child.name.begins_with("Gate") and child.name != "Ceiling":
			for piece in child.get_children():
				if piece is ColorRect and piece.color.a > 0.9 and piece.color.v < 0.4:
					var edge = ColorRect.new()
					edge.color = Color(0.85, 0.72, 0.42)
					edge.position = Vector2(piece.offset_left, piece.offset_top)
					edge.size = Vector2(piece.offset_right - piece.offset_left, 2)
					edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
					child.add_child(edge)

	# Logo on every gate (the walls that open when a section is done)
	for child in get_children():
		if child is StaticBody2D and child.name.begins_with("Gate"):
			add_logo(child, Vector2.ZERO, 0.07, 1.0)

	# Big faint logos along the walls, like banners
	var x = 900.0
	while x < level_width - 400.0:
		add_logo(self, Vector2(x, 120), 0.22, 0.18)
		x += 1600.0


func add_logo(parent: Node, at: Vector2, logo_scale: float, alpha: float) -> void:
	var logo = Sprite2D.new()
	logo.texture = HANA_LOGO
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.position = at
	logo.scale = Vector2(logo_scale, logo_scale)
	logo.modulate.a = alpha
	parent.add_child(logo)
	# Banners go behind the walls and Gebura
	if parent == self:
		move_child(logo, 1)
