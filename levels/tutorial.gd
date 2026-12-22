extends Node2D

# Tutorial level. Keeps the camera inside the level and sets up Gebura for the start of the story.

@export var area_name: String = "Tutorial"   # shown on the pause menu map
@export var level_width: float = 1280.0
@export var level_height: float = 360.0
@export var intro_lines: Array = []          # dialogue played when the level starts
# Music while playing the tutorial: "Little Apprentice" - Tim Beek
@export var music: AudioStream = preload("res://assets/audio/music/little_apprentice_tim_beek.ogg")

var music_player: AudioStreamPlayer


const HANA_HALL = preload("res://assets/backgrounds/hana_training_room.png")
const HANA_LOGO = preload("res://assets/ui/hana_logo.png")
const TILE_WALL = preload("res://assets/tiles/hana_wall.png")
const TILE_FLOOR = preload("res://assets/tiles/hana_floor.png")
const TILE_TRIM = preload("res://assets/tiles/hana_trim.png")
const TILE_CATWALK = preload("res://assets/tiles/hana_catwalk.png")
const TILE_CEILING = preload("res://assets/tiles/hana_ceiling.png")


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
	# The Hana training room behind everything. It stays still (it's a big room, far away),
	# so its big logo is always there behind the action instead of repeating
	var parallax = Parallax2D.new()
	parallax.scroll_scale = Vector2(0.0, 0.0)
	parallax.repeat_size = Vector2(640, 0)
	parallax.repeat_times = 3
	var hall = Sprite2D.new()
	hall.texture = HANA_HALL
	hall.centered = false
	hall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hall.scale = Vector2(640.0 / HANA_HALL.get_width(), 360.0 / HANA_HALL.get_height())
	# Toned down so Gebura, the walls and the dummies stand out in front of it
	hall.modulate = Color(0.68, 0.68, 0.72)
	parallax.add_child(hall)
	add_child(parallax)
	move_child(parallax, 0)

	# Floors, walls and platforms: white Hana panels with a black border (white main, black secondary)
	# and a gold line on top (gold from the logo) that marks the edges, so gaps are easy to see
	for child in get_children():
		if child is StaticBody2D and not child.name.begins_with("Gate"):
			for piece in child.get_children():
				if piece is ColorRect and piece.color.a > 0.9 and piece.color.v < 0.4:
					style_as_hana_panel(child, piece, child.name != "Ceiling")

	# The faint pillars from the old background aren't needed with the hall behind
	if has_node("Background"):
		for pillar in $Background.get_children():
			if pillar is ColorRect and pillar.name.begins_with("Pillar"):
				pillar.visible = false

	# Logo on every gate (the walls that open when a section is done)
	for child in get_children():
		if child is StaticBody2D and child.name.begins_with("Gate"):
			add_logo(child, Vector2.ZERO, 0.07, 1.0)

	# Big faint logos along the walls, like banners
	var x = 900.0
	while x < level_width - 400.0:
		add_logo(self, Vector2(x, 120), 0.22, 0.18)
		x += 1600.0


func style_as_hana_panel(body: Node, piece: ColorRect, gold_top: bool) -> void:
	# Textured to match the Hana training room behind, and shaped so they don't read as plain boxes:
	# walls get cut corners, a metal cap and a base; thin platforms become tapered catwalks
	# hanging from cables; the floor gets beveled ends at the pits.
	var is_platform = piece.color.v > 0.2      # the thin one-way platforms were the lighter ones
	var rect = Rect2(Vector2(piece.offset_left, piece.offset_top), Vector2(piece.offset_right - piece.offset_left, piece.offset_bottom - piece.offset_top))
	piece.visible = false                      # the shapes below replace the flat rectangle
	var x = rect.position.x
	var y = rect.position.y
	var w = rect.size.x
	var h = rect.size.y
	var world_y = body.position.y

	if is_platform:
		# Catwalk: a little deeper than its collision, narrowing underneath
		var depth = max(h, 12.0)
		var inset = min(w * 0.18, 18.0)
		add_textured_polygon(body, TILE_CATWALK, [Vector2(x, y), Vector2(x + w, y), Vector2(x + w - inset, y + depth), Vector2(x + inset, y + depth)])
		# Cables up to the ceiling
		for cable_x in [x + inset + 4.0, x + w - inset - 4.0]:
			var cable = Line2D.new()
			cable.points = PackedVector2Array([Vector2(cable_x, y), Vector2(cable_x, 20.0 - world_y)])
			cable.width = 1.0
			cable.default_color = Color(0.12, 0.12, 0.14, 0.75)
			body.add_child(cable)
			body.move_child(cable, 0)
		return

	if body.name == "Ceiling":
		add_textured_polygon(body, TILE_CEILING, rect_points(rect))
		return

	var is_floor = h <= 24.0 and y + world_y >= 300.0
	if is_floor:
		# Beveled top corners where the floor ends (at the pits)
		var bevel = min(4.0, w / 4.0)
		add_textured_polygon(body, TILE_FLOOR, chamfered(rect, bevel))
		if gold_top:
			add_textured_polygon(body, TILE_TRIM, chamfered(Rect2(x, y, w, 6), bevel))
		return

	# Walls, pillars and blocks
	var cut = clamp(min(w, h) * 0.18, 3.0, 8.0)
	add_textured_polygon(body, TILE_WALL, chamfered(rect, cut))
	if gold_top:
		# Metal cap, a bit wider than the wall
		add_textured_polygon(body, TILE_TRIM, chamfered(Rect2(x - 2, y, w + 4, 7), cut))
	# Base where it stands on the floor
	if y + h + world_y >= 330.0 and h > 30.0:
		add_textured_polygon(body, TILE_TRIM, [Vector2(x - 3, y + h - 8), Vector2(x + w + 3, y + h - 8), Vector2(x + w + 3, y + h), Vector2(x - 3, y + h)])


func rect_points(rect: Rect2) -> Array:
	return [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]


# Rectangle with its two top corners cut diagonally
func chamfered(rect: Rect2, cut: float) -> Array:
	var x = rect.position.x
	var y = rect.position.y
	return [Vector2(x + cut, y), Vector2(rect.end.x - cut, y), Vector2(rect.end.x, y + cut),
		rect.end, Vector2(x, rect.end.y), Vector2(x, y + cut)]


# A shape filled with a repeating texture. The textures are drawn at 3x (like Gebura's sprites),
# so the texture is scaled 3x to keep them sharp at the right size.
func add_textured_polygon(parent: Node, texture: Texture2D, points: Array) -> void:
	var shape = Polygon2D.new()
	shape.polygon = PackedVector2Array(points)
	shape.texture = texture
	shape.texture_scale = Vector2(3.0, 3.0)
	shape.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shape.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	parent.add_child(shape)
	# Thin dark outline around the shape
	var outline = Line2D.new()
	var closed = PackedVector2Array(points)
	closed.append(points[0])
	outline.points = closed
	outline.width = 1.0
	outline.default_color = Color(0.06, 0.06, 0.07)
	parent.add_child(outline)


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
