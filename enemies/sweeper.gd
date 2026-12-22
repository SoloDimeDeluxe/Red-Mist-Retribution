extends CharacterBody2D

# Sweeper (Barrendero): level 50 enemy of the Backstreets at night. Gebura is level 1,
# so fighting one is suicide: any hit that lands kills her, blocking breaks her guard at once
# and clashing gives it +16 on every die. The only way out is to run (parkour over the streets).
#
# Behaviour: patrols -> sees Gebura -> "!" with the alert sound (Metal Gear style) -> chases her.
# Close: basic hook slash. Mid range on the same floor: Trash Disposal, a low charge faster than
# Gebura's run. It can't jump, so getting up on rooftops/platforms is how you lose it.
# Gebura's hits do nothing to it: it only flinches a moment (the "hit" sheet is a nuisance reaction).
#
# Drawing: Sweeper sprite sheets by Valentin Reyes (5 animations, all drawn facing right, at 3x).

signal player_spotted

# ---------- Tuning ----------
@export var kills_in_one_hit: bool = true          # read by Gebura's take_hit: any hit that lands is death
@export var strength: int = 48                      # +16 on its clash dice against a level 1 Gebura
@export var clash_dice: Array = [[6, 10], [6, 10], [5, 9]]
@export var clash_page_name: String = "Barrido"

@export var patrol_distance: float = 60.0           # walks this far left and right of where it starts (0 = stands still)
@export var patrol_speed: float = 35.0
@export var patrol_pause: float = 1.4               # idle time at each end of the patrol
@export var chase_speed: float = 122.0              # Gebura runs at 140: she can outrun it, barely
@export var gravity: float = 900.0

@export var sight_range: float = 190.0              # sees Gebura this far in front of it
@export var sight_range_behind: float = 45.0        # and this close behind it (it "hears" her)
@export var sight_height: float = 70.0              # max height difference to notice her
@export var lose_time: float = 2.5                  # gives up after this long without seeing her
@export var alert_time: float = 0.65                # frozen with the "!" before the chase starts
@export var leash_distance: float = 0.0              # > 0: guards its post, never strays further than this from where it starts
@export var hidden_reveal_distance: float = 60.0    # hiding behind a crate this close to a chasing Sweeper doesn't fool it

@export var attack_range: float = 36.0
@export var attack_damage: int = 30                 # irrelevant against Gebura (instakill), kept for other targets
@export var attack_cooldown: float = 0.5

@export var trash_min_range: float = 70.0
@export var trash_max_range: float = 160.0
@export var trash_speed: float = 245.0              # faster than Gebura's run, slower than her dash
@export var trash_max_time: float = 0.55
@export var trash_cooldown: float = 3.5

@export var hit_react_cooldown: float = 1.5         # so Gebura can't keep it flinching forever

# ---------- Sprite sheets ----------
const SHEETS = {
	"idle": preload("res://assets/sprites/sweeper/sweeper_idle.png"),
	"run": preload("res://assets/sprites/sweeper/sweeper_run.png"),
	"attack": preload("res://assets/sprites/sweeper/sweeper_attack.png"),
	"trash": preload("res://assets/sprites/sweeper/sweeper_trash.png"),
	"hit": preload("res://assets/sprites/sweeper/sweeper_hit.png"),
}
const FRAME_COUNTS = {"idle": 6, "run": 8, "attack": 8, "trash": 10, "hit": 8}
const FRAME_SIZE = Vector2(223, 207)
const ANCHOR = Vector2(114, 181)                     # feet, in sheet pixels
const SPRITE_SCALE = 1.0 / 3.0

const ALERT_SOUND = preload("res://assets/audio/sfx/sweeper_alert.ogg")   # "Alert signal" - paulnorthyorks (CC BY 4.0)
@export var alert_sound_volume_db: float = -4.0

# Basic attack timing: frames 1-3 windup (your cue to get away), 4-6 the swing, 7-8 recovery
const ATTACK_FRAME_TIMES = [0.17, 0.17, 0.17, 0.07, 0.07, 0.08, 0.12, 0.14]
const ATTACK_ACTIVE_FRAMES = [4, 5]

enum State { PATROL, ALERT, CHASE, ATTACK, TRASH, HIT, CLASHING, SEARCH }

var state: State = State.PATROL
var state_time: float = 0.0
var facing: int = 1
var spawn_x: float = 0.0
var patrol_target: float = 0.0
var patrol_wait: float = 0.0
var time_unseen: float = 0.0
var attack_timer: float = 0.0
var trash_timer: float = 0.0
var hit_react_timer: float = 0.0
var has_hit_this_attack: bool = false
var trash_phase: int = 0                             # 0 prep, 1 charging, 2 stabbing (got her), 3 recovering
var anim: String = ""
var anim_frame: int = 0
var anim_time: float = 0.0
var is_dead: bool = false                            # never dies, but Gebura's clash code reads it
var alert_label: Label
var search_facing: int = 1
var last_seen_x: float = 0.0
var home_x: float = 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D


