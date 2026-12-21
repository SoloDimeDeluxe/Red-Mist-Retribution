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

# Level Slash tuning
@export var attack_friction: float = 600.0         # how fast the attack lunge slows down
@export var hitstop_duration: float = 0.05         # tiny freeze when a hit connects
@export var show_attack_debug: bool = true         # draws the hitbox while it is active

# Dash tuning
@export var dash_speed: float = 340.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.35
@export var dash_ghost_interval: float = 0.03      # how often an afterimage is left behind

# Spear (attack during a dash): a fast piercing thrust that uses charges
@export var spear_speed: float = 380.0
@export var spear_max_charges: int = 3
@export var spear_recharge_time: float = 1.5      # seconds to get one charge back

# Upstanding Slash (air attacks). Unlocked at K Corp. in the story; on for testing.
@export var has_upstanding_slash: bool = true
@export var upstanding_hover_hits: int = 3         # air slashes per jump that keep Gebura floating
@export var upstanding_lift: float = -60.0         # small upward push on each floating slash
@export var upstanding_hover_gravity: float = 0.15 # gravity multiplier while a floating slash is active

# Which sprite set Gebura uses. Later the story will change this; for now pick it here.
@export_enum("fixer", "mimicry", "ego") var appearance: String = "fixer"
# Testing only: R cycles appearances, 1 plays Greater Split: Vertical, 2 plays Greater Split: Horizontal
@export var debug_ego_controls: bool = true

# Drop-through platforms (one-way platforms live on physics layer 2)
@export var drop_through_time: float = 0.2

# Placeholder poses taken from Gebura's Library of Ruina sprites, one set per appearance:
#   fixer   = Kali in her suit (start of the game)
#   mimicry = black coat with Mimicry
#   ego     = Red Mist E.G.O.
# The art faces LEFT by default. Each offset puts the feet on the node's origin.
# Textures are 3x the in-game size (Sprite2D is scaled to 1/3) so they stay sharp with canvas_items stretch.
const APPEARANCES = {
	"fixer": {
		"idle": {"texture": preload("res://assets/sprites/gebura/gebura_idle.png"), "offset": Vector2(-48, -159)},
		"move": {"texture": preload("res://assets/sprites/gebura/gebura_move.png"), "offset": Vector2(-83, -135)},
		"slash": {"texture": preload("res://assets/sprites/gebura/gebura_slash.png"), "offset": Vector2(-39, -150)},
		"pierce": {"texture": preload("res://assets/sprites/gebura/gebura_pierce.png"), "offset": Vector2(-207, -140)},
		"blunt": {"texture": preload("res://assets/sprites/gebura/gebura_blunt.png"), "offset": Vector2(-56, -177)},
		"block": {"texture": preload("res://assets/sprites/gebura/gebura_block.png"), "offset": Vector2(-51, -157)},
		"evade": {"texture": preload("res://assets/sprites/gebura/gebura_evade.png"), "offset": Vector2(-137, -151)},
		"damaged": {"texture": preload("res://assets/sprites/gebura/gebura_damaged.png"), "offset": Vector2(-45, -197)},
	},
	"mimicry": {
		"idle": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_idle.png"), "offset": Vector2(-147, -146)},
		"move": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_move.png"), "offset": Vector2(-102, -121)},
		"slash": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_slash.png"), "offset": Vector2(-130, -158)},
		"pierce": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_pierce.png"), "offset": Vector2(-257, -122)},
		"blunt": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_blunt.png"), "offset": Vector2(-65, -188)},
		"block": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_block.png"), "offset": Vector2(-88, -125)},
		"evade": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_evade.png"), "offset": Vector2(-179, -141)},
		"damaged": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_damaged.png"), "offset": Vector2(-153, -148)},
		"vertical_1": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_1.png"), "offset": Vector2(-50, -261)},
		"vertical_2": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_2.png"), "offset": Vector2(-203, -148)},
		"vertical_3": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_3.png"), "offset": Vector2(-210, -150)},
		"vertical_4": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_4.png"), "offset": Vector2(-214, -148)},
		"vertical_5": {"texture": preload("res://assets/sprites/gebura/mimicry/gebura_mimicry_vertical_5.png"), "offset": Vector2(-151, -148)},
	},
	"ego": {
		"idle": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_idle.png"), "offset": Vector2(-99, -147)},
		"move": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_move.png"), "offset": Vector2(-69, -129)},
		"slash": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_slash.png"), "offset": Vector2(-325, -221)},
		"pierce": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_pierce.png"), "offset": Vector2(-339, -123)},
		"blunt": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_blunt.png"), "offset": Vector2(-120, -177)},
		"block": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_block.png"), "offset": Vector2(-85, -150)},
		"evade": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_evade.png"), "offset": Vector2(-216, -152)},
		"vertical_1": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_1.png"), "offset": Vector2(-50, -262)},
		"vertical_2": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_2.png"), "offset": Vector2(-204, -168)},
		"vertical_3": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_3.png"), "offset": Vector2(-208, -173)},
		"vertical_4": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_4.png"), "offset": Vector2(-211, -149)},
		"vertical_5": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_5.png"), "offset": Vector2(-162, -176)},
		"vertical_6": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_vertical_6.png"), "offset": Vector2(-363, -249)},
		"horizontal_1": {"texture": preload("res://assets/sprites/gebura/ego/gebura_ego_horizontal_1.png"), "offset": Vector2(-80, -244)},
	},
}

