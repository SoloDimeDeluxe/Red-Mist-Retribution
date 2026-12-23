extends Node2D

# Mission 1: "Menos de diez minutos" / "Less than ten minutes".
# 03:13 AM, the Night in the Backstreets has started. Kali has to get through the rainy streets
# to an open residential building while the Sweepers hunt. Fighting them is suicide:
# rooftops, crates and the dash are the way through.
#
# The mission is a chain of streets, one screen each. To go from one to the next she stands in
# the street's exit (an alley, a passage) and presses up. The last exit is the building's door:
# going in there ends the demo. Dying sends her back to the start of the street she was in.

const RAIN = preload("res://assets/audio/sfx/rain_loop.ogg")
const NEXT_SCENE = "res://ui/main_menu.tscn"
const ROOM_WIDTH = 640.0
const ROOM_SPACING = 1200.0          # rooms sit side by side in the level, with walls between them

# The streets, in the order she goes through them (backgrounds by Valentin Reyes).
# Room i covers x = i * 1200 ... i * 1200 + its width (640 unless it says otherwise) in the level.
# spawn_x: where she shows up when she arrives (room pixels). exit: x range of the alley/door
# she has to press up in. "goal": that exit ends the mission.
# "track": where a W Corp train passes in that picture, in the picture's own pixels (1344x756):
# near/far = the line the wheels run on, height = train height at the near end, depth = perspective
# (how much further the far end is), clip = where the track goes behind a building, speed = px/s at the near end
const ROOMS = [
	# Start: the plaza with the big pillar (Valentin's full design), drawn 1.8x bigger than the screen so
	# Kali looks the right size: the camera follows her around, so its picture is placed in the level
	# ("world_bg") instead of on the screen. The only way left is over the pillar; the exit is the alley on the left.
	{"texture": preload("res://assets/backgrounds/m1_start_plaza.png"), "world_bg": true, "width": 1152.0,
		"spawn_x": 505.8, "exit": Vector2(157, 257), "floor_y": 569.5, "height": 768.0},
	# Section 2 (Valentin's design): the alley of the fire escapes. Starts on the street on the left, with
	# five Sweepers guarding the doors; the way is up: pipes, footbridges, fire escapes, the rope bridge,
	# and the exit is the tunnel on the rooftop on the right. "foreground": the railings and fences, drawn over Kali.
	{"texture": preload("res://assets/backgrounds/m1_fire_escapes.png"), "world_bg": true, "width": 1119.8,
		"foreground": preload("res://assets/backgrounds/m1_fire_escapes_rails.png"),
		"spawn_x": 93.9, "exit": Vector2(985, 1045), "exit_y": 133.0, "floor_y": 440.0, "height": 480.0},
	# Section 3 (Valentin's design): the W Corp tunnel. Two tracks with security doors, trains taking turns
	# on them (see tunnel_trains.gd). She comes out of the tunnel on the left, up on the upper track; the exit is
	# the tunnel going on at the right end of the lower walkway. No rats here: crates, and Sweepers that keep coming.
	{"texture": preload("res://assets/backgrounds/m1_tunnel.png"), "world_bg": true, "width": 1119.8, "tunnel": true,
		"spawn_x": 30.0, "spawn_y": 140.4, "floor_y": 347.8, "height": 480.0,
		# Two ways out, one per track: she comes out on that same track in the next street
		# (from right after the last door's frame to the end of the street; the lower track has two heights:
		# the walkway and the rails under it)
		"exits": [{"x": Vector2(1060, 1120), "y": 321.4, "to": "lower"}, {"x": Vector2(1060, 1120), "y": 347.8, "to": "lower"},
			{"x": Vector2(1060, 1120), "y": 140.4, "to": "upper"}]},
	# Section 4 (Valentin's design): the tracks come out of the tunnel over the City and curve up into the sky.
	# No Sweepers, but trains still run on them (edge_trains.gd). The way on is jumping into the gap between
	# the building and the wall on the right before the train catches her; any other fall is death.
	# She shows up on the track she left the tunnel by.
	{"texture": preload("res://assets/backgrounds/m1_city_edge.png"), "world_bg": true, "width": 1136.3, "edge_trains": true,
		"spawn_x": 30.0, "spawn_y": 322.5, "floor_y": 620.0, "height": 480.0,
		"spawns": {"upper": Vector2(30.0, 138.0), "lower": Vector2(30.0, 322.5)},
		"foreground": preload("res://assets/backgrounds/m1_city_edge_rails.png"),     # the terrace's railing and boxes
		"drop_hint": Vector2(773.0, 384.0),        # chevrons over the gap: the way on is down
		# The way on: dropping into the gap between the building and the wall on the right. Falling anywhere else: death.
		"fall_exit": Rect2(684.0, 430.0, 178.5, 400.0), "death_zone": Rect2(-40.0, 430.0, 724.0, 400.0)},
	# Section 5 (Valentin's design): the street before the neighbourhood. She falls in from the sky, top left,
	# gets hurt in the fall and limps (walks slowly) the whole street. Right as she reaches the neighbourhood's
	# gate, a big horde of Sweepers shows up, and that's the end of the mission.
	{"texture": preload("res://assets/backgrounds/m1_barrio.png"), "world_bg": true, "width": 1119.8,
		# (she always drops in from the sky here, even when coming back after dying; she only gets hurt by the
		# real fall from the previous street, or when testing this street with F6)
		"spawn_x": 105.0, "spawn_y": -30.0, "floor_y": 420.0, "height": 480.0, "spawns": {"fall": Vector2(105.0, -30.0)},
		"foreground": preload("res://assets/backgrounds/m1_barrio_front.png"),     # the green bin, in front of her
		"no_dash": true,
		# stampede_x: the stampede starts being heard (louder as she goes on). horde_x: the horde shows up,
		# from the left, right as she reaches the neighbourhood's gate.
		"hp_after_fall": 20, "stagger_lock": 99.0, "untouchable": true, "walk_only": true, "limp": 0.25, "stampede_x": 200.0, "horde_x": 895.0},
		# hp_after_fall: her HP drops to this when she lands (never raises it). stagger_lock: the bar stays there.
		# untouchable: she can't die here. horde_x: in front of the fence, as far as she gets: she freezes there,
		# turns around to face the horde (which only shows up then) and waits until it fades to black
]
const TRAIN_TEXTURE = preload("res://assets/sprites/w_train.png")
const TrainTrack = preload("res://levels/train_track.gd")
const TunnelTrains = preload("res://levels/tunnel_trains.gd")
const EdgeTrains = preload("res://levels/edge_trains.gd")
const DropHint = preload("res://levels/drop_hint.gd")
# Kali landing hurt after the fall into section 5:
# "dying female" - AmeAngelofSin (freesound.org, CC BY 4.0), one groan cut from it
const FALL_GROAN = preload("res://assets/audio/sfx/kali_fall_groan.ogg")
# "Fall debris (crash)" - xkeril (freesound.org, CC0)
const FALL_CRASH = preload("res://assets/audio/sfx/kali_fall_crash.ogg")
# "Stampede" - bevibeldesign (freesound.org, CC0): the horde coming, before it's seen
const STAMPEDE = preload("res://assets/audio/sfx/horde_stampede.ogg")
const ReadabilityMarks = preload("res://levels/readability_marks.gd")
# "Sci-Fi Whoosh.wav" - sonicboom_sfx (freesound.org, CC BY 3.0)
const TRAIN_SOUND = preload("res://assets/audio/sfx/w_train_whoosh.ogg")
# Music: "Intervallo V-2 Boss Battle Theme 1" - Limbus Company OST, Project Moon
const MUSIC = preload("res://assets/audio/music/intervallo_v2_limbus.ogg")
@export var music_volume_db: float = -10.0
# Testing: running this scene on its own from the editor (F6) starts in this street (0 = the first one,
# 4 = the last one). -1 = always from the start. Only in the editor: an exported game ignores it.
@export var test_start_room: int = 4
@export var train_interval_min: float = 9.0
@export var train_interval_max: float = 16.0

