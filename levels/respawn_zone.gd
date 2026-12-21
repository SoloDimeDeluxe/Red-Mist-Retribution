extends Area2D

# Falling into this area (a pit) puts Gebura back at respawn_position.

@export var area_size: Vector2 = Vector2(100, 40)
@export var respawn_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	var shape = RectangleShape2D.new()
	shape.size = area_size
	var collision = CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	# Wait a moment so the physics step finishes before moving her
	await get_tree().process_frame
	body.global_position = respawn_position
	body.velocity = Vector2.ZERO
	if body.has_method("flash_visual"):
		body.flash_visual(Color(1.0, 0.5, 0.5))
