extends CharacterBody2D

# Sweeper (Barrendero): level 50 enemy of the Backstreets at night. Gebura is level 1,
# so fighting one is suicide: any hit that lands kills her, blocking breaks her guard at once
# and clashing gives it +16 on every die. The only way out is to run, climb and hide.
#
# How it hunts:
# - Sees her -> "!" with the alert sound (Metal Gear style) -> chases her. The other Sweepers close by
#   hear the alarm, get their own "!" and come to where she was seen.
# - Close: basic hook slash. Mid range on the same floor: Trash Disposal, a low charge faster than her run.
# - It can't jump, but it climbs ladders and pipes (slowly) and walks up ramps (slowly) to get to her,
#   drops down from platforms after her, and walks off ledges when she's below.
# - Once it has seen her it doesn't lose her (walls, rooftops, nothing) unless she gets far away or hides
#   in a crate (not right under its nose). Then it keeps going the way she was running, looks around
#   and goes back to its route.
# - Hears noise (her running, dashing, hard landings, breaking crates): comes to check with a "?".
# - Hates the Back Alley Rats: if it sees one it goes for it, even in the middle of chasing Gebura
#   (if the rat is closer), and they fight until one is gone. Rats make a good decoy.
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
@export var investigate_speed: float = 80.0         # going to check a noise or the alarm of another Sweeper
@export var climb_speed: float = 32.0               # up ladders and pipes: slow, but it gets there
@export var ramp_speed_factor: float = 0.45         # walking up (or down) a steep ramp
@export var gravity: float = 900.0

@export var sight_range: float = 190.0              # sees Gebura this far in front of it
@export var sight_range_behind: float = 45.0        # and this close behind it
@export var sight_height: float = 70.0              # max height difference to notice her
@export var lose_distance: float = 420.0            # once it has seen her, it only loses her this far away...
@export var lose_time: float = 0.8                  # ...or hidden in a crate this long (then it goes where she was heading)
@export var track_distance: float = 110.0           # how far it keeps going the way she was running
@export var no_marks: bool = false                # never shows the "!" or the "?" (e.g. a horde that already knows where she is)
@export var alert_time: float = 0.65                # frozen with the "!" before the chase starts
@export var alarm_radius: float = 340.0             # other Sweepers this close join the hunt when one spots her
@export var leash_distance: float = 0.0             # > 0: guards its post, never strays further than this from where it starts
@export var tank_drop_chance: float = 0.05           # killed by Gebura: chance of dropping its fuel tank (E.G.O. Gift)
@export var stay_on_level: bool = false              # never leaves the floor it's on: no ladders, no dropping down (tunnel tracks)
@export var hidden_reveal_distance: float = 60.0    # hiding behind a crate this close to a chasing Sweeper doesn't fool it
@export var crate_check_distance: float = 70.0      # crates this close to where it lost her get checked

@export var attack_range: float = 36.0
@export var attack_reach_up: float = 44.0           # its hooks also get her on something low (a step, a low ledge)
@export var attack_damage: int = 30                 # irrelevant against Gebura (instakill)
@export var rat_damage: int = 14                    # against a rat: a fight takes a few blows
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

enum State { PATROL, ALERT, CHASE, ATTACK, TRASH, HIT, CLASHING, SEARCH, INVESTIGATE, CLIMB }

var state: State = State.PATROL
var state_time: float = 0.0
var facing: int = 1
var spawn_x: float = 0.0
var home_x: float = 0.0
var patrol_target: float = 0.0
var patrol_wait: float = 0.0
var time_unseen: float = 0.0
var attack_timer: float = 0.0
var trash_timer: float = 0.0
var hit_react_timer: float = 0.0
var drop_timer: float = 0.0                          # dropping through a platform after her
var has_hit_this_attack: bool = false
var trash_phase: int = 0                             # 0 prep, 1 charging, 2 stabbing (got her), 3 recovering
var anim: String = ""
var anim_frame: int = 0
var anim_time: float = 0.0
var is_dead: bool = false                            # only a train kills it (Gebura's clash code reads it too)
var alert_label: Label
var question_label: Label
var search_facing: int = 1

