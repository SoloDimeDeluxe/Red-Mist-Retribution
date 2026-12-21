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


func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	handle_horizontal_movement(delta)
	handle_jump(delta)
	move_and_slide()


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
