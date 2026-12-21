extends CanvasLayer

# Clash panels in the style of Library of Ruina: one banner per side with the page name,
# the die being rolled (big hexagon with its range and the roll) and the dice still waiting.
# Gebura's script creates it when a clash starts and drives it pair by pair.

const PANEL_SIZE = Vector2(250, 66)
const GEBURA_COLOR = Color(0.95, 0.25, 0.15)
const ENEMY_COLOR = Color(0.7, 0.7, 0.8)
const WIN_COLOR = Color(1.0, 0.85, 0.3)
const BLOCK_COLOR = Color(0.4, 0.75, 1.0)


func die_color(die: Array, side_color: Color) -> Color:
	# Block dice show in blue (like the shield dice in LoR)
	return BLOCK_COLOR if die.size() > 2 and die[2] == "block" else side_color

var sides: Dictionary = {}


func setup(gebura_page: String, gebura_dice: Array, enemy_page: String, enemy_dice: Array, gebura_on_left: bool) -> void:
	layer = 20
	build_side("gebura", gebura_page, gebura_dice, gebura_on_left, GEBURA_COLOR)
	build_side("enemy", enemy_page, enemy_dice, not gebura_on_left, ENEMY_COLOR)


func make_hexagon_points(radius: float) -> PackedVector2Array:
	var points = PackedVector2Array()
	for i in 6:
		var angle = TAU * i / 6.0 + PI / 6.0
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func make_label(text: String, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func make_hexagon(radius: float, color: Color) -> Node2D:
	var hexagon = Node2D.new()
	var fill = Polygon2D.new()
	fill.polygon = make_hexagon_points(radius)
	fill.color = Color(0.07, 0.05, 0.06, 0.95)
	hexagon.add_child(fill)
	var border = Line2D.new()
	var border_points = make_hexagon_points(radius)
	border_points.append(border_points[0])
	border.points = border_points
	border.width = max(radius * 0.12, 1.5)
	border.default_color = color
	hexagon.add_child(border)
	return hexagon


func build_side(key: String, page_name: String, dice: Array, on_left: bool, color: Color) -> void:
	var root = Node2D.new()
	root.position = Vector2(30, 28) if on_left else Vector2(640 - 30 - PANEL_SIZE.x, 28)
	add_child(root)

	# Slanted dark banner with a colored edge
	var slant = 14.0
	var banner_points = PackedVector2Array([
		Vector2(slant if on_left else 0, 0), Vector2(PANEL_SIZE.x, 0),
		Vector2(PANEL_SIZE.x - (0 if on_left else slant), PANEL_SIZE.y), Vector2(0, PANEL_SIZE.y)])
	var banner = Polygon2D.new()
	banner.polygon = banner_points
	banner.color = Color(0.08, 0.06, 0.07, 0.9)
	root.add_child(banner)
	var edge = Line2D.new()
	var edge_points = banner_points.duplicate()
	edge_points.append(banner_points[0])
	edge.points = edge_points
	edge.width = 1.5
	edge.default_color = color
	root.add_child(edge)

	# The big die sits on the inner side (towards the other fighter), the name on the outer side
	var big_x = PANEL_SIZE.x - 34.0 if on_left else 34.0
	var text_x = 14.0 if on_left else 72.0

	var title = make_label(page_name, 12, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(text_x, 4)
	title.size = Vector2(170, 18)
	root.add_child(title)

	var big = make_hexagon(26.0, color)
	big.position = Vector2(big_x, PANEL_SIZE.y / 2.0)
	root.add_child(big)
	var range_label = make_label("", 8, color)
	range_label.position = Vector2(-26, -24)
	range_label.size = Vector2(52, 12)
	big.add_child(range_label)
	var value_label = make_label("", 20, Color.WHITE)
	value_label.position = Vector2(-26, -12)
	value_label.size = Vector2(52, 30)
	value_label.pivot_offset = Vector2(26, 15)
	big.add_child(value_label)

	# Row of small hexagons for the dice still waiting
	var queue = Node2D.new()
	queue.position = Vector2(text_x + 10.0, 42.0)
	root.add_child(queue)

	sides[key] = {"root": root, "dice": dice, "index": 0, "color": color, "big": big,
		"range_label": range_label, "value_label": value_label, "queue": queue}
	refresh_side(key)

	# Slide in from the side
	var start_x = root.position.x
	root.position.x += -60.0 if on_left else 60.0
	root.modulate.a = 0.0
	var tween = root.create_tween().set_parallel(true)
	tween.tween_property(root, "position:x", start_x, 0.15).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "modulate:a", 1.0, 0.15)


func refresh_side(key: String) -> void:
	var side = sides[key]
	var dice: Array = side["dice"]
	var index: int = side["index"]
	var big: Node2D = side["big"]

	big.modulate = Color.WHITE
	big.scale = Vector2.ONE
	side["value_label"].text = ""
	side["value_label"].scale = Vector2.ONE
	side["value_label"].remove_theme_color_override("font_color")
	side["value_label"].add_theme_color_override("font_color", Color.WHITE)
	if index < dice.size():
		var color = die_color(dice[index], side["color"])
		side["range_label"].text = "%d~%d" % [dice[index][0], dice[index][1]]
		side["range_label"].add_theme_color_override("font_color", color)
		big.get_child(1).default_color = color   # hexagon border
	else:
		# Out of dice
		side["range_label"].text = ""
		side["value_label"].text = "X"
		big.modulate = Color(0.5, 0.5, 0.5, 0.6)

	# Rebuild the waiting dice
	var queue: Node2D = side["queue"]
	for child in queue.get_children():
		child.queue_free()
	for i in range(index + 1, dice.size()):
		var small = make_hexagon(9.0, die_color(dice[i], side["color"]))
		small.position = Vector2((i - index - 1) * 24.0, 0)
		var small_label = make_label("%d~%d" % [dice[i][0], dice[i][1]], 7, Color.WHITE)
		small_label.position = Vector2(-12, -6)
		small_label.size = Vector2(24, 12)
		small.add_child(small_label)
		queue.add_child(small)


# Spin both big dice through random numbers, then land on the real rolls (-1 = no die).
func roll(gebura_roll: int, enemy_roll: int, spin_time: float) -> void:
	var elapsed = 0.0
	while elapsed < spin_time:
		if gebura_roll >= 0:
			sides["gebura"]["value_label"].text = str(randi_range(1, 20))
		if enemy_roll >= 0:
			sides["enemy"]["value_label"].text = str(randi_range(1, 20))
		await get_tree().create_timer(0.05).timeout
		elapsed += 0.05

	for pair in [["gebura", gebura_roll, enemy_roll], ["enemy", enemy_roll, gebura_roll]]:
		var side = sides[pair[0]]
		var value: int = pair[1]
		var other: int = pair[2]
		if value < 0:
			continue
		var label: Label = side["value_label"]
		label.text = str(value)
		if value > other:
			# The winning roll grows and turns gold
			label.add_theme_color_override("font_color", WIN_COLOR)
			var tween = label.create_tween()
			tween.tween_property(label, "scale", Vector2(1.35, 1.35), 0.08)
			tween.tween_property(label, "scale", Vector2(1.15, 1.15), 0.08)


# The current die of this side breaks: it shatters and the next one moves up.
func break_die(key: String) -> void:
	var side = sides[key]
	var big: Node2D = side["big"]
	var tween = big.create_tween().set_parallel(true)
	tween.tween_property(big, "scale", Vector2(1.4, 1.4), 0.12)
	tween.tween_property(big, "modulate:a", 0.0, 0.12)
	await tween.finished
	side["index"] += 1
	refresh_side(key)


func close() -> void:
	for key in sides:
		var root: Node2D = sides[key]["root"]
		var tween = root.create_tween()
		tween.tween_property(root, "modulate:a", 0.0, 0.2)
	await get_tree().create_timer(0.22).timeout
	queue_free()