func _ready() -> void:
	add_to_group("enemies")
	spawn_x = global_position.x
	home_x = spawn_x
	# Every Sweeper gets its own hitbox shape (it changes size between the slash and the charge)
	attack_shape.shape = attack_shape.shape.duplicate()
	patrol_target = spawn_x + patrol_distance
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.centered = false
	sprite.scale = Vector2.ONE * SPRITE_SCALE
	build_alert_label()
	play_anim("idle")
	ignore_player_body.call_deferred()      # after every _ready, when Gebura is already in her group


func _physics_process(delta: float) -> void:
	if state == State.CLASHING:
		return
	state_time += delta
	attack_timer -= delta
	trash_timer -= delta
	hit_react_timer -= delta

	if not is_on_floor():
		velocity.y += gravity * delta

	var player = get_player()
	match state:
		State.PATROL:
			update_patrol(delta, player)
		State.SEARCH:
			update_search(player)
		State.ALERT:
			velocity.x = 0.0
			if player:
				face_towards(player.global_position.x)
			if state_time >= alert_time:
				hide_alert()
				change_state(State.CHASE)
		State.CHASE:
			update_chase(delta, player)
		State.ATTACK:
			update_attack(player)
		State.TRASH:
			update_trash(player)
		State.HIT:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if state_time >= 0.4:
				change_state(State.CHASE)

	move_and_slide()
	update_animation(delta)


# ---------- States ----------

func change_state(new_state: State) -> void:
	state = new_state
	state_time = 0.0


func update_patrol(delta: float, player: Node2D) -> void:
	if player and can_see(player):
		spot_player(player)
		return
	if patrol_distance <= 0.0:
		velocity.x = 0.0
		return
	if patrol_wait > 0.0:
		patrol_wait -= delta
		velocity.x = 0.0
		return
	var to_target = patrol_target - global_position.x
	if abs(to_target) < 3.0 or is_on_wall() or not has_floor_ahead(sign(to_target)):
		# End of the route: stop a moment and turn around
		patrol_wait = patrol_pause
		patrol_target = spawn_x - patrol_distance if patrol_target > spawn_x else spawn_x + patrol_distance
		velocity.x = 0.0
		return
	facing = int(sign(to_target))
	velocity.x = facing * patrol_speed


# Lost her: stands looking around for a moment, then patrols from here
func update_search(player: Node2D) -> void:
	velocity.x = 0.0
	if player and can_see(player):
		spot_player(player, false)
		return
	facing = search_facing if fmod(state_time, 1.4) < 0.7 else -search_facing
	if state_time >= 2.0:
		spawn_x = home_x if leash_distance > 0.0 else global_position.x
		patrol_target = spawn_x + patrol_distance * facing
		change_state(State.PATROL)


func update_chase(delta: float, player: Node2D) -> void:
	if player == null or player.get("is_dying") == true:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		return
	var sees = can_see(player, true)
	time_unseen = 0.0 if sees else time_unseen + delta
	if sees:
		last_seen_x = player.global_position.x
	if time_unseen >= lose_time:
		search_facing = facing
		change_state(State.SEARCH)
		return

	# Without seeing her (she hid, or went out of view) it runs to where it last saw her
	var target_x = player.global_position.x if sees else last_seen_x
	var dx = target_x - global_position.x
	var dy = player.global_position.y - global_position.y
	face_towards(target_x)
	var same_floor = abs(dy) < 30.0
	if sees and same_floor and abs(dx) <= attack_range and attack_timer <= 0.0:
		start_attack()
		return
	if same_floor and sees and trash_timer <= 0.0 and abs(dx) >= trash_min_range and abs(dx) <= trash_max_range:
		start_trash()
		return

	# Runs at her. It can't jump: if she's up somewhere it waits right under her
	var target_speed = facing * chase_speed
	# On guard duty: it doesn't leave its post
	if leash_distance > 0.0 and abs(global_position.x + facing * 4.0 - home_x) > leash_distance and sign(global_position.x - home_x) == facing:
		target_speed = 0.0
	if abs(dx) < 10.0 or not has_floor_ahead(facing) or (not same_floor and abs(dx) < 24.0):
		target_speed = 0.0
	velocity.x = move_toward(velocity.x, target_speed, 900.0 * delta)


func start_attack() -> void:
	change_state(State.ATTACK)
	velocity.x = 0.0
	has_hit_this_attack = false
	attack_shape.shape.size = Vector2(46, 36)
	attack_hitbox.position = Vector2(facing * 24, -22)
	play_anim("attack")