# Level Slash: 3-hit ground combo. Times are seconds from the start of each hit.
# windup_pose is shown before active_start (empty = use the main pose from the start).
# hitbox_offset is for facing right; it gets mirrored when facing left.
const GROUND_COMBO = [
	{"windup_pose": "", "pose": "slash", "duration": 0.30, "active_start": 0.06, "active_end": 0.14,
		"damage": 10, "lunge": 80.0, "hitbox_offset": Vector2(24, -4), "hitbox_size": Vector2(40, 34)},
	{"windup_pose": "", "pose": "pierce", "duration": 0.30, "active_start": 0.06, "active_end": 0.14,
		"damage": 10, "lunge": 100.0, "hitbox_offset": Vector2(30, -2), "hitbox_size": Vector2(52, 20)},
	{"windup_pose": "blunt", "pose": "slash", "duration": 0.45, "active_start": 0.14, "active_end": 0.24,
		"damage": 20, "lunge": 160.0, "hitbox_offset": Vector2(26, -6), "hitbox_size": Vector2(48, 40)},
]

# Upward slash (hold up + attack), on the ground or in the air
const UP_ATTACK = {"windup_pose": "", "pose": "blunt", "duration": 0.30, "active_start": 0.05, "active_end": 0.15,
	"damage": 10, "lunge": 0.0, "hitbox_offset": Vector2(4, -40), "hitbox_size": Vector2(44, 36)}

# Spear: fast thrust forward that ignores gravity and goes through enemies
const SPEAR_ATTACK = {"windup_pose": "", "pose": "pierce", "duration": 0.32, "active_start": 0.0, "active_end": 0.18,
	"damage": 15, "lunge": 0.0, "hitbox_offset": Vector2(34, -2), "hitbox_size": Vector2(64, 18),
	"is_spear": true}

# Upstanding Slash: chainable air slash that keeps Gebura slightly suspended
const UPSTANDING_SLASH = {"windup_pose": "", "pose": "slash", "duration": 0.26, "active_start": 0.04, "active_end": 0.14,
	"damage": 10, "lunge": 0.0, "hitbox_offset": Vector2(24, -6), "hitbox_size": Vector2(42, 38),
	"is_upstanding": true}

# Greater Split (E.G.O. pages). The frames come from the current appearance (vertical_1, vertical_2...).
# For now they are triggered with the debug keys; later they will need a full Rage Bar.
const GREATER_SPLIT_VERTICAL = {"windup_pose": "", "pose": "idle", "duration": 0.7, "active_start": 0.3, "active_end": 0.45,
	"damage": 60, "lunge": 120.0, "hitbox_offset": Vector2(30, -20), "hitbox_size": Vector2(56, 70),
	"frame_prefix": "vertical", "frame_time": 0.1}
const GREATER_SPLIT_HORIZONTAL = {"windup_pose": "", "pose": "idle", "duration": 0.6, "active_start": 0.2, "active_end": 0.4,
	"damage": 40, "lunge": 60.0, "hitbox_offset": Vector2(20, -10), "hitbox_size": Vector2(140, 50),
	"frame_prefix": "horizontal", "frame_time": 0.1}

# Single attack while airborne (before Upstanding Slash is unlocked: one per jump) (one per jump until Upstanding Slash is unlocked)
const AIR_ATTACK = {"windup_pose": "", "pose": "slash", "duration": 0.28, "active_start": 0.04, "active_end": 0.14,
	"damage": 10, "lunge": 0.0, "hitbox_offset": Vector2(22, 0), "hitbox_size": Vector2(40, 40)}

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var hitbox_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var hitbox_debug: ColorRect = $AttackHitbox/DebugRect

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var facing_direction: int = 1                      # 1 = right, -1 = left
var current_pose: String = ""