# The street she reached last: survives the reload after a death (reset by the cutscene before the mission)
static var checkpoint_room: int = 0

var hud_layer: CanvasLayer
var clock_label: Label
var objective_label: Label
var end_label: Label
var fade: ColorRect
var exit_prompt: Label
var rain_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var blink_time: float = 0.0
var finished: bool = false
var changing_room: bool = false
var current_room: int = 0
var exit_prompt_world: Node2D        # holds the ▲, placed in the level over the current exit

var bg_layer: CanvasLayer
var bg_rects: Array = []             # one TextureRect per street
var train_tracks: Array = []         # one per street (null where there are no tracks)
var train_light: ColorRect
var train_player: AudioStreamPlayer
var train_timer: float = 4.0
var train_running: bool = false
var tunnels: Dictionary = {}
var rumble_timer: float = 0.0            # the stampede's shaking moves the camera this often
var base_stagger_recovery = null         # whether her stagger bar drained by itself before a street locked it
var base_has_dash = null                 # whether she could dash before a street took it away
var base_move_speed: float = -1.0     # Kali's own walking speed (some streets slow her down)
var hurt_on_landing: int = 0          # damage still to take when she lands from a fall
var horde_started: bool = false
var stampede: AudioStreamPlayer = null
var horde: Array = []
var horde_seen: bool = false         # room index -> its tunnel trains (section 3)

