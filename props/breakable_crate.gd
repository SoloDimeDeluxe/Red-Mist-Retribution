extends StaticBody2D

# Wooden crate: solid (you can stand on it), breaks after a couple of hits and drops Ahn.
# Gebura can also hide behind it (down next to it): see "Hiding behind crates" in player.gd.
# Drawn with the crate taken from Valentin's background art (or a simple drawn box if there's no texture). The Sweepers ignore it (it only takes
# Gebura's hits: its hurtbox is on the enemies' hurtbox layer, which their attacks don't target).

# Wood breaking: generated for the game
const BREAK_SOUND = preload("res://assets/audio/sfx/crate_break.ogg")

@export var hits_to_break: int = 2
@export var ahn_drop_min: int = 10
@export var ahn_drop_max: int = 20
@export var size: Vector2 = Vector2(32, 28)
@export var texture: Texture2D = preload("res://assets/sprites/props/crate.png")

var hits: int = 0
var shake: float = 0.0
var broken: bool = false


func _ready() -> void:
	add_to_group("hide_spots")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var body_shape = RectangleShape2D.new()
	body_shape.size = size
	$CollisionShape2D.shape = body_shape
	$CollisionShape2D.position = Vector2(0, -size.y / 2.0)
	var hurt_shape = RectangleShape2D.new()
	hurt_shape.size = size + Vector2(4, 4)
	$Hurtbox/CollisionShape2D.shape = hurt_shape
	$Hurtbox/CollisionShape2D.position = Vector2(0, -size.y / 2.0)


func _process(delta: float) -> void:
	if shake > 0:
		shake = max(shake - delta, 0.0)
		queue_redraw()


# Gebura crouches behind it: its body steps aside so she fits, and it's drawn in front of her
func set_hiding(hiding: bool) -> void:
	$CollisionShape2D.set_deferred("disabled", hiding)
	z_index = 10 if hiding else 0


func take_hit(_damage: int, _from_direction: int, _damage_type: String = "") -> void:
	if broken:
		return
	hits += 1
	shake = 0.15
	queue_redraw()
	if hits >= hits_to_break:
		smash()


func resists(_damage_type: String) -> bool:
	return false


func smash() -> void:
	broken = true
	var AhnCoin = load("res://props/ahn_coin.gd")
	AhnCoin.spawn(get_tree().current_scene, global_position + Vector2(0, -size.y / 2.0), randi_range(ahn_drop_min, ahn_drop_max))
	# Splinters
	var bits = CPUParticles2D.new()
	bits.one_shot = true
	bits.amount = 14
	bits.lifetime = 0.6
	bits.explosiveness = 1.0
	bits.direction = Vector2(0, -1)
	bits.spread = 70.0
	bits.initial_velocity_min = 80.0
	bits.initial_velocity_max = 170.0
	bits.gravity = Vector2(0, 600)
	bits.scale_amount_min = 1.5
	bits.scale_amount_max = 3.0
	bits.color = Color(0.55, 0.4, 0.22)
	get_tree().current_scene.add_child(bits)
	bits.global_position = global_position + Vector2(0, -size.y / 2.0)
	bits.emitting = true
	get_tree().create_timer(1.0).timeout.connect(bits.queue_free)
	var sound = AudioStreamPlayer.new()
	sound.stream = BREAK_SOUND
	sound.bus = "SFX"
	sound.volume_db = -4.0
	get_tree().current_scene.add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)
	queue_free()


func _draw() -> void:
	var offset = Vector2(randf_range(-1.5, 1.5), 0) if shake > 0 else Vector2.ZERO
	var rect = Rect2(Vector2(-size.x / 2.0, -size.y) + offset, size)
	if texture:
		draw_texture_rect(texture, rect, false, Color(0.9, 0.9, 0.95))
		if hits > 0:
			draw_line(rect.position + Vector2(4, 2), rect.position + Vector2(9, 10), Color(0.12, 0.08, 0.04), 1.2)
			draw_line(rect.position + Vector2(9, 10), rect.position + Vector2(7, 14), Color(0.12, 0.08, 0.04), 1.0)
		return
	draw_rect(rect, Color(0.5, 0.36, 0.2))
	draw_rect(rect, Color(0.25, 0.17, 0.09), false, 1.5)
	draw_line(rect.position, rect.end, Color(0.3, 0.2, 0.1), 1.5)
	draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y), Color(0.3, 0.2, 0.1), 1.5)
	if hits > 0:
		# Cracked after the first hit
		draw_line(rect.position + Vector2(4, 3), rect.position + Vector2(9, 11), Color(0.15, 0.1, 0.05), 1.0)