var target: Node2D = null                            # who it's after: Gebura or a rat
var last_seen: Vector2 = Vector2.ZERO                # where it last saw its target (feet)
var last_seen_direction: int = 0                     # which way she was running then
var investigate_x: float = 0.0
var checking_crate: Node2D = null                    # crate it's going to check
var tracking: bool = false                           # following her trail (not a noise)
var climb_ladder: Node2D = null
var player_was_hidden: bool = false
var saw_her_hide: bool = false                       # it was right there when she got behind the crate

@onready var sprite: Sprite2D = $Sprite
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("sweepers")
	add_to_group("noise_listeners")
	spawn_x = global_position.x
	home_x = spawn_x
	# Walks on platforms and ramps too (not only the street), and steep ramps count as floor
	collision_mask = 3
	floor_max_angle = deg_to_rad(62.0)
	floor_snap_length = 8.0
	# Its attacks can hit rats as well as Gebura (only whoever it's fighting, see check_attack_hit)
	attack_hitbox.collision_mask = 16 | 8
	# Every Sweeper gets its own hitbox shape (it changes size between the slash and the charge)
	attack_shape.shape = attack_shape.shape.duplicate()
	patrol_target = spawn_x + patrol_distance
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.centered = false
	sprite.scale = Vector2.ONE * SPRITE_SCALE
	build_alert_label()
	build_question_label()
	play_anim("idle")
	ignore_player_body.call_deferred()      # after every _ready, when Gebura is already in her group


func _physics_process(delta: float) -> void:
	if state == State.CLASHING:
		return
	state_time += delta
	attack_timer -= delta
	trash_timer -= delta
	hit_react_timer -= delta
	if drop_timer > 0.0:
		drop_timer -= delta
		if drop_timer <= 0.0 and state != State.CLIMB:
			set_collision_mask_value(2, true)

	if state != State.CLIMB and not is_on_floor():
		velocity.y += gravity * delta

	var player = get_player()
	watch_hiding(player)
	match state:
		State.PATROL:
			update_patrol(delta, player)
		State.SEARCH:
			update_search(player)
		State.INVESTIGATE:
			update_investigate(delta, player)
		State.ALERT:
			velocity.x = 0.0
			if target and is_instance_valid(target):
				face_towards(target.global_position.x)
			if state_time >= alert_time:
				hide_alert()
				change_state(State.CHASE)
		State.CHASE:
			update_chase(delta, player)
		State.CLIMB:
			update_climb(delta)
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


# Gebura first; if it can't see her, any rat it can see
func look_around(player: Node2D) -> bool:
	if player and can_see(player):
		spot_player(player)
		return true
	var rat = visible_rat()
	if rat:
		engage_rat(rat)
		return true
	return false


func update_patrol(delta: float, player: Node2D) -> void:
	if look_around(player):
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
	velocity.x = facing * patrol_speed * slope_factor()


# Lost her: stands looking around for a moment, then goes back to its route
func update_search(player: Node2D) -> void:
	velocity.x = 0.0
	if look_around(player):
		return
	facing = search_facing if fmod(state_time, 1.4) < 0.7 else -search_facing
	if state_time >= 2.0:
		target = null
		spawn_x = home_x if leash_distance > 0.0 else global_position.x
		patrol_target = spawn_x + patrol_distance * facing
		change_state(State.PATROL)