@onready var player: CharacterBody2D = $Player


func _ready() -> void:
	GameSettings.ensure_loaded(get_tree())
	# Launched straight from the editor (F6): this is the very first scene of the run
	var arrival = ""
	if OS.has_feature("editor") and Engine.get_frames_drawn() < 5 and test_start_room >= 0:
		checkpoint_room = clamp(test_start_room, 0, ROOMS.size() - 1)
		arrival = "fall"          # as if she had just come down from the street before
	build_overlay()
	# Section 3: one Sweeper up and one down, in one of the spots Valentin marked (different every time).
	# More show up as she gets through the doors (tunnel_trains.gd)
	keep_random(get_tree().get_nodes_in_group("tunnel_upper_spot"), 1)
	keep_random(get_tree().get_nodes_in_group("tunnel_lower_spot"), 1)
	# Platform edges, walls and what can be used, marked the same way in every street
	var marks = ReadabilityMarks.new()
	add_child(marks)
	marks.build($Level)
	place_player_in_room(clamp(checkpoint_room, 0, ROOMS.size() - 1), arrival)

	rain_player = AudioStreamPlayer.new()
	var stream = RAIN.duplicate()
	stream.loop = true
	rain_player.stream = stream
	rain_player.bus = "SFX"
	rain_player.volume_db = -9.0
	add_child(rain_player)
	rain_player.play()

	var music = MUSIC.duplicate()
	music.loop = true
	music_player = AudioStreamPlayer.new()
	music_player.stream = music
	music_player.bus = "Music"
	music_player.process_mode = Node.PROCESS_MODE_ALWAYS   # keeps playing in the pause menu
	music_player.volume_db = -40.0
	add_child(music_player)
	music_player.play()
	create_tween().tween_property(music_player, "volume_db", music_volume_db, 1.5)

	# The objective shows up for a few seconds
	var tween = create_tween()
	tween.tween_interval(0.4)
	tween.tween_property(objective_label, "modulate:a", 1.0, 0.5)
	tween.tween_interval(5.0)
	tween.tween_property(objective_label, "modulate:a", 0.45, 1.0)


func keep_random(spots: Array, count: int) -> void:
	spots.shuffle()
	for i in range(count, spots.size()):
		spots[i].queue_free()


