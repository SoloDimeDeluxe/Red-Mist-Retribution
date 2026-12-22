extends StaticBody2D

# Wooden crate: solid (you can stand on it), breaks with one hit and drops Ahn.
# Gebura can also hide behind it (down next to it): see "Hiding behind crates" in player.gd.
# It's on its own physics layer (3): Gebura and the rats bump into it, the Sweepers walk right through it
# and don't even see it (it doesn't block their view either).
# Sprites: "Caja de Madera" sheet by Valentin Reyes (9 looks, picked at random, and the break frames).

# Wood breaking: generated for the game
const BREAK_SOUND = preload("res://assets/audio/sfx/crate_break.ogg")
const VARIANTS = [
	preload("res://assets/sprites/props/crate_variant_1.png"),
	preload("res://assets/sprites/props/crate_variant_2.png"),
	preload("res://assets/sprites/props/crate_variant_3.png"),
	preload("res://assets/sprites/props/crate_variant_4.png"),
	preload("res://assets/sprites/props/crate_variant_5.png"),     # with a cloth over it
	preload("res://assets/sprites/props/crate_variant_6.png"),     # tied with rope
	preload("res://assets/sprites/props/crate_variant_7.png"),     # metal corners
	preload("res://assets/sprites/props/crate_variant_8.png"),     # hazard stripes
	preload("res://assets/sprites/props/crate_variant_9.png"),     # painted emblem
]
const PLAIN_VARIANTS = [0, 1, 2, 3]   # the ones that look like the crate in the break frames
const BREAK_FRAMES = [
	preload("res://assets/sprites/props/crate_break_1.png"),
	preload("res://assets/sprites/props/crate_break_2.png"),     # cracked
	preload("res://assets/sprites/props/crate_break_3.png"),     # caving in
	preload("res://assets/sprites/props/crate_break_4.png"),     # bursting
	preload("res://assets/sprites/props/crate_break_5.png"),     # pile of planks
]
const BREAK_FRAME_CRATE_WIDTH = 146.0   # width of the whole crate in the break frames (to keep their scale)

@export var hits_to_break: int = 1
@export var ahn_drop_min: int = 10
@export var ahn_drop_max: int = 20
@export var width: float = 32.0
@export var variant: int = -1          # -1 = random look

var size: Vector2 = Vector2(32, 32)    # set from the look's proportions (the player reads it to hide behind)
var texture: Texture2D
var hits: int = 0
var shake: float = 0.0
var broken: bool = false
var break_frame: int = -1              # which break frame is showing once it's smashed


func _ready() -> void:
	add_to_group("hide_spots")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if variant < 0 or variant >= VARIANTS.size():
		variant = randi() % VARIANTS.size()
	texture = VARIANTS[variant]
	size = Vector2(width, width * texture.get_height() / float(texture.get_width()))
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
	remove_from_group("hide_spots")
	get_tree().call_group("noise_listeners", "hear_noise", global_position, 220.0)   # loud
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	var AhnCoin = load("res://props/ahn_coin.gd")
	AhnCoin.spawn(get_tree().current_scene, global_position + Vector2(0, -size.y / 2.0), randi_range(ahn_drop_min, ahn_drop_max))
	var sound = AudioStreamPlayer.new()
	sound.stream = BREAK_SOUND
	sound.bus = "SFX"
	sound.volume_db = -4.0
	get_tree().current_scene.add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)
	# Break animation: (caving in, for the plain ones) -> bursting -> pile of planks, which stays a bit and fades
	var frames = [2, 3, 4] if variant in PLAIN_VARIANTS else [3, 4]
	var tween = create_tween()
	for frame in frames:
		tween.tween_callback(show_break_frame.bind(frame))
		tween.tween_interval(0.07 if frame < 4 else 1.2)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)


func show_break_frame(frame: int) -> void:
	break_frame = frame
	queue_redraw()


func _draw() -> void:
	var offset = Vector2(randf_range(-1.5, 1.5), 0) if shake > 0 else Vector2.ZERO
	var tint = Color(0.9, 0.9, 0.95)
	if break_frame >= 0 or (hits > 0 and variant in PLAIN_VARIANTS):
		# Frames of the break sheet, all at the same scale, standing on the same spot
		var frame_texture: Texture2D = BREAK_FRAMES[break_frame if break_frame >= 0 else 1]
		var scale_factor = width / BREAK_FRAME_CRATE_WIDTH
		var frame_size = Vector2(frame_texture.get_width(), frame_texture.get_height()) * scale_factor
		draw_texture_rect(frame_texture, Rect2(Vector2(-frame_size.x / 2.0, -frame_size.y) + offset, frame_size), false, tint)
		return
	var rect = Rect2(Vector2(-size.x / 2.0, -size.y) + offset, size)
	draw_texture_rect(texture, rect, false, tint)
	if hits > 0:
		# The decorated ones crack with a couple of lines
		draw_line(rect.position + Vector2(size.x * 0.3, size.y * 0.15), rect.position + Vector2(size.x * 0.45, size.y * 0.5), Color(0.12, 0.08, 0.04), 1.2)
		draw_line(rect.position + Vector2(size.x * 0.45, size.y * 0.5), rect.position + Vector2(size.x * 0.38, size.y * 0.7), Color(0.12, 0.08, 0.04), 1.0)