# Going somewhere to check: a noise, another Sweeper's alarm, or the way she ran off
func update_investigate(delta: float, player: Node2D) -> void:
	if look_around(player):
		hide_question()
		return
	var goal_x = investigate_x
	if checking_crate != null:
		if not is_instance_valid(checking_crate) or checking_crate.get("broken") == true:
			checking_crate = null
		else:
			goal_x = checking_crate.global_position.x - facing_to(checking_crate.global_position.x) * 22.0
	var dx = goal_x - global_position.x
	face_towards(goal_x)
	var blocked = is_on_wall() or not has_floor_ahead(facing) or leash_blocks()
	if abs(dx) < 6.0 or blocked or state_time > 6.0:
		velocity.x = 0.0
		if checking_crate != null:
			# Looks behind the crate: if she's there, she's done
			face_towards(checking_crate.global_position.x)
			if player and player.get("is_hidden") == true and player.get("hide_spot") == checking_crate:
				checking_crate = null
				hide_question()
				target = player
				spot_player(player, false)
				return
			checking_crate = null
		tracking = false
		hide_question()
		search_facing = facing
		change_state(State.SEARCH)
		return
	velocity.x = move_toward(velocity.x, facing * investigate_speed * slope_factor(), 600.0 * delta)


func update_chase(delta: float, player: Node2D) -> void:
	if target == null or not is_instance_valid(target) or is_gone(target):
		# Its rat is down (or she died): back to her if it can see her, if not it looks around
		target = null
		if player and can_see(player, true):
			spot_player(player, false)
		else:
			search_facing = facing
			change_state(State.SEARCH)
		return
	# A rat closer than Gebura steals its attention (that's how rats work as a decoy)
	if target == player:
		var rat = visible_rat()
		if rat and global_position.distance_to(rat.global_position) < global_position.distance_to(player.global_position):
			engage_rat(rat)
			return
	var hunting_player = target == player
	# Once it has seen her it doesn't lose her: not by going up, not behind a wall. Only by
	# getting far away, or hiding in a crate (and not right under its nose)
	var sees = keeps_track_of(target) if hunting_player else can_reach_rat(target)
	if sees:
		time_unseen = 0.0
		last_seen = Vector2(target.global_position.x, feet_of(target))
		var vx = target.get("velocity").x if target.get("velocity") != null else 0.0
		if abs(vx) > 20.0:
			last_seen_direction = int(sign(vx))
	else:
		time_unseen += delta
	# She slipped behind a crate without it noticing: it carries on the way she was going, right past her
	if hunting_player and player.get("is_hidden") == true and not saw_her_hide:
		start_tracking()
		return
	if time_unseen >= lose_time:
		if hunting_player:
			start_tracking()
		else:
			target = null
			search_facing = facing
			change_state(State.SEARCH)
		return

	var target_x = target.global_position.x if sees else last_seen.x
	var dx = target_x - global_position.x
	var dy = (feet_of(target) if sees else last_seen.y) - global_position.y
	face_towards(target_x)
	var same_floor = abs(dy) < 20.0
	var within_reach = dy > -attack_reach_up and dy < 20.0
	if sees and within_reach and abs(dx) <= attack_range and attack_timer <= 0.0:
		start_attack()
		return
	if hunting_player and same_floor and sees and trash_timer <= 0.0 and abs(dx) >= trash_min_range and abs(dx) <= trash_max_range:
		start_trash()
		return

	var target_speed = facing * chase_speed
	if dy <= -attack_reach_up:
		# She's up somewhere out of reach: find a ladder or pipe that goes up and climb it
		var ladder = null if stay_on_level else ladder_towards(target_x)
		if ladder:
			var to_ladder = ladder.global_position.x - global_position.x
			if abs(to_ladder) < 4.0:
				start_climb(ladder)
				return
			face_towards(ladder.global_position.x)
			target_speed = facing * chase_speed
		elif abs(dx) < 24.0:
			target_speed = 0.0              # no way up: waits right under her
	elif dy > 20.0:
		# She's below: drop through the platform, or just walk off the edge
		if abs(dx) < 30.0 and is_on_floor() and get_collision_mask_value(2) and not stay_on_level:
			drop_through()
	elif abs(dx) < 10.0:
		target_speed = 0.0
	if (dy <= 20.0 or stay_on_level) and not has_floor_ahead(facing):
		target_speed = 0.0                  # same level or above (or it can't leave its level): it doesn't throw itself off
	if leash_blocks():
		target_speed = 0.0
	velocity.x = move_toward(velocity.x, target_speed * slope_factor(), 900.0 * delta)


