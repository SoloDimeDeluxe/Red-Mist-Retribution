extends CharacterBody2D

# Movement tuning (exported so they can be tweaked from the Inspector while testing)
@export var move_speed: float = 140.0
@export var acceleration: float = 1200.0
@export var friction: float = 1400.0

# Jump tuning
@export var jump_velocity: float = -320.0
@export var gravity: float = 900.0
@export var fall_gravity_multiplier: float = 1.5   # falls faster than it rises, feels less floaty
@export var max_fall_speed: float = 400.0
@export var jump_cut_multiplier: float = 0.5       # releasing jump early makes a shorter jump

# Game feel helpers
@export var coyote_time: float = 0.1               # can still jump shortly after leaving a ledge
@export var jump_buffer_time: float = 0.1          # jump pressed slightly before landing still counts

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var facing_direction: int = 1                      # 1 = right, -1 = left (used later for attacks)

# Placeholder poses taken from Gebura's Library of Ruina sprites.
# The art faces LEFT by default. Each offset puts the feet on the node's origin.
# Textures are 3x the in-game size (Sprite2D is scaled to 1/3) so they stay sharp with canvas_items stretch.
const POSES = {
	"idle": {"texture": preload("res://assets/sprites/gebura/gebura_idle.png"), "offset": Vector2(-48, -159)},
	"move": {"texture": preload("res://assets/sprites/gebura/gebura_move.png"), "offset": Vector2(-83, -135)},
	"slash": {"texture": preload("res://assets/sprites/gebura/gebura_slash.png"), "offset": Vector2(-39, -150)},
	"pierce": {"texture": preload("res://assets/sprites/gebura/gebura_pierce.png"), "offset": Vector2(-207, -140)},
	"blunt": {"texture": preload("res://assets/sprites/gebura/gebura_blunt.png"), "offset": Vector2(-56, -177)},
	"block": {"texture": preload("res://assets/sprites/gebura/gebura_block.png"), "offset": Vector2(-51, -157)},
	"evade": {"texture": preload("res://assets/sprites/gebura/gebura_evade.png"), "offset": Vector2(-137, -151)},
	"damaged": {"texture": preload("res://assets/sprites/gebura/gebura_damaged.png"), "offset": Vector2(-45, -197)},
}

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D

var current_pose: String = ""


func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	handle_horizontal_movement(delta)
	handle_jump(delta)
	move_and_slide()
	update_visuals()


func _ready() -> void:
	set_pose("idle")


func apply_gravity(delta: float) -> void:
	if is_on_floor():
		return

	var current_gravity = gravity
	# Stronger gravity while falling
	if velocity.y > 0:
		current_gravity *= fall_gravity_multiplier

	velocity.y = min(velocity.y + current_gravity * delta, max_fall_speed)


func handle_horizontal_movement(delta: float) -> void:
	var input_direction = Input.get_axis("move_left", "move_right")

	if input_direction != 0:
		velocity.x = move_toward(velocity.x, input_direction * move_speed, acceleration * delta)
		facing_direction = sign(input_direction)
	else:
		velocity.x = move_toward(velocity.x, 0, friction * delta)


func handle_jump(delta: float) -> void:
	# Coyote time: refresh while grounded, count down in the air
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer -= delta

	# Jump buffer: remember a jump press for a short moment
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer -= delta

	# Jump if a press is buffered and we are (or just were) on the ground
	if jump_buffer_timer > 0 and coyote_timer > 0:
		velocity.y = jump_velocity
		jump_buffer_timer = 0
		coyote_timer = 0

	# Variable jump height: cut the jump when the button is released early
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= jump_cut_multiplier


func update_visuals() -> void:
	# The art faces left, so flip the whole Visual node when facing right
	visual.scale.x = -facing_direction

	if is_on_floor():
		if abs(velocity.x) > 10.0:
			set_pose("move")
		else:
			set_pose("idle")
	else:
		set_pose("move")


func set_pose(pose_name: String) -> void:
	if pose_name == current_pose:
		return
	current_pose = pose_name
	sprite.texture = POSES[pose_name]["texture"]
	sprite.offset = POSES[pose_name]["offset"]
