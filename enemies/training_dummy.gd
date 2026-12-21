extends Node2D

# Simple target to test attacks: shows hits and total damage, flashes and shakes when hit.
# Press T to switch between idle and attacking mode (testing only).

@export var attack_interval: float = 1.6     # pause between attacks
@export var windup_time: float = 0.45        # the dummy turns yellow before swinging (your cue to block)
@export var active_time: float = 0.1         # how long the hitbox is out
@export var attack_damage: int = 20
@export var attack_reach: float = 30.0

enum AttackState { WAITING, WINDUP, ACTIVE }

var total_damage: int = 0
var hit_count: int = 0
var is_attack_mode: bool = false
var attack_state: AttackState = AttackState.WAITING
var state_timer: float = 0.0
var attack_direction: int = -1
var has_hit_this_attack: bool = false

@onready var body_rect: ColorRect = $Body
@onready var info_label: Label = $InfoLabel
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_debug: ColorRect = $AttackHitbox/DebugRect


func _ready() -> void:
	attack_debug.visible = false
	update_label()


func _unhandled_input(event: InputEvent) -> void:
	# T toggles attack mode (a raw key, so it doesn't need an action in the Input Map)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		is_attack_mode = not is_attack_mode
		attack_state = AttackState.WAITING
		state_timer = attack_interval
		attack_debug.visible = false
		body_rect.color = Color.WHITE
		update_label()


func _physics_process(delta: float) -> void:
	if not is_attack_mode:
		return

	state_timer -= delta
	match attack_state:
		AttackState.WAITING:
			if state_timer <= 0:
				start_windup()
		AttackState.WINDUP:
			if state_timer <= 0:
				start_active()
		AttackState.ACTIVE:
			check_attack_hit()
			if state_timer <= 0:
				end_attack()


func start_windup() -> void:
	attack_state = AttackState.WINDUP
	state_timer = windup_time

	# Turn to face Gebura
	var player = get_tree().get_first_node_in_group("player")
	if player:
		attack_direction = 1 if player.global_position.x > global_position.x else -1
	attack_hitbox.position = Vector2(attack_direction * attack_reach, -24)

	body_rect.color = Color(1.0, 0.85, 0.2)


func start_active() -> void:
	attack_state = AttackState.ACTIVE
	state_timer = active_time
	has_hit_this_attack = false
	attack_debug.visible = true
	body_rect.color = Color(1.0, 0.4, 0.2)


func check_attack_hit() -> void:
	if has_hit_this_attack:
		return
	for area in attack_hitbox.get_overlapping_areas():
		var target = area.get_parent()
		if target.has_method("take_hit"):
			target.take_hit(attack_damage, attack_direction, self)
			has_hit_this_attack = true
			return


func end_attack() -> void:
	attack_state = AttackState.WAITING
	state_timer = attack_interval
	attack_debug.visible = false
	body_rect.color = Color.WHITE


# Called by Gebura when she parries this dummy's attack
func on_parried(push_direction: int) -> void:
	# Knocked off balance: flashes blue, shakes and waits longer before the next attack
	attack_state = AttackState.WAITING
	state_timer = attack_interval + 0.6
	attack_debug.visible = false
	body_rect.color = Color(0.5, 0.8, 1.0)
	var tween = create_tween()
	tween.tween_property(body_rect, "color", Color.WHITE, 0.4)
	shake(push_direction)


func take_hit(damage: int, from_direction: int) -> void:
	total_damage += damage
	hit_count += 1
	update_label()
	flash()
	shake(from_direction)
	spawn_damage_number(damage)


func update_label() -> void:
	var mode_text = "atacando" if is_attack_mode else "quieto"
	info_label.text = "Golpes: %d\nDaño: %d\nModo: %s (T)" % [hit_count, total_damage, mode_text]


func flash() -> void:
	var return_color = body_rect.color if attack_state != AttackState.WAITING else Color.WHITE
	body_rect.color = Color(1.0, 0.3, 0.3)
	var tween = create_tween()
	tween.tween_property(body_rect, "color", return_color, 0.2)


func shake(from_direction: int) -> void:
	# Push the body a bit away from the hit and bring it back
	var base_x = -12.0
	var tween = create_tween()
	tween.tween_property(body_rect, "position:x", base_x + 4.0 * from_direction, 0.04)
	tween.tween_property(body_rect, "position:x", base_x, 0.08)


func spawn_damage_number(damage: int) -> void:
	var label = Label.new()
	label.text = str(damage)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	label.position = Vector2(randf_range(-10.0, 4.0), -62.0)
	add_child(label)

	# Float up and fade out
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 20.0, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(label.queue_free)
