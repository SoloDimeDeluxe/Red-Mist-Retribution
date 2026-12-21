extends Control

# The pause menu map. It draws the level's walls and floors (read straight from the level),
# but only in the parts Gebura has already explored, plus a blinking dot where she is.
# Move it with left / right (or by dragging with the mouse) and zoom with up / down (or the wheel).

const MIN_ZOOM = 0.06
const MAX_ZOOM = 0.6
const PAN_SPEED = 220.0        # map pixels per second
const ZOOM_SPEED = 1.5

var solids: Array = []         # Rect2 in world space
var platforms: Array = []      # thin one-way platforms
var visited_cells: Dictionary = {}
var cell_size: float = 128.0
var player_position: Vector2 = Vector2.ZERO

var map_zoom: float = 0.2
var map_center: Vector2 = Vector2.ZERO
var blink_time: float = 0.0
var is_dragging: bool = false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(level: Node, explored: Dictionary, explored_cell_size: float, player: Node2D) -> void:
	visited_cells = explored
	cell_size = explored_cell_size
	player_position = player.global_position if player else Vector2.ZERO
	map_center = player_position
	solids.clear()
	platforms.clear()
	if level:
		collect_geometry(level)
	queue_redraw()


func collect_geometry(node: Node) -> void:
	if node is StaticBody2D:
		var body: StaticBody2D = node
		# Layer 4 only = platforms just for enemies: Gebura can't stand there, so they're left out
		if body.collision_layer != 4:
			for child in body.get_children():
				if child is CollisionShape2D and child.shape is RectangleShape2D and not child.disabled:
					var size = child.shape.size * child.global_scale.abs()
					var rect = Rect2(child.global_position - size / 2.0, size)
					if body.collision_layer == 2 or child.one_way_collision:
						platforms.append(rect)
					else:
						solids.append(rect)
	for child in node.get_children():
		collect_geometry(child)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	blink_time += delta

	# Pan and zoom with the movement keys / stick
	var pan = Input.get_axis("move_left", "move_right")
	if pan != 0:
		map_center.x += pan * PAN_SPEED * delta / map_zoom
	var zoom_input = Input.get_axis("move_down", "move_up")
	if zoom_input != 0:
		map_zoom = clamp(map_zoom * pow(ZOOM_SPEED, zoom_input * delta * 2.0), MIN_ZOOM, MAX_ZOOM)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			map_zoom = clamp(map_zoom * 1.15, MIN_ZOOM, MAX_ZOOM)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			map_zoom = clamp(map_zoom / 1.15, MIN_ZOOM, MAX_ZOOM)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			is_dragging = event.pressed
	elif event is InputEventMouseMotion and is_dragging:
		map_center -= event.relative / map_zoom


func center_on_player() -> void:
	map_center = player_position


func to_map(world_point: Vector2) -> Vector2:
	return (world_point - map_center) * map_zoom + size / 2.0


func to_map_rect(world_rect: Rect2) -> Rect2:
	return Rect2(to_map(world_rect.position), world_rect.size * map_zoom)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.02, 0.02))

	# Explored area: a dark red background
	var explored_rects = []
	for cell in visited_cells:
		var cell_rect = Rect2(Vector2(cell) * cell_size, Vector2(cell_size, cell_size))
		explored_rects.append(cell_rect)
		draw_rect(to_map_rect(cell_rect), Color(0.2, 0.05, 0.05))

	# Walls, floors and platforms, but only the pieces inside explored cells
	for rect in solids:
		for cell_rect in explored_rects:
			var piece: Rect2 = rect.intersection(cell_rect)
			if piece.has_area():
				draw_rect(to_map_rect(piece), Color(0.78, 0.72, 0.7))
	for rect in platforms:
		for cell_rect in explored_rects:
			var piece: Rect2 = rect.intersection(cell_rect)
			if piece.has_area():
				draw_rect(to_map_rect(piece), Color(0.6, 0.35, 0.32))

	# Gebura: a blinking red dot with a ring
	var dot = to_map(player_position + Vector2(0, -10))
	var pulse = 0.5 + 0.5 * sin(blink_time * 6.0)
	draw_circle(dot, 3.0 + pulse * 1.5, Color(1.0, 0.15, 0.1, 0.35))
	draw_circle(dot, 2.5, Color(1.0, 0.2, 0.15))

	# Frame
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.15, 0.12), false, 1.0)