# Lost her: keeps going the way she was running for a bit, then checks the crates near there
func start_tracking() -> void:
	tracking = true
	checking_crate = null
	investigate_x = last_seen.x + last_seen_direction * track_distance
	show_question()
	change_state(State.INVESTIGATE)


func start_climb(ladder: Node2D) -> void:
	climb_ladder = ladder
	velocity = Vector2.ZERO
	set_collision_mask_value(2, false)
	change_state(State.CLIMB)


func update_climb(_delta: float) -> void:
	if climb_ladder == null or not is_instance_valid(climb_ladder):
		end_climb()
		return
	global_position.x = move_toward(global_position.x, climb_ladder.global_position.x, 2.0)
	velocity = Vector2(0.0, -climb_speed)
	if global_position.y <= climb_ladder.get_top_y():
		global_position.y = climb_ladder.get_top_y() - 1.0
		velocity = Vector2.ZERO
		end_climb()


func end_climb() -> void:
	climb_ladder = null
	set_collision_mask_value(2, true)
	change_state(State.CHASE)


func drop_through() -> void:
	set_collision_mask_value(2, false)
	drop_timer = 0.3


# A ladder on its level that goes up, the one closest to the way to the target
func ladder_towards(target_x: float) -> Node2D:
	var best: Node2D = null
	var best_cost = INF
	for ladder in get_tree().get_nodes_in_group("ladders"):
		if abs(ladder.get_bottom_y() - global_position.y) > 14.0 or ladder.get_top_y() > global_position.y - 20.0:
			continue
		var lx = ladder.global_position.x
		if leash_distance > 0.0 and abs(lx - home_x) > leash_distance:
			continue
		var cost = abs(lx - global_position.x) + abs(lx - target_x)
		if cost < best_cost:
			best = ladder
			best_cost = cost
	return best


func leash_blocks() -> bool:
	return leash_distance > 0.0 and abs(global_position.x + facing * 4.0 - home_x) > leash_distance \
		and sign(global_position.x - home_x) == facing


# Steep ramps slow it down
func slope_factor() -> float:
	if is_on_floor() and get_floor_angle() > 0.35:
		return ramp_speed_factor
	return 1.0


func start_attack() -> void:
	change_state(State.ATTACK)
	velocity.x = 0.0
	has_hit_this_attack = false
	attack_shape.shape.size = Vector2(46, 52)            # tall enough to catch her on a low ledge
	attack_hitbox.position = Vector2(facing * 24, -30)
	play_anim("attack")


func update_attack(player: Node2D) -> void:
	velocity.x = 0.0
	# Gebura swung right as it was about to hit: clash (+16 on its dice, so she loses... and dies)
	if target == player and anim_frame == 3 and player and not has_hit_this_attack and player.has_method("can_clash_with") and player.can_clash_with(self):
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


# Only whoever it's fighting gets hit (not crates, not other rats)
func check_attack_hit() -> void:
	if has_hit_this_attack or target == null or not is_instance_valid(target):
		return
	for area in attack_hitbox.get_overlapping_areas():
		var victim = area.get_parent()
		if victim != target or not victim.has_method("take_hit"):
			continue
		has_hit_this_attack = true
		if victim.is_in_group("player"):
			victim.take_hit(attack_damage, facing, self, false, false, "slash")
		else:
			victim.take_hit(rat_damage, facing, "slash", self)
		return


# ---------- Seeing, hearing, the alarm ----------

func get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


# Feet height of anyone (Gebura's position is the middle of her body)
func feet_of(node: Node2D) -> float:
	return node.get_feet_y() if node.has_method("get_feet_y") else node.global_position.y


func facing_to(x: float) -> int:
	return 1 if x > global_position.x else -1


func is_gone(node: Node2D) -> bool:
	return node.get("is_dying") == true or node.get("is_dead") == true