# Attack state
var is_attacking: bool = false
var current_attack: Dictionary = {}
var combo_step: int = 0                            # 1..3 during the ground combo, 0 otherwise
var attack_timer: float = 0.0
var attack_queued: bool = false                    # attack pressed during a hit, chains the next one
var air_attack_used: bool = false
var hit_targets: Array = []                        # hurtboxes already hit by the current swing

# Dash state
var is_dashing: bool = false
var dash_direction: int = 1
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_ghost_timer: float = 0.0
var air_dash_used: bool = false

# Spear state
var spear_charges: int = 3
var spear_recharge_timer: float = 0.0

# Upstanding Slash state
var air_slash_count: int = 0                       # air slashes done in the current jump
var is_hovering: bool = false                      # current air slash is keeping Gebura up

# Drop-through state
var drop_through_timer: float = 0.0


func _ready() -> void:
	spear_charges = spear_max_charges
	set_pose("idle")
	hitbox_debug.visible = false


func _physics_process(delta: float) -> void:
	update_timers(delta)
	handle_dash_input()

	if is_dashing:
		update_dash(delta)
	else:
		apply_gravity(delta)
		handle_debug_input()
		handle_attack_input()
		if is_attacking:
			update_attack(delta)
		handle_horizontal_movement(delta)
		handle_jump(delta)

	move_and_slide()

	if is_on_floor():
		air_attack_used = false
		air_dash_used = false
		air_slash_count = 0

	update_visuals()


func apply_gravity(delta: float) -> void:
	# Spear flies straight, like the dash
	if is_spear_active():
		velocity.y = 0
		return

	if is_on_floor():
		return

	var current_gravity = gravity
	# Stronger gravity while falling
	if velocity.y > 0:
		current_gravity *= fall_gravity_multiplier
	# Upstanding Slash floats Gebura while it swings
	if is_attacking and is_hovering:
		current_gravity *= upstanding_hover_gravity

	velocity.y = min(velocity.y + current_gravity * delta, max_fall_speed)


func handle_horizontal_movement(delta: float) -> void:
	# Spear: full speed while the thrust is active, then it slows down
	if is_attacking and current_attack.get("is_spear", false):
		if is_spear_active():
			velocity.x = facing_direction * spear_speed
		else:
			velocity.x = move_toward(velocity.x, 0, attack_friction * delta)
		return

	# During a ground attack the lunge just slows down, no steering
	if is_attacking and is_on_floor():
		velocity.x = move_toward(velocity.x, 0, attack_friction * delta)
		return

	var input_direction = Input.get_axis("move_left", "move_right")

	if input_direction != 0:
		velocity.x = move_toward(velocity.x, input_direction * move_speed, acceleration * delta)
		# Facing is locked while attacking
		if not is_attacking:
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

	# Can't jump in the middle of a ground attack (the buffer keeps the press for later)
	if is_attacking and is_on_floor():
		return

	# Pressing down while standing on a one-way platform drops through it
	if Input.is_action_just_pressed("move_down") and is_on_one_way_platform():
		drop_through_platform()
		coyote_timer = 0
		return

	# Jump if a press is buffered and we are (or just were) on the ground
	if jump_buffer_timer > 0 and coyote_timer > 0:
		velocity.y = jump_velocity
		jump_buffer_timer = 0
		coyote_timer = 0

	# Variable jump height: cut the jump when the button is released early
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= jump_cut_multiplier


# ---------- Level Slash ----------

func handle_debug_input() -> void:
	if not debug_ego_controls:
		return

	# Cycle fixer -> mimicry -> ego
	if Input.is_action_just_pressed("manifest_ego"):
		var order = ["fixer", "mimicry", "ego"]
		appearance = order[(order.find(appearance) + 1) % order.size()]
		current_pose = ""   # force the sprite to refresh with the new set

	if is_attacking or not is_on_floor():
		return
	if Input.is_action_just_pressed("ego_vertical") and has_frames("vertical"):
		combo_step = 0
		start_attack(GREATER_SPLIT_VERTICAL)
		velocity.x = facing_direction * GREATER_SPLIT_VERTICAL["lunge"]
	elif Input.is_action_just_pressed("ego_horizontal") and has_frames("horizontal"):
		combo_step = 0
		start_attack(GREATER_SPLIT_HORIZONTAL)
		velocity.x = facing_direction * GREATER_SPLIT_HORIZONTAL["lunge"]


