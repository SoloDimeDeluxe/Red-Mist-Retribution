extends Node2D

# Horde fight: when Gebura walks in, the arena closes and the enemies appear.
# Kill them all to open it. If Gebura dies, the fight starts over from the beginning.

# Each entry: {"x": 12750, plus any training dummy property, e.g. "shoots_projectiles": true}
@export var enemies: Array = []
@export var enemy_scene: PackedScene = preload("res://enemies/training_dummy.tscn")
@export var left_x: float = 12450.0        # wall that closes behind Gebura
@export var right_x: float = 13450.0       # wall that opens when the horde is defeated
@export var floor_y: float = 340.0         # where the enemies stand
@export var respawn_position: Vector2 = Vector2(12520, 300)

var player: Node2D = null
var is_fighting: bool = false
var is_cleared: bool = false
var is_resetting: bool = false
var spawned: Array = []
var left_wall: StaticBody2D = null
var right_wall: StaticBody2D = null


func _ready() -> void:
	# The exit is closed from the start
	right_wall = make_wall(right_x)

	# Entrance trigger: a thin strip just past the left wall
	var trigger = Area2D.new()
	trigger.collision_layer = 0
	trigger.collision_mask = 0xFFFFFFFF
	var shape = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = Vector2(20, 300)
	shape.shape = rect
	trigger.add_child(shape)
	trigger.global_position = Vector2(left_x + 60.0, 190.0)
	add_child(trigger)
	trigger.body_entered.connect(_on_trigger_entered)


func make_wall(x: float) -> StaticBody2D:
	var wall = StaticBody2D.new()
	var shape = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = Vector2(20, 320)
	shape.shape = rect
	wall.add_child(shape)
	var look = ColorRect.new()
	look.position = Vector2(-10, -160)
	look.size = Vector2(20, 320)
	look.color = Color(0.06, 0.06, 0.07, 1)
	look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall.add_child(look)
	# Hana logo on the door
	var logo = Sprite2D.new()
	logo.texture = preload("res://assets/ui/hana_logo.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.scale = Vector2(0.07, 0.07)
	logo.position = Vector2(0, 0)
	wall.add_child(logo)
	wall.global_position = Vector2(x, 180.0)
	add_child.call_deferred(wall)
	return wall


func _on_trigger_entered(body: Node2D) -> void:
	if is_fighting or is_cleared or not body.is_in_group("player"):
		return
	player = body
	if not player.died.is_connected(_on_player_died):
		player.died.connect(_on_player_died)
	is_fighting = true
	# Deferred: adding enemies (with their own areas) inside a physics callback isn't allowed
	start_fight.call_deferred()


func start_fight() -> void:
	is_fighting = true
	if left_wall == null:
		left_wall = make_wall(left_x)
	spawn_enemies()


func spawn_enemies() -> void:
	spawned.clear()
	for data in enemies:
		var enemy = enemy_scene.instantiate()
		for key in data:
			if key != "x":
				enemy.set(key, data[key])
		enemy.position = Vector2(data.get("x", left_x + 200.0), floor_y)
		get_parent().add_child(enemy)
		spawned.append(enemy)
		# Pop in
		enemy.modulate.a = 0.0
		enemy.create_tween().tween_property(enemy, "modulate:a", 1.0, 0.3)


func _process(_delta: float) -> void:
	if not is_fighting or is_resetting or spawned.is_empty():
		return
	# Broken dummies free themselves: when none is left, the horde is defeated
	for enemy in spawned:
		if is_instance_valid(enemy) and not enemy.is_dead:
			return
	win()


func win() -> void:
	is_fighting = false
	is_cleared = true
	if player:
		player.spawn_floating_text("¡Horda derrotada!", Color(1.0, 0.85, 0.35))
	for wall in [left_wall, right_wall]:
		if is_instance_valid(wall):
			wall.queue_free()


func _on_player_died() -> void:
	if not is_fighting or is_resetting:
		return
	is_resetting = true
	# If she fell in the middle of a clash, let it finish first (it still uses the enemy)
	while player.is_clashing:
		await get_tree().process_frame
	# She falls first (death animation, enemies can't hurt her meanwhile)
	if player.has_method("play_death"):
		await player.play_death()
	# Clear the field: enemies and projectiles in the air
	for enemy in spawned:
		if is_instance_valid(enemy):
			enemy.queue_free()
	spawned.clear()
	for projectile in get_tree().get_nodes_in_group("projectiles"):
		projectile.queue_free()

	player.reset_for_retry(respawn_position)
	player.spawn_floating_text("¡Caíste! La pelea vuelve a empezar", Color(1.0, 0.4, 0.35))

	# A short breather, then the horde comes back
	await get_tree().create_timer(1.5).timeout
	spawn_enemies()
	is_resetting = false
