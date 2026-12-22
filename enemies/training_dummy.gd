extends Node2D

# Simple target to test attacks: shows hits and total damage, flashes and shakes when hit.
# Press T to switch between idle and attacking mode (testing only).

@export var allow_debug_toggle: bool = true  # T switches attack mode (turn off in real levels)
@export var start_in_attack_mode: bool = false
@export var spare_staggered_player: bool = false   # don't attack Gebura while she is staggered
@export var attack_range: float = 0.0              # only attacks when Gebura is this close (0 = always)
@export var attack_interval: float = 1.6     # pause between attacks
@export var windup_time: float = 0.45        # the dummy turns yellow before swinging (your cue to block)
@export var active_time: float = 0.1         # how long the hitbox is out
@export var attack_damage: int = 20
@export var attack_reach: float = 30.0

# Clash dice (like Library of Ruina): list of [min, max]. Strength gives +1 per 3 points over Gebura.
@export var clash_dice: Array = [[4, 8], [4, 7]]
@export var guard_break_clash_dice: Array = [[8, 14]]
@export var strength: int = 0
@export var clash_page_name: String = "Golpe"
@export var guard_break_page_name: String = "Golpe rompeguardia"

# Guard-breaking attacks: longer windup with a clear warning; blocking them breaks Gebura's guard
@export var guard_break_attacks: bool = false
@export var guard_break_windup_time: float = 0.8

# Enemy Stagger: filled by Gebura's parries. Much smaller than Gebura's bar.
@export var max_stagger: float = 60.0              # 3 parries of a 20 damage attack
@export var stagger_decay_delay: float = 3.0       # seconds without being parried before it drains
@export var stagger_decay_rate: float = 5.0
@export var staggered_duration: float = 3.0        # helpless for this long when the bar breaks
@export var staggered_damage_multiplier: float = 2.0  # takes extra damage while staggered (like LoR)
@export var vulnerable_duration: float = 12.0       # the extra damage lasts this long after the stagger starts

# Damage types (slash, pierce, blunt): how much of each one this dummy takes. A missing type = normal damage.
# Example: {"slash": 0.0, "pierce": 0.0, "blunt": 1.0} = only blunt hurts it.
@export var damage_multipliers: Dictionary = {}
@export var max_hp: int = 0                         # 0 = can't die (training dummy); more = it breaks at that much damage

# Ranged dummy: instead of swinging, it fires a projectile (can't be blocked, the dash goes through it)
@export var shoots_projectiles: bool = false
@export var projectile_speed: float = 200.0
@export var projectile_damage: int = 20

enum AttackState { WAITING, WINDUP, ACTIVE, CLASHING }

var total_damage: int = 0
var hit_count: int = 0
var is_attack_mode: bool = false
var attack_state: AttackState = AttackState.WAITING
var state_timer: float = 0.0
var attack_direction: int = -1
var has_hit_this_attack: bool = false
var warning_tween: Tween

var stagger: float = 0.0
var time_since_parried: float = 0.0
var is_staggered: bool = false
var staggered_timer: float = 0.0
var vulnerable_timer: float = 0.0
var is_dead: bool = false
var stagger_icon_tween: Tween

const STAGGER_ICON_SCALE = 0.35

@onready var body_rect: ColorRect = $Body

# Drawing: a padded fencing dummy on a spring (Valentin Reyes, AI-generated with Gemini).
# The old white rectangle (body_rect) is hidden but still holds the color and the push offset,
# so all the color effects keep working: the drawing copies them every frame.
const DUMMY_TEXTURE = preload("res://assets/sprites/dummy/training_dummy.png")
const DUMMY_HEIGHT = 56.0
var spring: Node2D            # pivot at the base: its skew bends the dummy on its spring
var dummy_sprite: Sprite2D
var spring_tween: Tween
var tremble_tween: Tween
@onready var info_label: Label = $InfoLabel
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_debug: ColorRect = $AttackHitbox/DebugRect
@onready var stagger_icon: Sprite2D = $StaggerIcon


func _ready() -> void:
	add_to_group("enemies")
	build_dummy_visual()
	info_label.add_theme_color_override("font_outline_color", Color.BLACK)
	info_label.add_theme_constant_override("outline_size", 4)
	if start_in_attack_mode:
		is_attack_mode = true
		state_timer = attack_interval
	attack_debug.visible = false
	update_label()


