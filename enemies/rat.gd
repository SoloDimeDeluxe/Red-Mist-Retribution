extends CharacterBody2D

# Back Alley Rat ("Rata callejera"): in Project Moon the City's vagrants are called rats.
# Unlike the Sweepers, Gebura CAN fight these: they hit with a pipe wrench for normal damage
# (blunt, blockable and parryable), go down in a few hits and drop Ahn.
#
# Behaviour: hangs around its platform (stands, takes a few steps now and then, never falls off).
# When it notices Gebura on its level it goes "huh?" (one of the takes at random), runs at her and
# swings the wrench: frames 1-3 raise it (the tell), 4-5 the blow, 6-8 recovery.
#
# Sprites: "Rata Callejera" sheets by Valentin Reyes (idle 6, run 8, attack 8, hit 6, death 10; facing right, 3x).

const SHEETS = {
	"idle": preload("res://assets/sprites/vagrant/vagrant_idle.png"),
	"run": preload("res://assets/sprites/vagrant/vagrant_run.png"),
	"attack": preload("res://assets/sprites/vagrant/vagrant_attack.png"),
	"hit": preload("res://assets/sprites/vagrant/vagrant_hit.png"),
	"death": preload("res://assets/sprites/vagrant/vagrant_death.png"),
}
const FRAME_COUNTS = {"idle": 6, "run": 8, "attack": 8, "hit": 6, "death": 10}
const FRAME_SIZE = Vector2(198, 172)
const ANCHOR = Vector2(95, 156)          # feet, in sheet pixels
const SPRITE_SCALE = 1.2 / 3.0            # a bit bigger than the sheet's 3x, to stand as tall as Kali
const ATTACK_FRAME_TIMES = [0.16, 0.16, 0.2, 0.06, 0.08, 0.12, 0.12, 0.14]
const ATTACK_ACTIVE_FRAMES = [3, 4]      # frames 4-5 (0-based here)

# "Single Iron hit hard" - Mrthenoronha (freesound.org, CC BY-NC 4.0): the wrench hitting
const WRENCH_HIT = preload("res://assets/audio/sfx/vagrant_wrench_hit.ogg")
# "HUH 003" - frenkfurth (freesound.org, CC0): cut into 15 separate takes, one at random each time
const HUH_COUNT = 15

@export var max_hp: int = 40
@export var attack_damage: int = 12
@export var walk_speed: float = 30.0
@export var run_speed: float = 105.0
@export var notice_range: float = 150.0
@export var attack_range: float = 40.0
@export var attack_cooldown: float = 0.8
@export var ahn_drop_min: int = 5
@export var ahn_drop_max: int = 15
@export var gravity: float = 900.0
@export var huh_volume_db: float = -4.0
@export var hidden_reveal_distance: float = 40.0    # hiding behind a crate right in front of it doesn't work

enum State { IDLE, WALK, NOTICE, CHASE, ATTACK, HURT, DEAD }

var state: State = State.IDLE
var state_time: float = 0.0
var state_length: float = 2.0
var facing: int = -1
var hp: int = 0
var cooldown: float = 0.0
var has_hit: bool = false
var is_dead: bool = false
var anim: String = ""
var anim_frame: int = 0
var anim_time: float = 0.0
var sprite: Sprite2D
var target: Node2D = null              # who it's going for: Gebura, or a Sweeper (rats and Sweepers fight)

@onready var attack_hitbox: Area2D = $AttackHitbox


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("rats")
	hp = max_hp
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = Vector2.ONE * SPRITE_SCALE
	add_child(sprite)
	state_length = randf_range(1.0, 3.0)
	play_anim("idle")
	ignore_player_body.call_deferred()      # after every _ready, when Gebura is already in her group