func spanish() -> bool:
	return GameSettings.language == "es"


# ---------- Rooms ----------

func room_start(index: int) -> float:
	return index * ROOM_SPACING


func place_player_in_room(index: int, arrival: String = "") -> void:
	current_room = index
	checkpoint_room = index
	var start = room_start(index)
	var spawn_x: float = ROOMS[index]["spawn_x"]
	var spawn_y: float = ROOMS[index].get("spawn_y", room_floor(index))
	# Arriving by a particular way (the upper or lower track): its own spot
	var spawns: Dictionary = ROOMS[index].get("spawns", {})
	if spawns.has(arrival):
		spawn_x = spawns[arrival].x
		spawn_y = spawns[arrival].y
	player.global_position = Vector2(start + spawn_x, 0.0)
	player.set_feet_y(spawn_y - 2.0)
	# Limping (section 5): slower for the whole street
	if base_move_speed < 0.0:
		base_move_speed = player.move_speed
	player.move_speed = base_move_speed * ROOMS[index].get("limp", 1.0)
	player.is_limping = ROOMS[index].has("limp")
	# Too hurt to dash (section 5)
	if base_has_dash == null:
		base_has_dash = player.has_dash
	player.has_dash = base_has_dash and not ROOMS[index].get("no_dash", false)
	# Falling in from the sky hurts a bit (when she lands)
	hurt_on_landing = 1 if arrival == "fall" and ROOMS[index].has("hp_after_fall") else 0
	player.story_safe = ROOMS[index].get("untouchable", false)
	player.walk_only = ROOMS[index].get("walk_only", false)     # too hurt: she can only walk
	player.frozen = false
	if base_stagger_recovery == null:
		base_stagger_recovery = player.stagger_passive_recovery
	player.stagger_passive_recovery = base_stagger_recovery and not ROOMS[index].has("stagger_lock")
	player.velocity = Vector2.ZERO
	# Facing into the room
	var width = room_width(index)
	player.facing_direction = -1 if spawn_x > width / 2 else 1
	player.camera.limit_left = int(start)
	player.camera.limit_right = int(start + width)
	player.camera.limit_top = 0
	player.camera.limit_bottom = int(ROOMS[index].get("height", 360.0))
	player.camera.reset_smoothing()
	for i in bg_rects.size():
		bg_rects[i].modulate.a = 1.0 if i == index else 0.0
	train_timer = randf_range(3.0, 6.0)


func room_width(index: int) -> float:
	return ROOMS[index].get("width", ROOM_WIDTH)


func room_floor(index: int) -> float:
	return ROOMS[index].get("floor_y", 340.0)


# Height of the ground at the exit (the street, unless the exit is up on a rooftop)
func room_exit_y(index: int) -> float:
	return ROOMS[index].get("exit_y", room_floor(index))


# The exits of a street: x range, ground height and where it leads ("to": the arrival spot in the next one)
func room_exits(index: int) -> Array:
	var room: Dictionary = ROOMS[index]
	if room.has("exits"):
		return room["exits"]
	if room.has("exit"):
		return [{"x": room["exit"], "y": room_exit_y(index), "to": ""}]
	return []


# The exit she's standing in (on its ground, not on a platform above it), or an empty Dictionary
func player_in_exit() -> Dictionary:
	if not player.is_on_floor() or player.get("is_dying") == true or player.get("is_staggered") == true:
		return {}
	var local_x = player.global_position.x - room_start(current_room)
	for exit in room_exits(current_room):
		var range_x: Vector2 = exit["x"]
		if local_x >= range_x.x and local_x <= range_x.y and abs(player.get_feet_y() - exit["y"]) <= 8.0:
			return exit
	return {}


