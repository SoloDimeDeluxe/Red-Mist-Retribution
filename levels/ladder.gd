extends Node2D

# A ladder Gebura can climb. Put the node at the ladder's bottom, centered, and set its height.
# On painted backgrounds the ladder is already in the picture, so nothing is drawn;
# show_rungs draws a simple one (for test rooms without art).

@export var height: float = 80.0
@export var grab_half_width: float = 10.0     # how close (left/right) she has to be to grab it
@export var show_rungs: bool = false


func _ready() -> void:
	add_to_group("ladders")
	queue_redraw()


func get_top_y() -> float:
	return global_position.y - height


func get_bottom_y() -> float:
	return global_position.y


func _draw() -> void:
	if not show_rungs:
		return
	var color = Color(0.55, 0.42, 0.25)
	draw_line(Vector2(-7, 0), Vector2(-7, -height), color, 2.0)
	draw_line(Vector2(7, 0), Vector2(7, -height), color, 2.0)
	var y = -6.0
	while y > -height:
		draw_line(Vector2(-7, y), Vector2(7, y), color, 1.5)
		y -= 9.0
