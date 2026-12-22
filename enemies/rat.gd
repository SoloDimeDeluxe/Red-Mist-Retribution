extends CharacterBody2D

# Rat: small enemy that lives up on the rooftops. Unlike the Sweepers, Gebura CAN kill these:
# they bite for normal damage (blockable and parryable), go down in a few hits and drop Ahn.
# Placeholder look for now (drawn in code) until the sprites exist.
#
# Behaviour: wanders along its platform without falling off, runs at Gebura when she gets close
# on its level, stops, crouches for a moment (the tell) and lunges to bite.

@export var max_hp: int = 24
@export var bite_damage: int = 10
@export var walk_speed: float = 28.0
@export var run_speed: float = 95.0
@export var notice_range: float = 110.0
@export var bite_range: float = 26.0
@export var windup_time: float = 0.35
@export var lunge_speed: float = 170.0
@export var bite_cooldown: float = 0.9
@export var ahn_drop_min: int = 5
@export var ahn_drop_max: int = 15
@export var gravity: float = 900.0

enum State { WANDER, CHASE, WINDUP, LUNGE, HURT, DEAD }

var state: State = State.WANDER
var state_time: float = 0.0
var facing: int = -1
var hp: int = 0
var cooldown: float = 0.0
var wander_turn_time: float = 2.0
var has_bitten: bool = false
var is_dead: bool = false
var flash_time: float = 0.0
var anim_time: float = 0.0

@onready var attack_hitbox: Area2D = $AttackHitbox


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	wander_turn_time = randf_range(1.5, 3.5)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	state_time += delta
	cooldown -= delta
	flash_time = max(flash_time - delta, 0.0)
	anim_time += delta * (2.5 if abs(velocity.x) > 40.0 else 1.0)
	if not is_on_floor():
		velocity.y += gravity * delta

	var player = get_tree().get_first_node_in_group("player") as Node2D
	match state:
		State.WANDER:
			velocity.x = facing * walk_speed
			if state_time > wander_turn_time or is_on_wall() or not has_floor_ahead():
				facing = -facing
				state_time = 0.0
				wander_turn_time = randf_range(1.5, 3.5)
			if player and notices(player):
				change_state(State.CHASE)
		State.CHASE:
			if player == null or not notices(player, 1.6):
				change_state(State.WANDER)
			else:
				var dx = player.global_position.x - global_position.x
				facing = 1 if dx > 0 else -1
				if abs(dx) <= bite_range and cooldown <= 0.0:
					change_state(State.WINDUP)
					velocity.x = 0.0
				elif has_floor_ahead():
					velocity.x = facing * run_speed
				else:
					velocity.x = 0.0          # waits at the edge, it doesn't jump down
		State.WINDUP:
			velocity.x = 0.0
			if state_time >= windup_time:
				change_state(State.LUNGE)
				has_bitten = false
				velocity = Vector2(facing * lunge_speed, -90.0)
		State.LUNGE:
			attack_hitbox.position.x = facing * 8.0
			check_bite()
			if state_time > 0.12 and is_on_floor():
				cooldown = bite_cooldown
				change_state(State.CHASE)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if state_time >= 0.3:
				change_state(State.CHASE)

	move_and_slide()
	queue_redraw()


func change_state(new_state: State) -> void:
	state = new_state
	state_time = 0.0


func notices(player: Node2D, range_multiplier: float = 1.0) -> bool:
	if player.get("is_dying") == true:
		return false
	var offset = player.global_position - global_position
	return abs(offset.x) <= notice_range * range_multiplier and abs(offset.y) <= 28.0


func has_floor_ahead() -> bool:
	if not is_on_floor():
		return true
	var from = global_position + Vector2(facing * 9.0, -3.0)
	var query = PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 14), collision_mask)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func check_bite() -> void:
	if has_bitten:
		return
	for area in attack_hitbox.get_overlapping_areas():
		var target = area.get_parent()
		if target != self and target.has_method("take_hit"):
			has_bitten = true
			target.take_hit(bite_damage, facing, self, false, false, "slash")
			return


# ---------- Gebura's side of the interface ----------

func take_hit(damage: int, from_direction: int, _damage_type: String = "") -> void:
	if state == State.DEAD:
		return
	hp -= damage
	flash_time = 0.12
	if hp <= 0:
		die()
		return
	change_state(State.HURT)
	velocity = Vector2(from_direction * 120.0, -110.0)
	facing = -from_direction


func on_parried(push_direction: int) -> void:
	# Bounced off her sword: thrown back and dazed for a moment
	change_state(State.HURT)
	velocity = Vector2(push_direction * 160.0, -120.0)
	cooldown = bite_cooldown


func knock_up() -> void:
	if state != State.DEAD:
		velocity.y = -220.0


func resists(_damage_type: String) -> bool:
	return false


func get_damage_type() -> String:
	return "slash"


func die() -> void:
	state = State.DEAD
	is_dead = true
	$Hurtbox.set_deferred("monitorable", false)
	var AhnCoin = load("res://props/ahn_coin.gd")
	AhnCoin.spawn(get_tree().current_scene, global_position + Vector2(0, -6), randi_range(ahn_drop_min, ahn_drop_max))
	# Placeholder death: flips over and fades out
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "rotation", PI * facing, 0.3)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.chain().tween_callback(queue_free)


# ---------- Placeholder drawing ----------

func _draw() -> void:
	var body_color = Color(0.32, 0.29, 0.28) if flash_time <= 0 else Color(1, 1, 1)
	if state == State.WINDUP:
		body_color = body_color.lerp(Color(0.75, 0.3, 0.25), 0.5)     # the tell: it turns reddish
	var crouch = 2.0 if state == State.WINDUP else 0.0
	var step = sin(anim_time * 14.0) * 1.2
	draw_set_transform(Vector2(0, crouch), 0.0, Vector2(facing, 1))
	# tail
	draw_line(Vector2(-7, -4), Vector2(-14, -7 + step), Color(0.55, 0.4, 0.4), 1.2)
	# body and head
	draw_circle(Vector2(-1, -5), 5.0, body_color)
	draw_circle(Vector2(5, -5), 3.4, body_color)
	draw_circle(Vector2(8, -4.5), 1.3, Color(0.6, 0.45, 0.45))          # nose
	draw_circle(Vector2(3.5, -9), 1.6, body_color.darkened(0.2))        # ear
	draw_circle(Vector2(6, -6), 0.9, Color(1.0, 0.2, 0.15))             # red eye
	# legs
	draw_line(Vector2(-4, -1), Vector2(-4 + step, 0), body_color.darkened(0.3), 1.2)
	draw_line(Vector2(3, -1), Vector2(3 - step, 0), body_color.darkened(0.3), 1.2)