func update_exit(delta: float) -> void:
	var exit: Dictionary = {} if changing_room or finished else player_in_exit()
	var inside = not exit.is_empty()
	if inside:
		var range_x: Vector2 = exit["x"]
		# The prompt bobs above the exit, in the level
		exit_prompt_world.global_position = Vector2(room_start(current_room) + (range_x.x + range_x.y) / 2.0,
			exit["y"] - 88.0 + sin(blink_time * 5.0) * 3.0)
	exit_prompt.modulate.a = move_toward(exit_prompt.modulate.a, 1.0 if inside else 0.0, delta * 6.0)
	if inside and Input.is_action_just_pressed("move_up"):
		if ROOMS[current_room].get("goal", false):
			finished = true
			finish_demo()
		else:
			go_to_room(current_room + 1, exit.get("to", ""))
	update_falls()
	update_landing_hurt()
	update_horde()


func play_sound(stream: AudioStream, volume: float) -> void:
	var sound = AudioStreamPlayer.new()
	sound.stream = stream
	sound.bus = "SFX"
	sound.volume_db = volume
	add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)


func update_landing_hurt() -> void:
	if hurt_on_landing <= 0 or not player.is_on_floor():
		return
	player.hp = min(player.hp, ROOMS[current_room]["hp_after_fall"])   # left at 20 (if she had less, it stays)
	hurt_on_landing = 0
	play_sound(FALL_CRASH, -4.0)
	get_tree().create_timer(0.12).timeout.connect(play_sound.bind(FALL_GROAN, -2.0))
	if player.has_method("shake_camera"):
		player.shake_camera(4.0, 0.3)
	player.sprite.modulate = Color(1.0, 0.45, 0.45)
	create_tween().tween_property(player.sprite, "modulate", Color.WHITE, 0.4)


# Section 5's ending. As she limps on, a stampede is heard behind her, louder and louder; right as she
# reaches the neighbourhood's gate, the horde of Sweepers comes into sight from the left, running at her.
# They never get to her: when they're about to, the mission ends.
func update_horde() -> void:
	var room: Dictionary = ROOMS[current_room]
	if room.has("stagger_lock") and not changing_room:
		player.stagger = room["stagger_lock"]          # nearly broken, the whole street
	if finished or changing_room or not room.has("horde_x") or player.get("is_dying") == true:
		return
	var x = player.global_position.x - room_start(current_room)
	# The stampede (looping, louder the closer she gets to the gate), until the horde is seen
	if stampede == null and x >= room["stampede_x"]:
		stampede = AudioStreamPlayer.new()
		stampede.stream = STAMPEDE.duplicate()
		stampede.stream.loop = true
		stampede.bus = "SFX"
		add_child(stampede)
		stampede.play()
	var progress = clamp((x - room["stampede_x"]) / (room["horde_x"] - room["stampede_x"]), 0.0, 1.0)
	if stampede and not horde_seen:
		stampede.volume_db = lerp(-8.0, 6.0, progress)
	# The horde: from off screen on the left
	if not horde_started and x >= room["horde_x"]:
		horde_started = true
		player.story_safe = true
		player.frozen = true
		player.velocity.x = 0.0
		player.facing_direction = -1        # turns around, towards where the stampede comes from
		var sweeper_scene = load("res://enemies/sweeper.tscn")
		var left_edge = screen_left_edge()
		for i in 10:
			var sweeper = sweeper_scene.instantiate()
			var spawn_x = max(room_start(current_room) + 15.0, left_edge - 50.0 - i * 34.0 + randf_range(-8.0, 8.0))
			sweeper.position = Vector2(spawn_x, room["floor_y"])
			sweeper.patrol_distance = 0.0
			sweeper.chase_speed = 200.0          # a horde in full run: much faster than her limping
			sweeper.investigate_speed = 200.0
			sweeper.no_marks = true              # they already know she's there: no "!" or "?"
			add_child(sweeper)
			sweeper.hear_alarm(player.global_position)
			horde.append(sweeper)
	if not horde_started:
		if stampede:
			rumble(lerp(0.4, 2.0, progress))       # the ground shakes more the closer they get
		return
	# The sound cuts the moment the first one comes into sight
	var left_edge = screen_left_edge()
	var closest = INF
	for sweeper in horde:
		if not is_instance_valid(sweeper):
			continue
		if not horde_seen and sweeper.global_position.x > left_edge + 6.0:
			horde_seen = true
			if stampede:
				stampede.stop()
		closest = min(closest, abs(sweeper.global_position.x - player.global_position.x))
	# Ten of them in full run: the shaking keeps growing as they close in
	rumble(lerp(4.0, 2.0, clamp((closest - 130.0) / 500.0, 0.0, 1.0)))
	# About to catch her (or she made it to the end of the street): the end
	if closest < 130.0:
		finished = true
		player.move_speed = 0.0
		player.velocity.x = 0.0
		if stampede:
			stampede.stop()
		player.camera.offset = Vector2.ZERO
		finish_demo()