func handle_attack_input() -> void:
	if not Input.is_action_just_pressed("attack"):
		return

	if is_attacking:
		# Pressing again during a ground hit queues the next hit of the combo
		if combo_step > 0 and combo_step < GROUND_COMBO.size():
			attack_queued = true
		# Air slashes can also be chained
		elif current_attack.get("is_upstanding", false):
			attack_queued = true
		return

	var holding_up = Input.is_action_pressed("move_up")

	if is_on_floor():
		if holding_up:
			combo_step = 0
			start_attack(UP_ATTACK)
		else:
			start_ground_step(1)
	elif holding_up and (has_upstanding_slash or not air_attack_used):
		air_attack_used = true
		combo_step = 0
		start_attack(UP_ATTACK)
	elif has_upstanding_slash:
		start_upstanding_slash()
	elif not air_attack_used:
		air_attack_used = true
		combo_step = 0
		start_attack(AIR_ATTACK)


func start_upstanding_slash() -> void:
	combo_step = 0
	# Alternate poses so consecutive air slashes look different
	var attack_data = UPSTANDING_SLASH.duplicate()
	attack_data["pose"] = "slash" if air_slash_count % 2 == 0 else "pierce"
	start_attack(attack_data)

	# Only the first few slashes of a jump keep Gebura in the air
	air_slash_count += 1
	is_hovering = air_slash_count <= upstanding_hover_hits
	if is_hovering:
		velocity.y = min(velocity.y, upstanding_lift)


func start_ground_step(step: int) -> void:
	combo_step = step
	start_attack(GROUND_COMBO[step - 1])
	# Small forward slide, like the lunges in Library of Ruina
	velocity.x = facing_direction * current_attack["lunge"]


func start_attack(attack_data: Dictionary) -> void:
	is_attacking = true
	current_attack = attack_data
	is_hovering = false
	attack_timer = 0.0
	attack_queued = false
	hit_targets.clear()

	# Place and size the hitbox in front of Gebura
	var hitbox_size: Vector2 = attack_data["hitbox_size"]
	var hitbox_offset: Vector2 = attack_data["hitbox_offset"]
	hitbox_shape.shape.size = hitbox_size
	attack_hitbox.position = Vector2(hitbox_offset.x * facing_direction, hitbox_offset.y)
	hitbox_debug.size = hitbox_size
	hitbox_debug.position = -hitbox_size / 2


func update_attack(delta: float) -> void:
	attack_timer += delta

	# Leave afterimages while the Spear is flying
	if is_spear_active():
		dash_ghost_timer -= delta
		if dash_ghost_timer <= 0:
			spawn_dash_ghost()
			dash_ghost_timer = dash_ghost_interval

	var is_active = attack_timer >= current_attack["active_start"] and attack_timer <= current_attack["active_end"]
	hitbox_debug.visible = is_active and show_attack_debug
	if is_active:
		check_hits()

	if attack_timer >= current_attack["duration"]:
		var can_chain = attack_queued and combo_step > 0 and combo_step < GROUND_COMBO.size() and is_on_floor()
		var can_chain_air = attack_queued and current_attack.get("is_upstanding", false) and not is_on_floor()
		if can_chain:
			start_ground_step(combo_step + 1)
		elif can_chain_air:
			start_upstanding_slash()
		else:
			end_attack()


func end_attack() -> void:
	is_attacking = false
	is_hovering = false
	combo_step = 0
	attack_queued = false
	hitbox_debug.visible = false


func check_hits() -> void:
	for area in attack_hitbox.get_overlapping_areas():
		if area in hit_targets:
			continue
		hit_targets.append(area)

		# Hurtboxes are direct children of whatever can be hit
		var target = area.get_parent()
		if target.has_method("take_hit"):
			target.take_hit(current_attack["damage"], facing_direction)
			apply_hitstop()


func apply_hitstop() -> void:
	# Slow time almost to a stop for a moment so the hit feels heavy
	Engine.time_scale = 0.05
	await get_tree().create_timer(hitstop_duration, true, false, true).timeout
	Engine.time_scale = 1.0


# ---------- Dash ----------

func update_timers(delta: float) -> void:
	if dash_cooldown_timer > 0:
		dash_cooldown_timer -= delta

	# Spear charges come back one at a time
	if spear_charges < spear_max_charges:
		spear_recharge_timer -= delta
		if spear_recharge_timer <= 0:
			spear_charges += 1
			spear_recharge_timer = spear_recharge_time

	# Turn one-way platform collisions back on after dropping through
	if drop_through_timer > 0:
		drop_through_timer -= delta
		if drop_through_timer <= 0:
			set_collision_mask_value(2, true)