func _unhandled_input(event: InputEvent) -> void:
	# T toggles attack mode (a raw key, so it doesn't need an action in the Input Map)
	if not allow_debug_toggle:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		is_attack_mode = not is_attack_mode
		stop_warning_flash()
		attack_state = AttackState.WAITING
		state_timer = attack_interval
		attack_debug.visible = false
		body_rect.color = Color.WHITE
		update_label()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	# Frozen while a clash plays out (Gebura's script runs the sequence)
	if attack_state == AttackState.CLASHING:
		return

	update_stagger(delta)

	# Staggered enemies can't attack
	if not is_attack_mode or is_staggered:
		return

	state_timer -= delta
	match attack_state:
		AttackState.WAITING:
			if state_timer <= 0:
				if should_wait_before_attacking():
					state_timer = 0.2       # check again in a moment
				else:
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

	if guard_break_attacks:
		state_timer = guard_break_windup_time
		show_guard_break_warning()
	else:
		body_rect.color = Color(1.0, 0.85, 0.2)
	# Lean back on the spring, away from Gebura (shooters only a little)
	var lean = 0.12 if shoots_projectiles else 0.3
	bend_spring(-attack_direction * lean, state_timer * 0.8)


func start_active() -> void:
	stop_warning_flash()

	if shoots_projectiles:
		fire_projectile()
		# Small recoil back
		spring_motion([[-attack_direction * 0.2, 0.05], [0.0, 0.25]])
		end_attack()
		return

	# Gebura started an attack a moment ago, right in front of us: clash instead of hitting
	var player = get_tree().get_first_node_in_group("player")
	if player and player.can_clash_with(self):
		player.start_clash(self)
		return

	attack_state = AttackState.ACTIVE
	state_timer = active_time
	has_hit_this_attack = false
	attack_debug.visible = true
	body_rect.color = Color(1.0, 0.4, 0.2)
	# The spring snaps it forward: that's the hit
	spring_motion([[attack_direction * 0.5, 0.05], [attack_direction * 0.15, 0.12], [0.0, 0.18]])


func check_attack_hit() -> void:
	if has_hit_this_attack:
		return
	for area in attack_hitbox.get_overlapping_areas():
		var target = area.get_parent()
		if target.has_method("take_hit"):
			target.take_hit(attack_damage, attack_direction, self, guard_break_attacks, false, get_damage_type())
			has_hit_this_attack = true
			return


func fire_projectile() -> void:
	var projectile = preload("res://enemies/projectile.gd").new()
	projectile.direction = attack_direction
	projectile.speed = projectile_speed
	projectile.damage = projectile_damage
	projectile.global_position = global_position + Vector2(attack_direction * 16, -24)
	get_tree().current_scene.add_child(projectile)


func end_attack() -> void:
	attack_state = AttackState.WAITING
	state_timer = attack_interval
	attack_debug.visible = false
	body_rect.color = Color.WHITE


# Tutorial courtesy: no attacking a staggered Gebura, and only attack when she's close
func should_wait_before_attacking() -> bool:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return true
	if spare_staggered_player and player.is_staggered:
		return true
	if attack_range > 0 and abs(player.global_position.x - global_position.x) > attack_range:
		return true
	return false


# ---------- Clashes ----------

# Gebura asks this when she starts an attack: are we swinging right now (or about to)?
func can_clash_now(window: float) -> bool:
	# Shooting isn't a melee swing: nothing to clash with
	if is_dead or not is_attack_mode or is_staggered or shoots_projectiles:
		return false
	if attack_state == AttackState.WINDUP and state_timer <= window:
		return true
	if attack_state == AttackState.ACTIVE:
		return true
	return false


func enter_clash() -> Array:
	stop_warning_flash()
	attack_state = AttackState.CLASHING
	attack_debug.visible = false
	body_rect.color = Color(1.0, 0.75, 0.4)
	return guard_break_clash_dice if guard_break_attacks else clash_dice


func exit_clash() -> void:
	attack_state = AttackState.WAITING
	state_timer = attack_interval
	if not is_staggered:
		body_rect.color = Color.WHITE


# Gebura won a clash pair with a block die: stagger damage equal to the difference
func add_clash_stagger(amount: float) -> void:
	time_since_parried = 0.0
	stagger += amount
	if stagger >= max_stagger:
		stagger = max_stagger
		break_stagger()
	else:
		update_label()


# True if this damage type does less than normal to it (Gebura then skips her hit sound)
func resists(damage_type: String) -> bool:
	return float(damage_multipliers.get(damage_type, 1.0)) < 1.0


# Normal swings are slash, guard-breaking blows are blunt
func get_damage_type() -> String:
	return "blunt" if guard_break_attacks else "slash"