func screen_left_edge() -> float:
	var camera = get_viewport().get_camera_2d()
	if camera == null:
		return player.global_position.x - 330.0
	return camera.get_screen_center_position().x - get_viewport_rect().size.x / camera.zoom.x / 2.0


# Streets where the way on is a drop (falling into it takes her to the next street) or that have a deadly
# fall (falling into it kills her). Rects in room pixels.
func update_falls() -> void:
	if changing_room or finished or player.get("is_dying") == true:
		return
	var room: Dictionary = ROOMS[current_room]
	var feet = Vector2(player.global_position.x - room_start(current_room), player.get_feet_y())
	if room.has("fall_exit") and room["fall_exit"].has_point(feet):
		go_to_room(current_room + 1, "fall")
	elif room.has("death_zone") and room["death_zone"].has_point(feet):
		player.die()


func go_to_room(index: int, arrival: String = "") -> void:
	changing_room = true
	player.set_physics_process(false)
	var out = create_tween()
	out.tween_property(fade, "modulate:a", 1.0, 0.25)
	await out.finished
	place_player_in_room(index, arrival)
	player.set_physics_process(true)
	await get_tree().create_timer(0.1).timeout
	var back = create_tween()
	back.tween_property(fade, "modulate:a", 0.0, 0.3)
	await back.finished
	changing_room = false


# ---------- Screen overlay ----------

func build_overlay() -> void:
	build_backgrounds()

	# Rain in screen space (so it covers the whole view wherever the camera goes)
	var rain_layer = CanvasLayer.new()
	rain_layer.layer = 5
	add_child(rain_layer)
	rain_layer.add_child(make_rain())

	hud_layer = CanvasLayer.new()
	hud_layer.layer = 90
	add_child(hud_layer)

	clock_label = Label.new()
	clock_label.text = "03:13 AM"
	clock_label.add_theme_font_size_override("font_size", 14)
	clock_label.add_theme_color_override("font_outline_color", Color.BLACK)
	clock_label.add_theme_constant_override("outline_size", 3)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	clock_label.offset_right = -8
	clock_label.offset_left = -8
	clock_label.offset_top = 8
	hud_layer.add_child(clock_label)

	objective_label = Label.new()
	objective_label.text = "Llegá a un edificio residencial abierto. No pelees.  (▲ en los callejones para avanzar)" if spanish() \
		else "Reach an open residential building. Don't fight.  (▲ in the alleys to go on)"
	objective_label.add_theme_font_size_override("font_size", 10)
	objective_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.85))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 3)
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objective_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	objective_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	objective_label.offset_right = -8
	objective_label.offset_left = -8
	objective_label.offset_top = 28
	objective_label.modulate.a = 0.0
	hud_layer.add_child(objective_label)

	exit_prompt = Label.new()
	exit_prompt.text = "▲"
	exit_prompt.add_theme_font_size_override("font_size", 18)
	exit_prompt.add_theme_color_override("font_color", Color(1.0, 0.92, 0.8))
	exit_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	exit_prompt.add_theme_constant_override("outline_size", 4)
	exit_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	exit_prompt.size = Vector2(24, 24)
	exit_prompt.position = Vector2(-12, 0)
	exit_prompt.modulate.a = 0.0
	exit_prompt_world = Node2D.new()
	exit_prompt_world.z_index = 30
	add_child(exit_prompt_world)
	exit_prompt_world.add_child(exit_prompt)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0)
	fade.size = Vector2(640, 360)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	hud_layer.add_child(fade)

	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 16)
	end_label.add_theme_color_override("font_color", Color(0.9, 0.16, 0.12))
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_label.size = Vector2(640, 360)
	end_label.modulate.a = 0.0
	hud_layer.add_child(end_label)


