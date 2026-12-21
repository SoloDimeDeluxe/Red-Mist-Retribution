extends Node2D

# Simple target to test attacks: shows hits and total damage, flashes and shakes when hit.

var total_damage: int = 0
var hit_count: int = 0

@onready var body_rect: ColorRect = $Body
@onready var info_label: Label = $InfoLabel


func _ready() -> void:
	update_label()


func take_hit(damage: int, from_direction: int) -> void:
	total_damage += damage
	hit_count += 1
	update_label()
	flash()
	shake(from_direction)
	spawn_damage_number(damage)


func update_label() -> void:
	info_label.text = "Golpes: %d\nDaño: %d" % [hit_count, total_damage]


func flash() -> void:
	body_rect.color = Color(1.0, 0.3, 0.3)
	var tween = create_tween()
	tween.tween_property(body_rect, "color", Color.WHITE, 0.2)


func shake(from_direction: int) -> void:
	# Push the body a bit away from the hit and bring it back
	var base_x = -12.0
	var tween = create_tween()
	tween.tween_property(body_rect, "position:x", base_x + 4.0 * from_direction, 0.04)
	tween.tween_property(body_rect, "position:x", base_x, 0.08)


func spawn_damage_number(damage: int) -> void:
	var label = Label.new()
	label.text = str(damage)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	label.position = Vector2(randf_range(-10.0, 4.0), -62.0)
	add_child(label)

	# Float up and fade out
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 20.0, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(label.queue_free)
