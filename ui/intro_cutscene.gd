class_name IntroCutscene
extends CanvasLayer

# Opening cutscene of the tutorial: Gebura walks through the rainy Backstreets
# towards the Hana Association branch, then complains about the exam.
#
#     await IntroCutscene.play(self, dialogue_lines)     (from the level's _ready)
#
# Music: "Backstreets" - Limbus Company OST, Project Moon.

signal finished

const BACKGROUND = "res://assets/backgrounds/hana_branch_rain.png"
const MUSIC = "res://assets/audio/music/backstreets_limbus.ogg"
const RAIN = "res://assets/audio/sfx/rain_loop.ogg"
const FOOTSTEPS = "res://assets/audio/sfx/footsteps_rain.ogg"

const WALK_TIME = 6.0          # seconds of walking (footsteps + slow push towards the building)

var lines: Array = []
var root: Control
var background: TextureRect
var fade: ColorRect
var black: ColorRect
var skip_walk: bool = false
var music_player: AudioStreamPlayer
var rain_player: AudioStreamPlayer
var steps_player: AudioStreamPlayer
var location_layer: CanvasLayer
var location_label: Label


# Added right away (no waiting a frame), so the level is never seen before the cutscene's black screen
static func play(parent: Node, dialogue_lines: Array) -> void:
	var cutscene = IntroCutscene.new()
	cutscene.lines = dialogue_lines
	parent.add_child(cutscene)
	await cutscene.finished


func _ready() -> void:
	layer = 85                       # under the dialogue box (90), over the game
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	build()
	run()


func build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	black = ColorRect.new()
	black.color = Color(0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(black)

	# The street, a bit bigger than the screen so it can slowly push in
	background = TextureRect.new()
	background.texture = load(BACKGROUND)
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.size = Vector2(640, 360)
	background.pivot_offset = Vector2(320, 150)      # zoom towards the Hana building
	root.add_child(background)

	root.add_child(make_rain())

	# Location, like the corner label in Library of Ruina.
	# It lives on its own layer above everything (dialogue box and portraits included)
	location_layer = CanvasLayer.new()
	location_layer.layer = 99
	add_child(location_layer)
	var location = Label.new()
	location_label = location
	location.text = "INTRO_LOCATION"
	location.add_theme_font_size_override("font_size", 9)
	location.add_theme_color_override("font_color", Color(0.92, 0.88, 0.85))
	location.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	location.add_theme_constant_override("outline_size", 3)
	location.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	location.mouse_filter = Control.MOUSE_FILTER_IGNORE
	location_layer.add_child(location)
	# Pinned to the top right corner and growing to the left, so long names never get cut
	location.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	location.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	location.offset_right = -8
	location.offset_left = -8
	location.offset_top = 8

	# Music credit, bottom left
	var credit = Label.new()
	credit.text = "INTRO_MUSIC_CREDIT"
	credit.add_theme_font_size_override("font_size", 7)
	credit.add_theme_color_override("font_color", Color(0.8, 0.75, 0.72, 0.85))
	credit.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	credit.add_theme_constant_override("outline_size", 3)
	credit.position = Vector2(8, 8)
	root.add_child(credit)
	var credit_fade = credit.create_tween()
	credit_fade.tween_interval(7.0)
	credit_fade.tween_property(credit, "modulate:a", 0.0, 1.0)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	# Sounds: music on the Music bus, rain and steps on the SFX bus (so the volume sliders work)
	music_player = make_player(MUSIC, "Music", true)
	rain_player = make_player(RAIN, "SFX", true)
	steps_player = make_player(FOOTSTEPS, "SFX", false)


# The label sits above the black fade, so it follows the fade by hand
func _process(_delta: float) -> void:
	if location_label and fade:
		location_label.modulate.a = 1.0 - fade.modulate.a


func make_player(path: String, bus: String, loop: bool) -> AudioStreamPlayer:
	var player = AudioStreamPlayer.new()
	var stream = load(path)
	if stream and loop and "loop" in stream:
		stream.loop = true
	player.stream = stream
	player.bus = bus
	player.volume_db = -60.0
	add_child(player)
	return player


# Thin falling streaks drawn over the picture
func make_rain() -> CPUParticles2D:
	var rain = CPUParticles2D.new()
	rain.amount = 160
	rain.lifetime = 0.6
	rain.preprocess = 1.0
	rain.position = Vector2(320, -20)
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(360, 10)
	rain.direction = Vector2(0.15, 1)
	rain.spread = 2.0
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = 600.0
	rain.initial_velocity_max = 750.0
	var streak = GradientTexture2D.new()
	var gradient = Gradient.new()
	gradient.set_color(0, Color(0.8, 0.85, 0.95, 0.0))
	gradient.set_color(1, Color(0.8, 0.85, 0.95, 0.45))
	streak.gradient = gradient
	streak.fill_from = Vector2(0, 0)
	streak.fill_to = Vector2(0, 1)
	streak.width = 1
	streak.height = 14
	rain.texture = streak
	rain.rotation = -0.15
	return rain


func run() -> void:
	music_player.play()
	rain_player.play()
	steps_player.play()

	# Fade in picture and sound together
	var intro = create_tween().set_parallel(true)
	intro.tween_property(fade, "modulate:a", 0.0, 2.0)
	intro.tween_property(music_player, "volume_db", -8.0, 3.0)
	intro.tween_property(rain_player, "volume_db", -10.0, 2.0)
	intro.tween_property(steps_player, "volume_db", -4.0, 1.0)
	# Slow push towards the building: Gebura is walking there
	intro.tween_property(background, "scale", Vector2(1.12, 1.12), WALK_TIME + 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Walk (Esc / Start skips straight to the dialogue)
	var walked = 0.0
	while walked < WALK_TIME and not skip_walk:
		await get_tree().process_frame
		walked += get_process_delta_time()
	# She stops in front of the gate
	var stop = create_tween()
	stop.tween_property(steps_player, "volume_db", -60.0, 0.8)
	await stop.finished
	steps_player.stop()

	if lines.size() > 0:
		await DialogueBox.play(get_tree(), lines)
		get_tree().paused = true    # the dialogue gives the pause back: we still need it

	# Fade everything out and hand over to the game
	var outro = create_tween().set_parallel(true)
	outro.tween_property(fade, "modulate:a", 1.0, 1.2)
	outro.tween_property(music_player, "volume_db", -60.0, 1.8)
	outro.tween_property(rain_player, "volume_db", -60.0, 1.8)
	await outro.finished
	get_tree().paused = false
	finished.emit()

	# Fade the black away over the tutorial
	location_layer.visible = false
	background.visible = false
	black.visible = false
	var reveal = create_tween()
	reveal.tween_property(fade, "modulate:a", 0.0, 0.6)
	await reveal.finished
	queue_free()


# Esc / Start during the walk jumps to the dialogue (the dialogue has its own skip)
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and get_tree().get_nodes_in_group("dialogue").is_empty():
		get_viewport().set_input_as_handled()
		skip_walk = true