func make_rain() -> CPUParticles2D:
	var particles = CPUParticles2D.new()
	particles.amount = 200
	particles.lifetime = 0.6
	particles.preprocess = 1.0
	particles.position = Vector2(320, -20)
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(380, 10)
	particles.direction = Vector2(0.15, 1)
	particles.spread = 2.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 650.0
	particles.initial_velocity_max = 800.0
	var streak = GradientTexture2D.new()
	var gradient = Gradient.new()
	gradient.set_color(0, Color(0.8, 0.85, 0.95, 0.0))
	gradient.set_color(1, Color(0.8, 0.85, 0.95, 0.4))
	streak.gradient = gradient
	streak.fill_from = Vector2(0, 0)
	streak.fill_to = Vector2(0, 1)
	streak.width = 1
	streak.height = 14
	particles.texture = streak
	particles.rotation = -0.15
	return particles


# ---------- Backgrounds and the W Corp train ----------

func build_backgrounds() -> void:
	bg_layer = CanvasLayer.new()
	bg_layer.layer = -10              # behind everything in the level
	add_child(bg_layer)
	var black = ColorRect.new()
	black.color = Color(0, 0, 0)
	black.size = Vector2(640, 360)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.add_child(black)
	for i in ROOMS.size():
		var room = ROOMS[i]
		if room.get("world_bg", false):
			# Picture placed in the level: it scrolls with the camera (this room is taller than the screen)
			var picture = Sprite2D.new()
			picture.texture = room["texture"]
			picture.centered = false
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			picture.scale = Vector2.ONE * room_width(i) / float(room["texture"].get_width())
			picture.position = Vector2(room_start(i), 0)
			picture.modulate = Color(0.85, 0.85, 0.92)
			picture.z_index = -50
			add_child(picture)
			if room.has("foreground"):
				# Railings and fences: same picture, only those parts, drawn in front of Kali
				var front = Sprite2D.new()
				front.texture = room["foreground"]
				front.centered = false
				front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				front.scale = picture.scale
				front.position = picture.position
				front.modulate = picture.modulate
				front.z_index = 20
				add_child(front)
			if room.get("tunnel", false):
				var tunnel = TunnelTrains.new()
				add_child(tunnel)
				tunnel.setup(picture.position, picture.scale.x)
				tunnels[i] = tunnel
			if room.has("drop_hint"):
				var hint = DropHint.new()
				hint.position = Vector2(room_start(i), 0.0) + room["drop_hint"]
				add_child(hint)
			if room.get("edge_trains", false):
				var edge = EdgeTrains.new()
				add_child(edge)
				edge.setup(picture.position, picture.scale.x)
				tunnels[i] = edge
			bg_rects.append(TextureRect.new())     # nothing on the screen layer for this room
			bg_layer.add_child(bg_rects[-1])
			train_tracks.append(null)
			continue
		var rect = TextureRect.new()
		rect.texture = room["texture"]
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.size = Vector2(640, 360)
		rect.modulate = Color(0.78, 0.78, 0.86, 0.0)     # night: a bit darker and bluer
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_layer.add_child(rect)
		bg_rects.append(rect)
		# The train lives inside the picture (it fades with it), in the picture's pixels
		var track = null
		if room.has("track"):
			track = TrainTrack.new()
			track.scale = Vector2.ONE * rect.size.x / float(room["texture"].get_width())
			track.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			track.setup(room["track"], TRAIN_TEXTURE)
			rect.add_child(track)
		train_tracks.append(track)

	# Its blue lights wash over the street while it goes by
	train_light = ColorRect.new()
	train_light.color = Color(0.3, 0.6, 1.0, 0.0)
	train_light.size = Vector2(640, 360)
	train_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	train_light.material = additive
	bg_layer.add_child(train_light)

	train_player = AudioStreamPlayer.new()
	train_player.stream = TRAIN_SOUND
	train_player.bus = "SFX"
	add_child(train_player)


