extends Node2D

# A bit of Ahn dropped by a rat or a broken crate. It pops out, falls for a moment and then
# flies to Gebura on its own (no need to chase it). Touching her adds it to Inventory.ahn.
# Look: the Ahn coin designed by Valentin (the eye of the Head, and the QR it reads every transaction with).

# "Coin_C_07.wav" - cabled_mess (freesound.org, CC0)
const CLINK = preload("res://assets/audio/sfx/ahn_pickup.ogg")
const COIN_VALUE = 5
const TEXTURE = preload("res://assets/sprites/items/ahn_coin.png")

@export var placed: bool = false     # placed in the level: floats in place until she touches it
var value: int = COIN_VALUE
var velocity: Vector2 = Vector2.ZERO
var age: float = 0.0
var collected: bool = false


# Drops a handful of coins adding up to about "total" Ahn
static func spawn(parent: Node, at: Vector2, total: int) -> void:
	var script = load("res://props/ahn_coin.gd")
	var count = max(1, int(round(total / float(COIN_VALUE))))
	for i in count:
		var coin = script.new()
		coin.value = COIN_VALUE
		coin.velocity = Vector2(randf_range(-70, 70), randf_range(-190, -120))
		coin.z_index = 15
		parent.add_child(coin)
		coin.global_position = at


func _process(delta: float) -> void:
	if collected:
		return
	age += delta
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if placed:
		# (her position is the middle of her body)
		if player and abs(global_position.x - player.global_position.x) < 14.0 and abs(global_position.y - player.global_position.y) < 28.0:
			collect()
		queue_redraw()
		return
	if age < 0.45 or player == null:
		# First it bounces out
		velocity.y += 600.0 * delta
		position += velocity * delta
	else:
		# Then it goes to her, faster and faster
		var target = player.global_position
		var speed = 180.0 + (age - 0.45) * 700.0
		global_position = global_position.move_toward(target, speed * delta)
		if global_position.distance_to(target) < 8.0:
			collect()
	queue_redraw()


func collect() -> void:
	collected = true
	Inventory.add_ahn(value)
	var sound = AudioStreamPlayer.new()
	sound.stream = CLINK
	sound.bus = "SFX"
	sound.volume_db = -10.0
	sound.pitch_scale = randf_range(0.95, 1.15)
	get_tree().current_scene.add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)
	queue_free()


func _draw() -> void:
	# Spinning coin: gets thinner and wider
	var squash = abs(cos(age * (4.0 if placed else 9.0))) * 0.7 + 0.3
	var bob = Vector2(0, sin(age * 3.0) * 2.0) if placed else Vector2.ZERO
	draw_set_transform(bob, 0.0, Vector2(squash, 1.0))
	var radius = 6.0 if placed else 4.5
	draw_texture_rect(TEXTURE, Rect2(-radius, -radius, radius * 2.0, radius * 2.0), false)