func _physics_process(delta: float) -> void:
	state_time += delta
	cooldown -= delta
	if not is_on_floor():
		velocity.y += gravity * delta

	var player = get_tree().get_first_node_in_group("player") as Node2D
	match state:
		State.IDLE, State.WALK:
			if state == State.WALK:
				velocity.x = facing * walk_speed
				if is_on_wall() or not has_floor_ahead():
					facing = -facing
			else:
				velocity.x = 0.0
			if state_time >= state_length:
				# Stands around, now and then takes a few steps
				var walk_next = state == State.IDLE and randf() < 0.6
				if walk_next and randf() < 0.5:
					facing = -facing
				change_state(State.WALK if walk_next else State.IDLE)
				state_length = randf_range(0.8, 1.8) if walk_next else randf_range(1.5, 3.5)
			var sweeper = nearest_sweeper()
			if sweeper:
				notice(sweeper)
			elif player and notices(player):
				notice(player)
		State.NOTICE:
			velocity.x = 0.0
			if state_time >= 0.45:
				change_state(State.CHASE)
		State.CHASE:
			# A Sweeper close by always comes first (that's what makes rats a decoy)
			var sweeper = nearest_sweeper()
			if sweeper and target != sweeper:
				target = sweeper
			if target == null or not is_instance_valid(target) or not still_after(target):
				target = null
				change_state(State.IDLE)
				state_length = randf_range(1.0, 2.0)
			else:
				var dx = target.global_position.x - global_position.x
				facing = 1 if dx > 0 else -1
				if abs(dx) <= attack_range and cooldown <= 0.0:
					start_attack()
				elif abs(dx) > attack_range * 0.7 and has_floor_ahead():
					velocity.x = facing * run_speed
				else:
					velocity.x = 0.0          # waits at the edge, it doesn't jump down
		State.ATTACK:
			velocity.x = 0.0
			if anim_frame in ATTACK_ACTIVE_FRAMES:
				check_hit()
			if anim_finished():
				cooldown = attack_cooldown
				change_state(State.CHASE)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if anim_finished():
				change_state(State.CHASE)
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)

	move_and_slide()
	update_animation(delta)


func change_state(new_state: State) -> void:
	state = new_state
	state_time = 0.0


# The closest Sweeper on its level that it can reach (they hate each other)
func nearest_sweeper() -> Node2D:
	var best: Node2D = null
	var best_distance = notice_range
	for sweeper in get_tree().get_nodes_in_group("sweepers"):
		var offset = sweeper.global_position - global_position
		if abs(offset.y) <= 30.0 and abs(offset.x) < best_distance:
			best = sweeper
			best_distance = abs(offset.x)
	return best


func still_after(who: Node2D) -> bool:
	if who.is_in_group("player"):
		return notices(who, 1.7)
	return abs(who.global_position.x - global_position.x) <= notice_range * 1.7 and abs(who.global_position.y - global_position.y) <= 40.0


func notices(player: Node2D, range_multiplier: float = 1.0) -> bool:
	if player.get("is_dying") == true:
		return false
	var offset = player.global_position - global_position
	# Hidden behind a crate: it only finds her if it was already after her and is right there
	if player.get("is_hidden") == true and not (state == State.CHASE and abs(offset.x) <= hidden_reveal_distance):
		return false
	return abs(offset.x) <= notice_range * range_multiplier and abs(offset.y) <= 30.0


# "Huh?": turns to her (or to a Sweeper), a random take of the voice, a beat, then it comes running
func notice(who: Node2D) -> void:
	target = who
	facing = 1 if who.global_position.x > global_position.x else -1
	change_state(State.NOTICE)
	var voice = AudioStreamPlayer2D.new()
	voice.stream = load("res://assets/audio/sfx/vagrant_huh_%d.ogg" % randi_range(1, HUH_COUNT))
	voice.bus = "SFX"
	voice.volume_db = huh_volume_db
	voice.pitch_scale = randf_range(0.95, 1.08)
	voice.max_distance = 900.0
	add_child(voice)
	voice.play()
	voice.finished.connect(voice.queue_free)


func start_attack() -> void:
	change_state(State.ATTACK)
	velocity.x = 0.0
	has_hit = false
	attack_hitbox.position.x = facing * 21.0
	play_anim("attack", true)


func has_floor_ahead() -> bool:
	if not is_on_floor():
		return true
	var from = global_position + Vector2(facing * 12.0, -3.0)
	var query = PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 14), collision_mask)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func check_hit() -> void:
	if has_hit:
		return
	for area in attack_hitbox.get_overlapping_areas():
		var victim = area.get_parent()
		if victim != target or not victim.has_method("take_hit"):
			continue                      # only whoever it's fighting (not crates or other rats)
		has_hit = true
		if victim.is_in_group("player"):
			victim.take_hit(attack_damage, facing, self, false, false, "blunt")
		else:
			victim.take_hit(attack_damage, facing, "blunt", self)
		return