func update_trains(delta: float) -> void:
	if train_running or changing_room or train_tracks[current_room] == null:
		return
	train_timer -= delta
	if train_timer <= 0.0:
		pass_train(current_room)


func pass_train(index: int) -> void:
	train_running = true
	var track = train_tracks[index]
	var data = ROOMS[index]["track"]
	var start = track.start_head()
	var finish = track.end_head()
	var unit_px = data["near"].distance_to(data["far"]) * track.depth_ratio
	var travel = (finish - start) * unit_px / data["speed"]
	train_player.volume_db = -3.0
	train_player.play()
	await get_tree().create_timer(0.3).timeout       # the whoosh peaks right as the train crosses the screen
	track.head = start
	track.running = true
	var tween = create_tween()
	tween.tween_method(set_train_head.bind(track), start, finish, travel)
	var light = create_tween()
	light.tween_property(train_light, "color:a", 0.07, travel * 0.3)
	light.tween_interval(travel * 0.4)
	light.tween_property(train_light, "color:a", 0.0, travel * 0.3)
	await tween.finished
	track.running = false
	track.queue_redraw()
	train_running = false
	train_timer = randf_range(train_interval_min, train_interval_max)


func set_train_head(value: float, track) -> void:
	track.head = value
	track.queue_redraw()


func _process(delta: float) -> void:
	blink_time += delta
	update_trains(delta)
	for index in tunnels:
		tunnels[index].set_active(index == current_room and not changing_room and not finished)
	update_exit(delta)
	# The clock keeps blinking red: the Night has started
	var pulse = 0.5 + 0.5 * sin(blink_time * 4.0)
	clock_label.add_theme_color_override("font_color", Color(1.0, 0.12, 0.08).lerp(Color(1.0, 0.55, 0.5), pulse * 0.5))


# She made it inside: end of the demo
func finish_demo() -> void:
	checkpoint_room = 0
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var out = create_tween().set_parallel(true)
	out.tween_property(fade, "modulate:a", 1.0, 0.8)
	out.tween_property(rain_player, "volume_db", -24.0, 0.8)
	await out.finished
	end_label.text = "MISIÓN 1 — CONTINUARÁ\n\nGracias por jugar la demo" if spanish() \
		else "MISSION 1 — TO BE CONTINUED\n\nThanks for playing the demo"
	var card = create_tween()
	card.tween_property(end_label, "modulate:a", 1.0, 1.0)
	card.tween_interval(3.0)
	card.tween_property(end_label, "modulate:a", 0.0, 1.0)
	card.parallel().tween_property(rain_player, "volume_db", -60.0, 1.0)
	card.parallel().tween_property(music_player, "volume_db", -60.0, 1.0)
	await card.finished
	get_tree().change_scene_to_file(NEXT_SCENE)


# The stampede shaking the street: small, constant jolts of the camera (scaled by the screen shake option)
func rumble(strength: float) -> void:
	rumble_timer -= get_process_delta_time()
	if rumble_timer > 0.0:
		return
	rumble_timer = 0.05
	strength *= GameSettings.screen_shake
	player.camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0) * 0.7) * strength
