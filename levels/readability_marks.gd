extends Node2D

# Readability marks for Mission 1: the streets are painted by hand, so at a glance it isn't clear what
# can be stood on, what blocks the way and what can be used. A small visual code, the same everywhere:
#  - platforms: a thin light line along their top edge (the ones she can't drop through with S, thicker)
#  - solid walls: a dark edge on their sides (and the light line on top, she can stand there)
#  - ladders and pipes she can climb: a yellow glow, only while she's close
#  - crates she can hide behind: a soft outline and a small "▼", only while she's close
# Built from the level's own collision shapes, so it always matches the geometry.

const PLATFORM_COLOR = Color(0.62, 0.86, 1.0, 0.55)
const SOLID_EDGE_COLOR = Color(0.62, 0.86, 1.0, 0.8)
const WALL_SIDE_COLOR = Color(0.0, 0.0, 0.0, 0.45)
const CLIMB_COLOR = Color(1.0, 0.85, 0.25)
const HIDE_COLOR = Color(1.0, 1.0, 1.0)
const NEAR_DISTANCE = 70.0                 # how close she has to be for the interactables to light up

var platform_lines: Array = []             # [from, to, width, color]
var wall_sides: Array = []                 # [from, to]
var near_marks: Node2D                     # the part that changes with her distance (redrawn every frame)


func build(level: Node) -> void:
	z_index = -30                          # over the background and the doors, under everyone
	for body in level.get_children():
		if not body is StaticBody2D or has_own_look(body):
			continue
		var shape_node = body.get_node_or_null("CollisionShape2D")
		if shape_node == null or not shape_node.shape is RectangleShape2D:
			continue
		var size: Vector2 = shape_node.shape.size
		var xf: Transform2D = body.global_transform * shape_node.transform
		var top_left = xf * Vector2(-size.x / 2.0, -size.y / 2.0)
		var top_right = xf * Vector2(size.x / 2.0, -size.y / 2.0)
		var bottom_left = xf * Vector2(-size.x / 2.0, size.y / 2.0)
		var bottom_right = xf * Vector2(size.x / 2.0, size.y / 2.0)
		var body_name = String(body.name)
		if "Floor" in body_name or body_name.ends_with("WallL") or body_name.ends_with("WallR"):
			continue                       # the street itself and the room's edges: obvious already
		if body.collision_layer == 2:
			platform_lines.append([top_left, top_right, 1.5, PLATFORM_COLOR])
		elif "Rope" in body_name:
			platform_lines.append([top_left, top_right, 3.0, SOLID_EDGE_COLOR])
		elif "Wall" in body_name:
			if top_left.y < 0.0:
				continue                   # a ceiling
			wall_sides.append([top_left, bottom_left])
			wall_sides.append([top_right, bottom_right])
			platform_lines.append([top_left, top_right, 3.0, SOLID_EDGE_COLOR])
	near_marks = Node2D.new()
	near_marks.draw.connect(draw_near_marks)
	add_child(near_marks)
	queue_redraw()


# Pieces that already have a visible look of their own (the plain coloured blocks of the older rooms)
func has_own_look(body: Node) -> bool:
	for child in body.get_children():
		if child is ColorRect:
			return true
	return false


func _draw() -> void:
	for side in wall_sides:
		draw_line(side[0], side[1], WALL_SIDE_COLOR, 3.0)
	for line in platform_lines:
		draw_line(line[0], line[1], line[3], line[2], true)


func _process(_delta: float) -> void:
	near_marks.queue_redraw()


func closeness(point: Vector2, player: Node2D) -> float:
	var distance = point.distance_to(player.global_position)
	return clamp(1.0 - (distance - NEAR_DISTANCE * 0.5) / NEAR_DISTANCE, 0.0, 1.0)


func draw_near_marks() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var pulse = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 250.0)
	# Ladders and pipes: a yellow glow along them
	for ladder in get_tree().get_nodes_in_group("ladders"):
		var top: float = ladder.get_top_y()
		var bottom: float = ladder.get_bottom_y()
		var x: float = ladder.global_position.x
		var nearest = Vector2(x, clamp(player.global_position.y, top, bottom))
		var amount = closeness(nearest, player) * pulse
		if amount <= 0.01:
			continue
		var glow = CLIMB_COLOR
		glow.a = 0.22 * amount
		near_marks.draw_rect(Rect2(x - 7.0, top, 14.0, bottom - top), glow)
		glow.a = 0.7 * amount
		near_marks.draw_line(Vector2(x - 7.0, top), Vector2(x - 7.0, bottom), glow, 1.0)
		near_marks.draw_line(Vector2(x + 7.0, top), Vector2(x + 7.0, bottom), glow, 1.0)
	# Crates: outline and the "▼" (press down to hide)
	for crate in get_tree().get_nodes_in_group("hide_spots"):
		var shape_node = crate.get_node_or_null("CollisionShape2D")
		if shape_node == null or not shape_node.shape is RectangleShape2D:
			continue
		var size: Vector2 = shape_node.shape.size
		var center = crate.global_position + shape_node.position
		var amount = closeness(center, player)
		if amount <= 0.01 or player.get("is_hidden") == true:
			continue
		var outline = HIDE_COLOR
		outline.a = 0.55 * amount * pulse
		near_marks.draw_rect(Rect2(center - size / 2.0 - Vector2(1, 1), size + Vector2(2, 2)), outline, false, 1.0)
		outline.a = 0.9 * amount
		var font = ThemeDB.fallback_font
		near_marks.draw_string(font, center + Vector2(-5, -size.y / 2.0 - 6.0), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, outline)
