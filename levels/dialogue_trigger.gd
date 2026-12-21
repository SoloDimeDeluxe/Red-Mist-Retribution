extends Area2D

# Plays a dialogue scene (see ui/dialogue_box.gd) when Gebura walks in. Only once.

@export var area_size: Vector2 = Vector2(40, 200)
@export var lines: Array = []
# Optional item given after the dialogue (shows the "new item!" screen). Same keys as ItemPopup.
@export var item: Dictionary = {}

var has_played: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0xFFFFFFFF
	var shape = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = area_size
	shape.shape = rect
	add_child(shape)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if has_played or not body.is_in_group("player"):
		return
	has_played = true
	await DialogueBox.play(get_tree(), lines)
	if not item.is_empty():
		Inventory.add(item.get("id", ""))
		await ItemPopup.show_item(get_tree(), item)