func get_clash_page_name() -> String:
	return guard_break_page_name if guard_break_attacks else clash_page_name


# Visual for when the dummy wins a pair of dice
func clash_strike(direction: int) -> void:
	var tween = create_tween()
	tween.tween_property(body_rect, "position:x", -12.0 + 6.0 * direction, 0.05)
	tween.tween_property(body_rect, "position:x", -12.0, 0.1)


# ---------- Guard break warning ----------

func show_guard_break_warning() -> void:
	# 1) Body flashes red / white the whole windup
	stop_warning_flash()
	warning_tween = create_tween().set_loops()
	warning_tween.tween_property(body_rect, "color", Color(1.0, 0.1, 0.1), 0.08)
	warning_tween.tween_property(body_rect, "color", Color(1.0, 0.95, 0.95), 0.08)

	# 2) Big red "!" that pops over its head
	var mark = Label.new()
	mark.text = "!"
	mark.add_theme_font_size_override("font_size", 26)
	mark.add_theme_color_override("font_color", Color(1.0, 0.15, 0.1))
	mark.add_theme_color_override("font_outline_color", Color.BLACK)
	mark.add_theme_constant_override("outline_size", 5)
	mark.position = Vector2(-6, -142)
	mark.pivot_offset = Vector2(6, 18)
	mark.scale = Vector2.ZERO
	add_child(mark)
	var mark_tween = mark.create_tween()
	mark_tween.tween_property(mark, "scale", Vector2(1.3, 1.3), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	mark_tween.tween_property(mark, "scale", Vector2.ONE, 0.08)
	mark_tween.tween_interval(guard_break_windup_time - 0.3)
	mark_tween.tween_property(mark, "modulate:a", 0.0, 0.1)
	mark_tween.tween_callback(mark.queue_free)

	# 3) Red ring closing in on the dummy: when it reaches it, the hit comes out
	var ring = Line2D.new()
	var points = PackedVector2Array()
	for i in 33:
		var angle = TAU * i / 32.0
		points.append(Vector2(cos(angle), sin(angle)) * 30.0)
	ring.points = points
	ring.width = 2.0
	ring.default_color = Color(1.0, 0.15, 0.1, 0.9)
	ring.position = Vector2(0, -24)
	ring.scale = Vector2(2.5, 2.5)
	add_child(ring)
	var ring_tween = ring.create_tween()
	ring_tween.tween_property(ring, "scale", Vector2(0.3, 0.3), guard_break_windup_time).set_ease(Tween.EASE_IN)
	ring_tween.tween_callback(ring.queue_free)


func stop_warning_flash() -> void:
	if warning_tween:
		warning_tween.kill()
		warning_tween = null


# ---------- Stagger ----------

func update_stagger(delta: float) -> void:
	if vulnerable_timer > 0:
		vulnerable_timer -= delta
		update_label()
	if is_staggered:
		staggered_timer -= delta
		if staggered_timer <= 0:
			recover_from_stagger()
		return

	time_since_parried += delta
	if time_since_parried >= stagger_decay_delay and stagger > 0:
		stagger = max(stagger - stagger_decay_rate * delta, 0.0)
		update_label()


func break_stagger() -> void:
	stop_warning_flash()
	is_staggered = true
	staggered_timer = staggered_duration
	vulnerable_timer = vulnerable_duration
	# Same Limbus Company "Staggered" sound as Gebura
	var gebura = get_tree().get_first_node_in_group("player")
	if gebura:
		gebura.play_stagger_sound(self)
	attack_state = AttackState.WAITING
	attack_debug.visible = false
	body_rect.color = Color(0.55, 0.55, 0.6)
	# Slumped over on its spring, trembling
	bend_spring(0.32 * (1 if randf() > 0.5 else -1), 0.2)
	start_tremble()
	show_stagger_icon()
	update_label()


func recover_from_stagger() -> void:
	is_staggered = false
	stagger = 0.0
	state_timer = attack_interval
	body_rect.color = Color.WHITE
	stop_tremble()
	spring_motion([[-spring.skew * 0.4, 0.15], [0.0, 0.2]])   # straightens up with a bounce
	hide_stagger_icon()
	update_label()


func show_stagger_icon() -> void:
	# Same pop-in as Gebura's
	if stagger_icon_tween:
		stagger_icon_tween.kill()
	stagger_icon.visible = true
	stagger_icon.modulate.a = 1.0
	stagger_icon.scale = Vector2.ZERO
	stagger_icon.rotation_degrees = -12.0
	var tween = create_tween().set_parallel(true)
	stagger_icon_tween = tween
	tween.tween_property(stagger_icon, "scale", Vector2.ONE * STAGGER_ICON_SCALE * 1.3, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(stagger_icon, "rotation_degrees", 6.0, 0.12)
	tween.chain().tween_property(stagger_icon, "scale", Vector2.ONE * STAGGER_ICON_SCALE, 0.1)
	tween.tween_property(stagger_icon, "rotation_degrees", 0.0, 0.1)


func hide_stagger_icon() -> void:
	if stagger_icon_tween:
		stagger_icon_tween.kill()
	var tween = create_tween().set_parallel(true)
	stagger_icon_tween = tween
	tween.tween_property(stagger_icon, "scale", Vector2.ONE * STAGGER_ICON_SCALE * 1.2, 0.08)
	tween.tween_property(stagger_icon, "rotation_degrees", -6.0, 0.08)
	tween.chain().tween_property(stagger_icon, "scale", Vector2.ZERO, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(stagger_icon, "rotation_degrees", 14.0, 0.14)
	tween.tween_property(stagger_icon, "modulate:a", 0.0, 0.14)
	tween.chain().tween_callback(func(): stagger_icon.visible = false)


# Called by Onrush: the strike knocks the target off its feet (here just a little hop)
func knock_up() -> void:
	if is_dead:
		return
	var tween = create_tween()
	tween.tween_property(body_rect, "position:y", -48.0 - 14.0, 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(body_rect, "position:y", -48.0, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)


# Called by Gebura when she parries this dummy's attack
func on_parried(push_direction: int) -> void:
	stop_warning_flash()
	# Each parry fills the dummy's own Stagger bar with the damage it tried to deal
	time_since_parried = 0.0
	stagger += attack_damage
	if stagger >= max_stagger:
		stagger = max_stagger
		shake(push_direction)
		break_stagger()
		return
	update_label()

	# Knocked off balance: flashes blue, shakes and waits longer before the next attack
	attack_state = AttackState.WAITING
	state_timer = attack_interval + 0.6
	attack_debug.visible = false
	body_rect.color = Color(0.5, 0.8, 1.0)
	var tween = create_tween()
	tween.tween_property(body_rect, "color", Color.WHITE, 0.4)
	shake(push_direction)


func take_hit(damage: int, from_direction: int, damage_type: String = "") -> void:
	if is_dead:
		return
	# Damage type: some enemies shrug off certain types completely
	var type_multiplier = float(damage_multipliers.get(damage_type, 1.0))
	var gebura = get_tree().get_first_node_in_group("player")
	if type_multiplier <= 0.0:
		shake(from_direction)
		spawn_floating_label("INMUNE", Color(0.7, 0.7, 0.75))
		if gebura:
			gebura.play_ricochet_sound(self)
		return
	damage = int(round(damage * type_multiplier))
	# Resisted (or it ended up doing nothing): the blade glances off
	if (type_multiplier < 1.0 or damage <= 0) and gebura:
		gebura.play_ricochet_sound(self)
	# Staggered enemies take extra damage, and it lasts a while after they recover
	var is_vulnerable = is_staggered or vulnerable_timer > 0
	if is_vulnerable:
		damage = int(damage * staggered_damage_multiplier)
	total_damage += damage
	hit_count += 1
	update_label()
	flash()
	shake(from_direction)
	spawn_damage_number(damage, is_vulnerable)
	if max_hp > 0 and total_damage >= max_hp:
		die()


func update_label() -> void:
	var text = tr("Golpes: %d\nDaño: %d\nStagger: %d/%d") % [hit_count, total_damage, int(stagger), int(max_stagger)]
	# Which damage types hurt it (only shown when it has resistances)
	if not damage_multipliers.is_empty():
		var weak_to = []
		for damage_type in ["slash", "pierce", "blunt"]:
			if float(damage_multipliers.get(damage_type, 1.0)) > 0.0:
				weak_to.append(damage_type.capitalize())
		text += tr("\nSolo le hace daño: %s") % ", ".join(weak_to)
	if is_staggered:
		text += "\n" + tr("¡STAGGER!")
	elif vulnerable_timer > 0:
		text += tr("\nVulnerable x2: %ds") % int(ceil(vulnerable_timer))
	elif allow_debug_toggle:
		# The attack mode line only makes sense where T works (the test room)
		text += "\nModo: %s (T)" % ("atacando" if is_attack_mode else "quieto")
	info_label.text = text


func flash() -> void:
	var return_color = Color.WHITE
	if is_staggered:
		return_color = Color(0.55, 0.55, 0.6)
	elif attack_state != AttackState.WAITING:
		return_color = body_rect.color
	body_rect.color = Color(1.0, 0.3, 0.3)
	var tween = create_tween()
	tween.tween_property(body_rect, "color", return_color, 0.2)


# ---------- Drawing and spring ----------

func build_dummy_visual() -> void:
	body_rect.visible = false
	spring = Node2D.new()
	add_child(spring)
	move_child(spring, body_rect.get_index())
	dummy_sprite = Sprite2D.new()
	dummy_sprite.texture = DUMMY_TEXTURE
	dummy_sprite.centered = false
	dummy_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sprite_scale = DUMMY_HEIGHT / DUMMY_TEXTURE.get_height()
	dummy_sprite.scale = Vector2(sprite_scale, sprite_scale)
	dummy_sprite.position = Vector2(-DUMMY_TEXTURE.get_width() * sprite_scale / 2.0, -DUMMY_HEIGHT)
	spring.add_child(dummy_sprite)
	info_label.position.y -= 10.0     # keep the text above the taller drawing


func _process(_delta: float) -> void:
	if dummy_sprite == null:
		return
	# Copy the color effects and the push offset from the hidden rectangle
	dummy_sprite.modulate = body_rect.color
	spring.position = body_rect.position - Vector2(-12.0, -48.0)


# Bend to an angle and stay there (skew bends the top while the base stays on the floor)
func bend_spring(angle: float, time: float) -> void:
	if spring_tween:
		spring_tween.kill()
	spring_tween = create_tween()
	spring_tween.tween_property(spring, "skew", angle, max(time, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# A sequence of [angle, time] steps, like a spring bouncing back
func spring_motion(steps: Array) -> void:
	if spring == null or is_staggered:
		return
	if spring_tween:
		spring_tween.kill()
	spring_tween = create_tween()
	for step in steps:
		spring_tween.tween_property(spring, "skew", step[0], step[1]).set_trans(Tween.TRANS_SINE)


func start_tremble() -> void:
	stop_tremble()
	tremble_tween = create_tween().set_loops()
	tremble_tween.tween_property(dummy_sprite, "position:x", dummy_sprite.position.x + 0.8, 0.05)
	tremble_tween.tween_property(dummy_sprite, "position:x", dummy_sprite.position.x - 0.8, 0.05)


func stop_tremble() -> void:
	if tremble_tween:
		tremble_tween.kill()
		tremble_tween = null
	if dummy_sprite:
		dummy_sprite.position.x = -DUMMY_TEXTURE.get_width() * dummy_sprite.scale.x / 2.0


func shake(from_direction: int) -> void:
	# Hit: it bends away on its spring and wobbles back
	spring_motion([[from_direction * 0.4, 0.05], [-from_direction * 0.22, 0.12], [from_direction * 0.1, 0.1], [0.0, 0.12]])
	# Push the body a bit away from the hit and bring it back
	var base_x = -12.0
	var tween = create_tween()
	tween.tween_property(body_rect, "position:x", base_x + 4.0 * from_direction, 0.04)
	tween.tween_property(body_rect, "position:x", base_x, 0.08)


func die() -> void:
	is_dead = true
	stop_warning_flash()
	attack_debug.visible = false
	$Hurtbox.set_deferred("monitorable", false)
	$Hurtbox.set_deferred("monitoring", false)
	# Tell Gebura (the tutorial counts kills)
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("count_action"):
		player.count_action("kill")
	spawn_floating_label("¡ROTO!", Color(1.0, 0.6, 0.3))
	# Tip over and fade away
	var tween = create_tween().set_parallel(true)
	tween.tween_property(self, "rotation_degrees", 90.0 * sign(scale.x if scale.x != 0 else 1.0), 0.35)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.chain().tween_callback(queue_free)


func spawn_floating_label(text: String, color: Color) -> void:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 3)
	label.position = Vector2(-20.0, -62.0)
	add_child(label)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 20.0, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(label.queue_free)


func spawn_damage_number(damage: int, is_critical: bool = false) -> void:
	if not GameSettings.damage_numbers:
		return
	var label = Label.new()
	label.text = str(damage)
	# Bigger orange numbers for hits on a staggered enemy
	label.add_theme_font_size_override("font_size", 16 if is_critical else 12)
	label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.15) if is_critical else Color(1.0, 0.85, 0.3))
	label.position = Vector2(randf_range(-10.0, 4.0), -62.0)
	add_child(label)

	# Float up and fade out
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 20.0, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(label.queue_free)