func play_sound(stream: AudioStream, volume_db: float) -> void:
	var player = AudioStreamPlayer2D.new()
	player.stream = stream
	player.bus = "SFX"
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.93, 1.07)
	player.max_distance = 900.0
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


# ---------- Gebura's side of the interface ----------

func take_hit(damage: int, from_direction: int, _damage_type: String = "", attacker: Node2D = null) -> void:
	if state == State.DEAD:
		return
	if attacker != null and attacker.is_in_group("sweepers"):
		target = attacker                 # a Sweeper hit it: it fights back
	hp -= damage
	flash()
	if hp <= 0:
		die(from_direction)
		return
	facing = -from_direction
	change_state(State.HURT)
	velocity = Vector2(from_direction * 110.0, -60.0)
	play_anim("hit", true)


func on_parried(push_direction: int) -> void:
	if state == State.DEAD:
		return
	change_state(State.HURT)
	velocity = Vector2(push_direction * 150.0, -80.0)
	cooldown = attack_cooldown
	play_anim("hit", true)


func knock_up() -> void:
	if state != State.DEAD:
		velocity.y = -220.0


func resists(_damage_type: String) -> bool:
	return false


func get_damage_type() -> String:
	return "blunt"


func die(from_direction: int) -> void:
	change_state(State.DEAD)
	is_dead = true
	facing = -from_direction
	velocity = Vector2(from_direction * 60.0, 0.0)
	$Hurtbox.set_deferred("monitorable", false)
	var AhnCoin = load("res://props/ahn_coin.gd")
	AhnCoin.spawn(get_tree().current_scene, global_position + Vector2(0, -20), randi_range(ahn_drop_min, ahn_drop_max))
	play_anim("death", true)
	# Stays on the ground a moment, then fades away
	var tween = create_tween()
	tween.tween_interval(2.2)
	tween.tween_property(self, "modulate:a", 0.0, 0.8)
	tween.tween_callback(queue_free)


func flash() -> void:
	sprite.modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)


# ---------- Animation ----------

func play_anim(anim_name: String, restart: bool = false) -> void:
	if anim == anim_name and not restart:
		return
	anim = anim_name
	anim_frame = 0
	anim_time = 0.0
	sprite.texture = SHEETS[anim_name]
	sprite.hframes = FRAME_COUNTS[anim_name]
	show_frame()


func frame_duration(index: int) -> float:
	match anim:
		"idle":
			return 0.16
		"run":
			return 0.07 if state == State.CHASE else 0.13
		"attack":
			return ATTACK_FRAME_TIMES[index]
		"hit":
			return 0.06
		"death":
			return 0.08
	return 0.1


func anim_finished() -> bool:
	return anim_frame >= FRAME_COUNTS[anim] - 1 and anim_time >= frame_duration(anim_frame)


func update_animation(delta: float) -> void:
	if state in [State.IDLE, State.WALK, State.NOTICE, State.CHASE]:
		play_anim("run" if abs(velocity.x) > 5.0 else "idle")
	anim_time += delta
	if anim_time >= frame_duration(anim_frame):
		var last = FRAME_COUNTS[anim] - 1
		if anim_frame < last:
			anim_frame += 1
			anim_time = 0.0
			# The wrench hits the ground on frame 5
			if anim == "attack" and anim_frame == 4:
				play_sound(WRENCH_HIT, -6.0)
		elif anim in ["idle", "run"]:
			anim_frame = 0
			anim_time = 0.0
	show_frame()


func show_frame() -> void:
	sprite.frame = anim_frame
	sprite.flip_h = facing < 0
	var anchor_x = (FRAME_SIZE.x - ANCHOR.x) if facing < 0 else ANCHOR.x
	sprite.offset = Vector2(-anchor_x, -ANCHOR.y)


# Gebura's body is on the same physics layer as the walls: without this she would push (and drag) this
# body around, corpse included. Now they just go through each other.
func ignore_player_body() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player is PhysicsBody2D:
		add_collision_exception_with(player)