func update_attack(player: Node2D) -> void:
	velocity.x = 0.0
	# Gebura swung right as it was about to hit: clash (+16 on its dice, so she loses... and dies)
	if anim_frame == 3 and player and not has_hit_this_attack and player.has_method("can_clash_with") and player.can_clash_with(self):
		player.start_clash(self)
		return
	if (anim_frame + 1) in ATTACK_ACTIVE_FRAMES:
		check_attack_hit()
	if anim_finished():
		attack_timer = attack_cooldown
		change_state(State.CHASE)


func start_trash() -> void:
	change_state(State.TRASH)
	trash_phase = 0
	velocity.x = 0.0
	has_hit_this_attack = false
	attack_shape.shape.size = Vector2(34, 26)
	attack_hitbox.position = Vector2(facing * 16, -14)
	play_anim("trash")
	set_frame(0)


func update_trash(player: Node2D) -> void:
	match trash_phase:
		0:
			# Crouching prep: the tell
			velocity.x = 0.0
			if state_time >= 0.38:
				trash_phase = 1
				state_time = 0.0
				set_frame(1)
		1:
			# Low charge along the ground, faster than her run
			velocity.x = facing * trash_speed
			check_attack_hit()
			if has_hit_this_attack and player and player.get("is_dying") == true:
				# Got her: pinned to the ground (the rest is off-screen, the fade takes care of it)
				trash_phase = 2
				state_time = 0.0
				velocity.x = 0.0
			elif state_time >= trash_max_time or is_on_wall() or not has_floor_ahead(facing):
				trash_phase = 3
				state_time = 0.0
				velocity.x = 0.0
		2:
			# Frenzy of stabs: frames 3-8 on a loop
			velocity.x = 0.0
			set_frame(2 + int(state_time / 0.09) % 6)
		3:
			# Missed: disengage and back to the stance (frames 9-10)
			velocity.x = move_toward(velocity.x, 0.0, 30.0)
			set_frame(8 if state_time < 0.22 else 9)
			if state_time >= 0.45:
				trash_timer = trash_cooldown
				change_state(State.CHASE)


func check_attack_hit() -> void:
	if has_hit_this_attack:
		return
	for area in attack_hitbox.get_overlapping_areas():
		var target = area.get_parent()
		if target == self or not target.has_method("take_hit"):
			continue
		has_hit_this_attack = true
		target.take_hit(attack_damage, facing, self, false, false, "slash")
		return


# ---------- Spotting Gebura ----------

func get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func can_see(player: Node2D, chasing: bool = false) -> bool:
	if player.get("is_dying") == true:
		return false
	var dx = player.global_position.x - global_position.x
	var dy = player.global_position.y - global_position.y
	# Hidden behind a crate: invisible, unless it was chasing her and is right on top of her
	if player.get("is_hidden") == true and not (chasing and abs(dx) <= hidden_reveal_distance and abs(dy) < 30.0):
		return false
	var reach = sight_range * (1.3 if chasing else 1.0)
	var in_front = sign(dx) == facing or abs(dx) < 4.0
	if abs(dy) > sight_height * (1.4 if chasing else 1.0):
		return false
	if in_front or chasing:
		if abs(dx) > reach:
			return false
	elif abs(dx) > sight_range_behind:
		return false
	# Walls and floors block the view
	var query = PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -40), player.global_position + Vector2(0, -24), 1)
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func spot_player(player: Node2D, show_mark: bool = true) -> void:
	face_towards(player.global_position.x)
	time_unseen = 0.0
	last_seen_x = player.global_position.x
	player_spotted.emit()
	if show_mark:
		show_alert()
		change_state(State.ALERT)
		play_anim("idle")
	else:
		change_state(State.CHASE)


func has_floor_ahead(direction: float) -> bool:
	if direction == 0 or not is_on_floor():
		return true
	var from = global_position + Vector2(direction * 14.0, -4.0)
	var query = PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 28), 1)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func face_towards(x: float) -> void:
	if abs(x - global_position.x) > 2.0:
		facing = 1 if x > global_position.x else -1


# ---------- The "!" ----------

func build_alert_label() -> void:
	alert_label = Label.new()
	alert_label.text = "!"
	alert_label.add_theme_font_size_override("font_size", 30)
	alert_label.add_theme_color_override("font_color", Color(1.0, 0.18, 0.12))
	alert_label.add_theme_color_override("font_outline_color", Color.BLACK)
	alert_label.add_theme_constant_override("outline_size", 6)
	alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_label.size = Vector2(30, 40)
	alert_label.position = Vector2(-15, -100)
	alert_label.pivot_offset = Vector2(15, 36)
	alert_label.z_index = 20
	alert_label.visible = false
	add_child(alert_label)


