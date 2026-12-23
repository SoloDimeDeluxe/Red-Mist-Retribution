extends Node2D

# A hint that the way on is down a drop (section 4 of Mission 1: the gap between the building and the
# wall): three chevrons pointing down, lighting up one after the other from top to bottom, like a
# falling light. Brighter the closer Kali is, so it's seen from afar but doesn't shout.

const COLOR = Color(1.0, 0.85, 0.45)
const CHEVRONS = 3
const SPACING = 15.0
const HALF_WIDTH = 9.0
const DEPTH = 6.0
const NEAR = 160.0          # within this distance it's at full strength
const FAR = 520.0           # beyond this, at its faintest

var time: float = 0.0


func _ready() -> void:
	z_index = 30


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	var strength = 0.35
	var player = get_tree().get_first_node_in_group("player")
	if player:
		var distance = player.global_position.distance_to(global_position)
		strength = lerp(1.0, 0.35, clamp((distance - NEAR) / (FAR - NEAR), 0.0, 1.0))
	for i in CHEVRONS:
		# Each chevron peaks a moment after the one above it
		var wave = 0.5 + 0.5 * sin(time * 4.0 - i * 1.1)
		var color = COLOR
		color.a = strength * (0.25 + 0.75 * wave)
		var y = i * SPACING + wave * 2.0
		var points = PackedVector2Array([Vector2(-HALF_WIDTH, y), Vector2(0, y + DEPTH), Vector2(HALF_WIDTH, y)])
		draw_polyline(points, Color(0, 0, 0, color.a * 0.5), 4.5, true)     # dark edge so it reads on any background
		draw_polyline(points, color, 2.5, true)
