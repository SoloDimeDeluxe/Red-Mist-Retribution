extends Node2D

# Mission 1: "Menos de diez minutos" / "Less than ten minutes".
# 03:13 AM, the Night in the Backstreets has started. Kali has to run west through the rainy
# streets to an open residential building while the Sweepers hunt. Fighting them is suicide:
# rooftops, crates and the dash are the way through.
# Reaching the building's door ends the demo.

const RAIN = preload("res://assets/audio/sfx/rain_loop.ogg")
const NEXT_SCENE = "res://ui/main_menu.tscn"

# The streets she runs through, from west (the goal) to east (the start). Each one covers a stretch
# of the level and they crossfade when she goes from one to the next (backgrounds by Valentin Reyes).
# "track": where a W Corp train passes in that picture, in the picture's own pixels (1344x756):
# near/far = the line the wheels run on, height = train height at the near end, depth = perspective
# (how much further the far end is), clip = where the track goes behind a building, speed = px/s at the near end
const SEGMENTS = [
	{"texture": preload("res://assets/backgrounds/m1_residential.png"), "end_x": 650.0},
	{"texture": preload("res://assets/backgrounds/m1_alley.png"), "end_x": 1300.0,
		"track": {"near": Vector2(0, 688), "far": Vector2(1344, 688), "height": 280.0, "speed": 2900.0}},
	# On the elevated bridge: big on the left, getting smaller until it goes behind the building on the right
	{"texture": preload("res://assets/backgrounds/m1_elevated.png"), "end_x": 1950.0,
		"track": {"near": Vector2(0, 80), "far": Vector2(1165, 305), "height": 185.0, "depth": 3.5, "clip_max_x": 1165.0, "speed": 2600.0}},
	# On the high iron bridge, coming out from behind the building on the left
	{"texture": preload("res://assets/backgrounds/m1_arches.png"), "end_x": 99999.0,
		"track": {"near": Vector2(398, 234), "far": Vector2(1344, 234), "height": 74.0, "clip_min_x": 398.0, "speed": 1500.0}},
]
const BG_ZOOM = 1.08                 # a bit bigger than the screen, so it can slide a little (parallax)
const TRAIN_TEXTURE = preload("res://assets/sprites/w_train.png")
const TrainTrack = preload("res://levels/train_track.gd")
# "Sci-Fi Whoosh.wav" - sonicboom_sfx (freesound.org, CC BY 3.0)
const TRAIN_SOUND = preload("res://assets/audio/sfx/w_train_whoosh.ogg")
# Music: "Intervallo V-2 Boss Battle Theme 1" - Limbus Company OST, Project Moon
const MUSIC = preload("res://assets/audio/music/intervallo_v2_limbus.ogg")
@export var music_volume_db: float = -10.0
@export var train_interval_min: float = 9.0
@export var train_interval_max: float = 16.0

@export var level_width: float = 2600.0

var hud_layer: CanvasLayer
var clock_label: Label
var objective_label: Label
var end_label: Label
var fade: ColorRect
var rain_player: AudioStreamPlayer
var blink_time: float = 0.0
var finished: bool = false

var bg_layer: CanvasLayer
var bg_rects: Array = []             # one TextureRect per street
var current_segment: int = -1
var train_tracks: Array = []         # one per street (null where there are no tracks)
var train_light: ColorRect
var train_player: AudioStreamPlayer
var train_timer: float = 4.0
var train_running: bool = false
var music_player: AudioStreamPlayer

@onready var player: CharacterBody2D = $Player
@onready var goal: Area2D = $Goal


func _ready() -> void:
	GameSettings.ensure_loaded(get_tree())
	build_overlay()
	# She came running from the east: facing west, the way she has to go
	player.facing_direction = -1
	player.camera.limit_left = 0
	player.camera.limit_right = int(level_width)
	player.camera.limit_bottom = 360
	goal.body_entered.connect(_on_goal_body_entered)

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


func spanish() -> bool:
	return GameSettings.language == "es"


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
	objective_label.text = "◄  Llegá a un edificio residencial abierto, hacia el oeste. No pelees." if spanish() \
		else "◄  Reach an open residential building to the west. Don't fight."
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
	for segment in SEGMENTS:
		var rect = TextureRect.new()
		rect.texture = segment["texture"]
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.size = Vector2(640, 360) * BG_ZOOM
		rect.position = Vector2(0, -360 * (BG_ZOOM - 1.0) / 2.0)
		rect.modulate = Color(0.78, 0.78, 0.86, 0.0)     # night: a bit darker and bluer
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_layer.add_child(rect)
		bg_rects.append(rect)
		# The train lives inside the picture (it moves and fades with it), in the picture's pixels
		var track = null
		if segment.has("track"):
			track = TrainTrack.new()
			track.scale = Vector2.ONE * rect.size.x / float(segment["texture"].get_width())
			track.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			track.setup(segment["track"], TRAIN_TEXTURE)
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


func segment_at(x: float) -> int:
	for i in SEGMENTS.size():
		if x < SEGMENTS[i]["end_x"]:
			return i
	return SEGMENTS.size() - 1


func update_backgrounds(delta: float) -> void:
	var view_center = player.camera.get_screen_center_position()
	var index = segment_at(view_center.x)
	if index != current_segment:
		var first = current_segment == -1
		current_segment = index
		for i in bg_rects.size():
			var target = 1.0 if i == index else 0.0
			if first:
				bg_rects[i].modulate.a = target
			else:
				create_tween().tween_property(bg_rects[i], "modulate:a", target, 0.7)
	# Slight slide inside each street: the picture moves slower than the level
	# (measured on the camera center, which can't go closer than 320 px to the level's edges)
	var start_x = 320.0 if index == 0 else SEGMENTS[index - 1]["end_x"]
	var end_x = min(SEGMENTS[index]["end_x"], level_width - 320.0)
	var progress = clamp((view_center.x - start_x) / max(end_x - start_x, 1.0), 0.0, 1.0)
	var slide = 640.0 * (BG_ZOOM - 1.0)
	for rect in bg_rects:
		rect.position.x = -slide * progress

	# Now and then a train goes by on the tracks of the current street
	if not train_running and train_tracks[index] != null:
		train_timer -= delta
		if train_timer <= 0.0:
			pass_train(index)


func pass_train(index: int) -> void:
	train_running = true
	var track = train_tracks[index]
	var segment = SEGMENTS[index]
	var start = track.start_head()
	var finish = track.end_head()
	var unit_px = segment["track"]["near"].distance_to(segment["track"]["far"]) * track.depth_ratio
	var travel = (finish - start) * unit_px / segment["track"]["speed"]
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
	update_backgrounds(delta)
	# The clock keeps blinking red: the Night has started
	blink_time += delta
	var pulse = 0.5 + 0.5 * sin(blink_time * 4.0)
	clock_label.add_theme_color_override("font_color", Color(1.0, 0.12, 0.08).lerp(Color(1.0, 0.55, 0.5), pulse * 0.5))


func _on_goal_body_entered(body: Node2D) -> void:
	if finished or not body.is_in_group("player") or body.get("is_dying") == true:
		return
	finished = true
	finish_demo()


# She made it inside: end of the demo
func finish_demo() -> void:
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
