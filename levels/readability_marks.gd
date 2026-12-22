extends Node2D

# Readability marks for Mission 1: the streets are painted by hand, so at a glance it isn't clear what
# can be stood on, what blocks the way and what can be used. A small visual code, the same everywhere:
#  - platforms: a faint light line along their top edge, fading at the ends (the ones she can't drop
#    through with S, a bit stronger)
#  - solid walls: just the light line on top, where she can stand on them (the walls themselves are clear
#    in the painting: outlining them only made the art look messy)
#  - ladders and pipes she can climb: a small "▲" next to her, only while she's close (a box drawn over
#    the pipe didn't follow its shape and looked bad)
#  - crates she can hide behind: a soft outline and a small "▼", only while she's close
# Built from the level's own collision shapes, so it always matches the geometry.

const PLATFORM_COLOR = Color(0.62, 0.86, 1.0, 0.32)
const SOLID_EDGE_COLOR = Color(0.62, 0.86, 1.0, 0.5)
const FADE_LENGTH = 14.0                   # the line fades out over this many px at each end
const CLIMB_COLOR = Color(1.0, 0.85, 0.25)
const HIDE_COLOR = Color(1.0, 1.0, 1.0)
const NEAR_DISTANCE = 70.0                 # how close she has to be for the interactables to light up

var platform_lines: Array = []             # [from, to, width, color]
var wall_tops: Array = []                  # [from, to, rect] candidates, kept only if nothing solid sits on them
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
			wall_tops.append([top_left, top_right, Rect2(top_left, bottom_right - top_left).abs()])
	# A wall's top only counts if it's exposed: the column under the pillar's crown, for example, isn't
	for top in wall_tops:
		var probe = (top[0] + top[1]) / 2.0 + Vector2(0, -3)
		var covered = false
		for other in wall_tops:
			if other != top and other[2].has_point(probe):
				covered = true
		if not covered:
			platform_lines.append([top[0], top[1], 1.5, PLATFORM_COLOR])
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
	for line in platform_lines:
		draw_faded_line(line[0], line[1], line[3], line[2])


# Solid in the middle, fading to nothing at both ends: if a ledge's collision is a bit longer or shorter
# than the painted one, the end of the line doesn't stand out
func draw_faded_line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var length = from.distance_to(to)
	if length <= 1.0:
		return
	var fade = min(FADE_LENGTH, length / 2.0) / length
	var clear = Color(color, 0.0)
	var a = from.lerp(to, fade)
	var b = from.lerp(to, 1.0 - fade)
	draw_polyline_colors(PackedVector2Array([from, a, b, to]), PackedColorArray([clear, color, color, clear]), width, true)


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
	var font = ThemeDB.fallback_font
	# Ladders and pipes: a "▲" next to her at the height she's at (press up to climb)
	if player.get("is_climbing") != true:
		for ladder in get_tree().get_nodes_in_group("ladders"):
			var top: float = ladder.get_top_y()
			var bottom: float = ladder.get_bottom_y()
			var x: float = ladder.global_position.x
			var feet: float = player.get_feet_y()
			if feet < top - 4.0 or feet > bottom + 4.0:
				continue
			var amount = closeness(Vector2(x, player.global_position.y), player)
			if amount <= 0.01:
				continue
			var mark = CLIMB_COLOR
			mark.a = 0.9 * amount * pulse
			near_marks.draw_string(font, Vector2(x - 5.0, player.global_position.y - 30.0), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, mark)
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
		near_marks.draw_string(font, center + Vector2(-5, -size.y / 2.0 - 6.0), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, outline)