func show_alert() -> void:
	alert_label.visible = true
	alert_label.modulate.a = 1.0
	alert_label.scale = Vector2(0.2, 0.2)
	alert_label.position.y = -92.0
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(alert_label, "scale", Vector2(1.25, 1.25), 0.08).set_trans(Tween.TRANS_BACK)
	tween.tween_property(alert_label, "position:y", -100.0, 0.08)
	tween.chain().tween_property(alert_label, "scale", Vector2.ONE, 0.08)
	play_alert_sound()


func hide_alert() -> void:
	var tween = create_tween()
	tween.tween_property(alert_label, "modulate:a", 0.0, 0.25)
	tween.tween_callback(func(): alert_label.visible = false)


func play_alert_sound() -> void:
	var player = AudioStreamPlayer.new()
	player.stream = ALERT_SOUND
	player.volume_db = alert_sound_volume_db
	player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


# ---------- Gebura's side of the interface ----------

# Her hits don't hurt it: at most it flinches, and that wakes it up if it was patrolling
func take_hit(_damage: int, from_direction: int, _damage_type: String = "") -> void:
	flash()
	match state:
		State.PATROL, State.SEARCH:
			var player = get_player()
			face_towards(global_position.x - from_direction * 10.0)
			if player:
				spot_player(player)
		State.CHASE:
			if hit_react_timer <= 0.0:
				hit_react_timer = hit_react_cooldown
				change_state(State.HIT)
				velocity.x = from_direction * 40.0
				play_anim("hit")


func resists(_damage_type: String) -> bool:
	return false


func get_damage_type() -> String:
	return "slash"


func on_parried(_push_direction: int) -> void:
	pass   # Gebura can't parry it (see her take_hit), kept for the interface


func can_clash_now(window: float) -> bool:
	return state == State.ATTACK and anim_frame <= 3 and anim_frame >= 1 and not has_hit_this_attack and window > 0.0


func enter_clash() -> Array:
	change_state(State.CLASHING)
	velocity = Vector2.ZERO
	play_anim("attack")
	set_frame(2)
	return clash_dice


func exit_clash() -> void:
	attack_timer = attack_cooldown
	change_state(State.CHASE)


func add_clash_stagger(_amount: float) -> void:
	pass   # level 50: Gebura can't stagger it


func get_clash_page_name() -> String:
	return clash_page_name


func clash_strike(_direction: int) -> void:
	set_frame(4)
	var tween = create_tween()
	tween.tween_interval(0.12)
	tween.tween_callback(func(): set_frame(2))


func flash() -> void:
	sprite.modulate = Color(1.8, 1.8, 1.8)
	var tween = create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)


# ---------- Animation ----------

func play_anim(anim_name: String) -> void:
	if anim == anim_name:
		return
	anim = anim_name
	anim_frame = 0
	anim_time = 0.0
	sprite.texture = SHEETS[anim_name]
	sprite.hframes = FRAME_COUNTS[anim_name]
	show_frame()


func set_frame(index: int) -> void:
	anim_frame = clamp(index, 0, FRAME_COUNTS[anim] - 1)
	anim_time = 0.0
	show_frame()


func anim_finished() -> bool:
	return anim_frame >= FRAME_COUNTS[anim] - 1 and anim_time >= frame_duration(anim_frame)


func frame_duration(index: int) -> float:
	match anim:
		"idle":
			return 0.15
		"run":
			return 0.075 if state == State.CHASE else 0.13
		"attack":
			return ATTACK_FRAME_TIMES[index]
		"hit":
			return 0.05
	return 0.1


func update_animation(delta: float) -> void:
	# Pick the looping animation for the free states (attack, trash and hit drive their own)
	if state in [State.PATROL, State.SEARCH, State.ALERT, State.CHASE]:
		play_anim("run" if abs(velocity.x) > 5.0 else "idle")
	if state == State.TRASH or state == State.CLASHING:
		show_frame()
		return
	anim_time += delta
	if anim_time >= frame_duration(anim_frame):
		var last = FRAME_COUNTS[anim] - 1
		if anim_frame < last:
			anim_frame += 1
			anim_time = 0.0
		elif anim in ["idle", "run"]:
			anim_frame = 0
			anim_time = 0.0
	show_frame()


func show_frame() -> void:
	sprite.frame = anim_frame
	sprite.flip_h = facing < 0
	# The sheets face right: flipped, the anchor mirrors to the other side of the frame
	var anchor_x = (FRAME_SIZE.x - ANCHOR.x) if facing < 0 else ANCHOR.x
	sprite.offset = Vector2(-anchor_x, -ANCHOR.y)


# Gebura's body is on the same physics layer as the walls: without this she would push (and drag) this
# body around, corpse included. Now they just go through each other.
func ignore_player_body() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player is PhysicsBody2D:
		add_collision_exception_with(player)