func handle_dash_input() -> void:
	if not Input.is_action_just_pressed("dash"):
		return
	# No dash while attacking, during another dash, on cooldown, or twice in the air
	if is_dashing or is_attacking or dash_cooldown_timer > 0:
		return
	if not is_on_floor() and air_dash_used:
		return

	start_dash()


func start_dash() -> void:
	is_dashing = true
	dash_timer = dash_duration
	dash_ghost_timer = 0.0
	if not is_on_floor():
		air_dash_used = true

	# Dash where the player is pushing, or where Gebura is facing
	var input_direction = Input.get_axis("move_left", "move_right")
	if input_direction != 0:
		facing_direction = sign(input_direction)
	dash_direction = facing_direction


func update_dash(delta: float) -> void:
	# Attack during the dash turns it into a Spear (if there are charges left)
	if Input.is_action_just_pressed("attack") and spear_charges > 0:
		start_spear()
		return

	# Straight horizontal burst, gravity ignored
	velocity = Vector2(dash_direction * dash_speed, 0)

	dash_ghost_timer -= delta
	if dash_ghost_timer <= 0:
		spawn_dash_ghost()
		dash_ghost_timer = dash_ghost_interval

	dash_timer -= delta
	if dash_timer <= 0:
		end_dash()


func end_dash() -> void:
	is_dashing = false
	dash_cooldown_timer = dash_cooldown
	# Keep normal running speed so the dash flows into movement
	velocity.x = dash_direction * move_speed


func start_spear() -> void:
	# The dash ends and flows straight into the thrust
	is_dashing = false
	dash_cooldown_timer = dash_cooldown
	spear_charges -= 1
	if spear_recharge_timer <= 0:
		spear_recharge_timer = spear_recharge_time
	combo_step = 0
	facing_direction = dash_direction
	start_attack(SPEAR_ATTACK)


func is_spear_active() -> bool:
	return is_attacking and current_attack.get("is_spear", false) and attack_timer <= current_attack["active_end"]


func spawn_dash_ghost() -> void:
	# Fading red copy of the current pose, left in the world behind Gebura
	var ghost = Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.offset = sprite.offset
	ghost.centered = false
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ghost.scale = Vector2(visual.scale.x * sprite.scale.x, sprite.scale.y)
	ghost.modulate = Color(1.0, 0.25, 0.25, 0.5)
	get_parent().add_child(ghost)
	ghost.global_position = visual.global_position

	var tween = ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


# ---------- Drop-through platforms ----------

func is_on_one_way_platform() -> bool:
	if not is_on_floor():
		return false
	# Test a tiny move down (without actually moving) to see what we are standing on.
	# Slide collisions are not reliable here: standing still on the floor may not register any.
	var collision = move_and_collide(Vector2(0, 2), true)
	if collision == null:
		return false
	var collider = collision.get_collider()
	return collider is CollisionObject2D and collider.get_collision_layer_value(2)


func drop_through_platform() -> void:
	# Ignore layer 2 for a moment and nudge down so we fall off the platform
	set_collision_mask_value(2, false)
	drop_through_timer = drop_through_time
	position.y += 2


# ---------- Visuals ----------

func update_visuals() -> void:
	# The art faces left, so flip the whole Visual node when facing right
	visual.scale.x = -facing_direction

	if is_dashing:
		set_pose("move")
		return

	if is_attacking and current_attack.has("frame_prefix"):
		# Multi-frame attack: step through prefix_1, prefix_2... over time
		var frame_count = count_frames(current_attack["frame_prefix"])
		var frame_index = min(int(attack_timer / current_attack["frame_time"]), frame_count - 1)
		set_pose("%s_%d" % [current_attack["frame_prefix"], frame_index + 1])
		return

	if is_attacking:
		var windup_pose: String = current_attack["windup_pose"]
		if windup_pose != "" and attack_timer < current_attack["active_start"]:
			set_pose(windup_pose)
		else:
			set_pose(current_attack["pose"])
		return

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

	# If the current appearance doesn't have this pose, fall back to its idle
	var poses: Dictionary = APPEARANCES[appearance]
	var pose_data: Dictionary = poses.get(pose_name, poses["idle"])
	sprite.texture = pose_data["texture"]
	sprite.offset = pose_data["offset"]


func count_frames(prefix: String) -> int:
	var poses: Dictionary = APPEARANCES[appearance]
	var count = 0
	while poses.has("%s_%d" % [prefix, count + 1]):
		count += 1
	return count


func has_frames(prefix: String) -> bool:
	return count_frames(prefix) > 0