func can_see(who: Node2D, chasing: bool = false) -> bool:
	if who == null or is_gone(who):
		return false
	var dx = who.global_position.x - global_position.x
	var dy = feet_of(who) - global_position.y
	# Hidden behind a crate: invisible, unless it saw her get in there
	if who.get("is_hidden") == true and not (chasing and saw_her_hide):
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
	var query = PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -40), Vector2(who.global_position.x, feet_of(who) - 24.0), 1)
	# (its own body and the one it's looking at don't count as something in the way)
	var ignored: Array[RID] = [get_rid()]
	if who is CollisionObject2D:
		ignored.append(who.get_rid())
	query.exclude = ignored
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func keeps_track_of(player: Node2D) -> bool:
	if is_gone(player):
		return false
	if player.get("is_hidden") == true and not saw_her_hide:
		return false
	var offset = Vector2(player.global_position.x, feet_of(player)) - global_position
	return offset.length() <= lose_distance


# The moment she gets behind a crate decides it: if it was chasing her and right there, it saw her
# do it and she's still "visible" to it. If not, she's gone for it, even if it walks right past the crate.
func watch_hiding(player: Node2D) -> void:
	if player == null:
		return
	var hidden = player.get("is_hidden") == true
	if hidden and not player_was_hidden:
		var offset = Vector2(player.global_position.x, feet_of(player)) - global_position
		saw_her_hide = target == player and state in [State.CHASE, State.ATTACK, State.TRASH, State.HIT, State.ALERT] \
			and abs(offset.x) <= hidden_reveal_distance and abs(offset.y) < 30.0
	elif not hidden:
		saw_her_hide = false
	player_was_hidden = hidden


func visible_rat() -> Node2D:
	var best: Node2D = null
	var best_distance = INF
	for rat in get_tree().get_nodes_in_group("rats"):
		if is_gone(rat) or not can_see(rat):
			continue
		var distance = global_position.distance_to(rat.global_position)
		if distance < best_distance:
			best = rat
			best_distance = distance
	return best


# Once fighting a rat it doesn't need to see it in front: it just has to be around
func can_reach_rat(rat: Node2D) -> bool:
	return not is_gone(rat) and abs(rat.global_position.x - global_position.x) <= sight_range * 1.5 \
		and abs(rat.global_position.y - global_position.y) <= sight_height * 1.4


func engage_rat(rat: Node2D) -> void:
	target = rat
	face_towards(rat.global_position.x)
	time_unseen = 0.0
	last_seen = Vector2(rat.global_position.x, rat.global_position.y)
	hide_question()
	change_state(State.CHASE)


func spot_player(player: Node2D, show_mark: bool = true) -> void:
	target = player
	face_towards(player.global_position.x)
	time_unseen = 0.0
	last_seen = Vector2(player.global_position.x, feet_of(player))
	player_spotted.emit()
	hide_question()
	if show_mark:
		show_alert()
		change_state(State.ALERT)
		play_anim("idle")
		raise_alarm(last_seen)
	else:
		change_state(State.CHASE)


# The other Sweepers close by come running to where she was seen
func raise_alarm(where: Vector2) -> void:
	for other in get_tree().get_nodes_in_group("sweepers"):
		if other != self and other.global_position.distance_to(global_position) <= alarm_radius:
			other.hear_alarm(where)


func hear_alarm(where: Vector2) -> void:
	if state in [State.CHASE, State.ATTACK, State.TRASH, State.CLASHING, State.CLIMB, State.ALERT]:
		return
	target = get_player()
	last_seen = where
	last_seen_direction = 0
	time_unseen = 0.0
	face_towards(where.x)
	show_alert(false)
	change_state(State.ALERT)
	play_anim("idle")


# Noise from Gebura (or a crate breaking): it comes to check
func hear_noise(where: Vector2, radius: float) -> void:
	if global_position.distance_to(where) > radius:
		return
	match state:
		State.PATROL, State.SEARCH, State.INVESTIGATE:
			tracking = false
			checking_crate = null
			investigate_x = where.x
			face_towards(where.x)
			show_question()
			change_state(State.INVESTIGATE)
		State.CHASE:
			if target == get_player() and time_unseen > 0.0:
				# Can't see her, but it hears where she is
				last_seen = Vector2(where.x, last_seen.y)
				time_unseen = max(time_unseen - 1.0, 0.0)


