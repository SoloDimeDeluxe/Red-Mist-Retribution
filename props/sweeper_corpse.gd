extends Node2D

# A Sweeper going down (sprites by Valentin Reyes): sparks, the tank smoking, it falls and stays
# on the floor a moment before fading out. Just a picture: it doesn't block anyone.
#
#     SweeperCorpse.spawn(parent, feet_position, facing)

const SHEET = preload("res://assets/sprites/sweeper/sweeper_death.png")
const FRAMES = 8
const FRAME_SIZE = Vector2(270, 207)
const ANCHOR = Vector2(114, 181)                     # feet, in sheet pixels (the sheet faces right)
const SPRITE_SCALE = 1.0 / 3.0                       # same as the living Sweeper
const FRAME_TIME = 0.11
const STAY_TIME = 2.5
const FADE_TIME = 0.6

var sprite: Sprite2D
var age: float = 0.0


static func spawn(parent: Node, at: Vector2, facing: int) -> void:
	var corpse = load("res://props/sweeper_corpse.gd").new()
	corpse.position = at
	parent.add_child(corpse)
	corpse.setup(facing)


func setup(facing: int) -> void:
	sprite = Sprite2D.new()
	sprite.texture = SHEET
	sprite.hframes = FRAMES
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = Vector2.ONE * SPRITE_SCALE
	sprite.flip_h = facing < 0
	var anchor_x = (FRAME_SIZE.x - ANCHOR.x) if facing < 0 else ANCHOR.x
	sprite.offset = Vector2(-anchor_x, -ANCHOR.y)
	add_child(sprite)


func _process(delta: float) -> void:
	age += delta
	sprite.frame = min(int(age / FRAME_TIME), FRAMES - 1)
	var fade_start = FRAMES * FRAME_TIME + STAY_TIME
	if age > fade_start:
		modulate.a = 1.0 - (age - fade_start) / FADE_TIME
		if modulate.a <= 0.0:
			queue_free()