func crate_near(x: float) -> Node2D:
	for crate in get_tree().get_nodes_in_group("hide_spots"):
		if abs(crate.global_position.x - x) <= crate_check_distance and abs(crate.global_position.y - global_position.y) < 30.0:
			return crate
	return null


func has_floor_ahead(direction: float) -> bool:
	if direction == 0 or not is_on_floor():
		return true
	var from = global_position + Vector2(direction * 14.0, -4.0)
	var query = PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 28), collision_mask)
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


func show_alert(with_sound: bool = true) -> void:
	if no_marks:
		return
	alert_label.visible = true
	alert_label.modulate.a = 1.0
	alert_label.scale = Vector2(0.2, 0.2)
	alert_label.position.y = -92.0
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(alert_label, "scale", Vector2(1.25, 1.25), 0.08).set_trans(Tween.TRANS_BACK)
	tween.tween_property(alert_label, "position:y", -100.0, 0.08)
	tween.chain().tween_property(alert_label, "scale", Vector2.ONE, 0.08)
	if with_sound:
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




# ---------- The "?" (heard something / lost her) ----------

func build_question_label() -> void:
	question_label = Label.new()
	question_label.text = "?"
	question_label.add_theme_font_size_override("font_size", 24)
	question_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	question_label.add_theme_color_override("font_outline_color", Color.BLACK)
	question_label.add_theme_constant_override("outline_size", 6)
	question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question_label.size = Vector2(30, 34)
	question_label.position = Vector2(-15, -96)
	question_label.z_index = 20
	question_label.visible = false
	add_child(question_label)


func show_question() -> void:
	if no_marks:
		return
	question_label.visible = true
	question_label.modulate.a = 1.0


func hide_question() -> void:
	question_label.visible = false


# ---------- Gebura's side of the interface ----------

# Her hits don't hurt it: at most it flinches, and that wakes it up if it was patrolling.
# A rat hitting it (attacker = the rat) starts a fight with that rat.
# Its fuel tank (E.G.O. Gift) can only come from a Sweeper that Gebura herself kills, never from one
# the train runs over. Sweepers can't be killed in a fight yet: when they can, their death calls this.
func roll_tank_drop() -> void:
	if Inventory.has("sweeper_fuel_tank") or randf() >= tank_drop_chance:
		return
	load("res://props/fuel_tank_pickup.gd").spawn(get_parent(), global_position)


# A W Corp train went over it (Mission 1 tunnel): it falls (death animation) behind the train.
func hit_by_train() -> bool:
	if is_dead:
		return false
	is_dead = true
	remove_from_group("sweepers")
	remove_from_group("enemies")
	remove_from_group("noise_listeners")
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED     # out of the physics too: nothing can touch it now
	# What's left of it: the death animation, behind the train
	load("res://props/sweeper_corpse.gd").spawn(get_parent(), global_position, facing)
	return true


func take_hit(_damage: int, from_direction: int, _damage_type: String = "", attacker: Node2D = null) -> void:
	flash()
	if attacker != null and attacker.is_in_group("rats"):
		# A rat hit it: it turns on the rat, even if it was after Gebura
		if target != attacker and state not in [State.ATTACK, State.TRASH, State.CLASHING, State.CLIMB]:
			engage_rat(attacker)
		return
	match state:
		State.PATROL, State.SEARCH, State.INVESTIGATE:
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
			if state == State.CLIMB:
				return 0.16
			return 0.075 if state == State.CHASE else 0.13
		"attack":
			return ATTACK_FRAME_TIMES[index]
		"hit":
			return 0.05
	return 0.1


func update_animation(delta: float) -> void:
	# Pick the looping animation for the free states (attack, trash and hit drive their own)
	if state in [State.PATROL, State.SEARCH, State.ALERT, State.CHASE, State.INVESTIGATE]:
		play_anim("run" if abs(velocity.x) > 5.0 else "idle")
	if state == State.CLIMB:
		# No climbing sprite: the run cycle, slowly, while it goes up
		play_anim("run")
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
