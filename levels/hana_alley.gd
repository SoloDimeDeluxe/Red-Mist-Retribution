extends Node

# Story scene before Mission 1: "Menos de diez minutos" / "Less than ten minutes".
# Kali was just thrown out of the Hana branch at 03:05 AM. Every shelter is closed and the
# Night in the Backstreets starts at 3:13. Ends with the Sweepers' eyes lighting up in the
# alley and a hard cut to Mission 1, with the player already in control.
# Everything is built in code, like the waiting room scene.

const BACKGROUND = "res://assets/backgrounds/hana_branch_rain.png"
const RAIN = preload("res://assets/audio/sfx/rain_loop.ogg")
const FOOTSTEPS = preload("res://assets/audio/sfx/footsteps_rain.ogg")
const TICK = preload("res://assets/audio/sfx/clock_tick.ogg")
const DOOR = preload("res://assets/audio/sfx/door_slam.ogg")
const SIREN = preload("res://assets/audio/sfx/siren_313.ogg")
const NEXT_SCENE = "res://levels/mission_1.tscn"

const KALI_NEUTRAL = "res://assets/portraits/kali/kali_fixer_base.png"
const KALI_ANNOYED = "res://assets/portraits/kali/kali_fixer_annoyed.png"

# Where the eyes light up in the dark corners of the alley (screen pixels, 640x360)
const EYE_SPOTS = [Vector2(313, 221), Vector2(452, 236), Vector2(152, 248), Vector2(556, 222), Vector2(236, 236), Vector2(60, 300)]
const EYE_COLORS = [Color(1.0, 0.18, 0.1), Color(1.0, 0.62, 0.15)]

var root: Control
var background: TextureRect
var rain: CPUParticles2D
var fade: ColorRect
var top_layer: CanvasLayer
var location_label: Label
var clock_label: Label
var rain_player: AudioStreamPlayer
var steps_player: AudioStreamPlayer
var tick_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var siren_player: AudioStreamPlayer

var tick_interval: float = 0.0
var tick_volume_db: float = -10.0
var tick_timer: float = 0.0
var clock_alert: bool = false
var blink_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.ensure_loaded(get_tree())
	build()
	run()


func spanish() -> bool:
	return GameSettings.language == "es"


# ---------- Building the screen ----------

func build() -> void:
	var layer = CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	root = Control.new()
	root.size = Vector2(640, 360)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var black = ColorRect.new()
	black.color = Color(0, 0, 0)
	black.size = Vector2(640, 360)
	root.add_child(black)

	background = TextureRect.new()
	background.texture = load(BACKGROUND)
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.size = Vector2(640, 360)
	background.modulate = Color(0.62, 0.62, 0.72)    # 3 AM: much darker than when she arrived
	root.add_child(background)

	rain = make_rain()
	root.add_child(rain)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0)
	fade.size = Vector2(640, 360)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	top_layer = CanvasLayer.new()
	top_layer.layer = 99
	add_child(top_layer)
	location_label = make_corner_label(9, 8)
	location_label.text = "Callejón exterior de la Asociación Hana – Backstreets del Distrito 23" if spanish() \
		else "Alley outside the Hana Association – District 23 Backstreets"
	clock_label = make_corner_label(14, 22)

	rain_player = make_player(RAIN, true)
	steps_player = make_player(FOOTSTEPS)
	tick_player = make_player(TICK)
	sfx_player = make_player(DOOR)
	siren_player = make_player(SIREN)


func make_rain() -> CPUParticles2D:
	var particles = CPUParticles2D.new()
	particles.amount = 220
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
	gradient.set_color(1, Color(0.8, 0.85, 0.95, 0.5))
	streak.gradient = gradient
	streak.fill_from = Vector2(0, 0)
	streak.fill_to = Vector2(0, 1)
	streak.width = 1
	streak.height = 14
	particles.texture = streak
	particles.rotation = -0.15
	return particles


func make_corner_label(font_size: int, top: float) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.85))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_layer.add_child(label)
	label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -8
	label.offset_left = -8
	label.offset_top = top
	label.modulate.a = 0.0
	return label


func make_player(stream: AudioStream, loop: bool = false) -> AudioStreamPlayer:
	var player = AudioStreamPlayer.new()
	if loop and stream and "loop" in stream:
		stream = stream.duplicate()
		stream.loop = true
	player.stream = stream
	player.bus = "SFX"
	add_child(player)
	return player


# ---------- Clock ----------

func _process(delta: float) -> void:
	if tick_interval > 0:
		tick_timer -= delta
		if tick_timer <= 0:
			tick_timer = tick_interval
			tick_player.volume_db = tick_volume_db
			tick_player.pitch_scale = randf_range(0.97, 1.03)
			tick_player.play()
	if clock_alert:
		blink_time += delta
		var pulse = 0.5 + 0.5 * sin(blink_time * 6.0)
		clock_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.88).lerp(Color(1.0, 0.25, 0.2), pulse))


func set_clock(text: String, alert: bool = false, solid_red: bool = false) -> void:
	clock_label.text = text
	clock_alert = alert
	if solid_red:
		clock_label.add_theme_color_override("font_color", Color(1.0, 0.12, 0.08))
	elif not alert:
		clock_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.85))
	clock_label.pivot_offset = clock_label.size / 2
	var tween = create_tween()
	tween.tween_property(clock_label, "scale", Vector2(1.3, 1.3), 0.06)
	tween.tween_property(clock_label, "scale", Vector2.ONE, 0.12)


func format_clock(minutes_after_midnight: int) -> String:
	return "%02d:%02d AM" % [minutes_after_midnight / 60, minutes_after_midnight % 60]


# ---------- The scene ----------

func run() -> void:
	# Black: the armored shutter slams shut behind her, then the rain hits
	fade.modulate.a = 1.0
	play_sfx(DOOR, -1.0)
	await get_tree().create_timer(0.9).timeout
	rain_player.volume_db = -60.0
	rain_player.play()
	create_tween().tween_property(rain_player, "volume_db", -7.0, 1.2)
	siren_player.volume_db = -22.0         # a district warning siren, far away
	siren_player.pitch_scale = 1.0
	siren_player.play()
	set_clock(format_clock(3 * 60 + 5), true)
	var intro = create_tween().set_parallel(true)
	intro.tween_property(fade, "modulate:a", 0.0, 1.2)
	intro.tween_property(location_label, "modulate:a", 1.0, 1.2)
	intro.tween_property(clock_label, "modulate:a", 1.0, 1.2)
	await intro.finished
	tick_interval = 1.0
	tick_volume_db = -14.0

	# Part 1: at Hana's closed door
	await say([
		kali(KALI_ANNOYED,
			"¡Tch! ¡Cerraron la compuerta blindada en nuestras narices! Malditos perros de oficina...",
			"Tch! They slammed the armored shutter right in our faces! Damn office dogs..."),
		kali(KALI_NEUTRAL,
			"Tres y cinco de la mañana... Menos de diez minutos para las 3:13. Los demás recién graduados ya salieron corriendo en todas direcciones.",
			"Three-oh-five in the morning... Less than ten minutes until 3:13. The other new graduates already scattered in every direction."),
		kali(KALI_ANNOYED,
			"Ni siquiera tengo un contrato activo todavía y ya me están tirando a los lobos. Si sigo parada acá discutiendo con una puerta cerrada, soy comida.",
			"I don't even have an active contract yet and they're already throwing me to the wolves. If I stand here arguing with a locked door, I'm dead meat."),
	])

	# Part 2: running against the clock (03:05 -> 03:12), quick steps over puddles
	await run_skip(3 * 60 + 5, 3 * 60 + 12)
	tick_interval = 0.6
	tick_volume_db = -7.0
	await say([
		kali(KALI_ANNOYED,
			"¡Mierda! Todos los refugios cercanos ya bajaron sus persianas de acero... Nadie abre después de las tres.",
			"Shit! Every nearby shelter already dropped its steel shutters... Nobody opens up after three."),
		kali(KALI_NEUTRAL,
			"Tiene que haber algún edificio residencial abierto a un par de cuadras hacia el oeste. Si consigo meterme y trabar una puerta antes de la hora, las reglas de la Ciudad les prohíben entrar.",
			"There has to be an open residential building a couple blocks west. If I can get inside and barricade a door before the hour hits, the City's laws forbid them from entering."),
	])

	# 03:13: the clock turns bright red, the deep siren of the Night, eyes in the dark
	tick_interval = 0.0
	set_clock(format_clock(3 * 60 + 13), false, true)
	siren_player.stop()
	siren_player.volume_db = -1.0
	siren_player.pitch_scale = 0.78        # deeper: this is the real one
	siren_player.play()
	var dark = create_tween().set_parallel(true)
	dark.tween_property(background, "modulate", Color(0.36, 0.3, 0.36), 1.4)
	dark.tween_property(rain_player, "volume_db", -11.0, 1.4)
	await get_tree().create_timer(1.0).timeout
	await light_up_eyes()
	await get_tree().create_timer(0.6).timeout
	await say([kali(KALI_ANNOYED,
		"...Demasiado tarde. Ya salieron. No puedo pelear contra esas cosas con este pedazo de hierro oxidado... ¡A correr!",
		"...Too late. They're out. I can't fight those things with this hunk of rusted iron... Move!")])

	# Hard cut to the gameplay (from the first street)
	get_tree().paused = false
	load("res://levels/mission_1.gd").checkpoint_room = 0
	get_tree().change_scene_to_file(NEXT_SCENE)


# Short black cut: fast steps splashing through puddles while the clock races ahead
func run_skip(from_minutes: int, to_minutes: int) -> void:
	var to_black = create_tween()
	to_black.tween_property(fade, "modulate:a", 1.0, 0.3)
	await to_black.finished
	steps_player.volume_db = -3.0
	steps_player.pitch_scale = 1.35         # running, not walking
	steps_player.play()
	var steps = 14
	for i in steps + 1:
		var minutes = int(lerp(float(from_minutes), float(to_minutes), float(i) / steps))
		clock_label.text = format_clock(minutes)
		tick_player.volume_db = -12.0
		tick_player.play()
		await get_tree().create_timer(0.11).timeout
	set_clock(format_clock(to_minutes), true)
	var stop = create_tween()
	stop.tween_property(steps_player, "volume_db", -60.0, 0.4)
	stop.parallel().tween_property(fade, "modulate:a", 0.0, 0.4)
	await stop.finished
	steps_player.stop()


# Pairs of red and amber eyes open one after another in the dark corners of the alley
func light_up_eyes() -> void:
	var order = range(EYE_SPOTS.size())
	order.shuffle()
	for index in order:
		var pair = make_eye_pair(EYE_SPOTS[index], EYE_COLORS[randi() % EYE_COLORS.size()])
		root.add_child(pair)
		root.move_child(pair, rain.get_index())     # behind the rain and the fade
		var tween = create_tween()
		tween.tween_property(pair, "modulate:a", 1.0, 0.25)
		await get_tree().create_timer(randf_range(0.18, 0.4)).timeout


func make_eye_pair(center: Vector2, color: Color) -> Control:
	var pair = Control.new()
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.modulate.a = 0.0
	var glow = GradientTexture2D.new()
	var gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	gradient.colors = PackedColorArray([Color(1.0, 0.95, 0.85, 1.0), color, Color(color.r, color.g, color.b, 0.0)])
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 16
	glow.height = 16
	var additive = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for side in [-1, 1]:
		var eye = TextureRect.new()
		eye.texture = glow
		eye.material = additive
		eye.size = Vector2(7, 5)
		eye.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		eye.position = center + Vector2(side * 3.0 - 3.5, -2.5)
		eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(eye)
	return pair


func say(lines: Array) -> void:
	await DialogueBox.play(get_tree(), lines)
	get_tree().paused = false


func play_sfx(stream: AudioStream, volume_db: float) -> void:
	sfx_player.stream = stream
	sfx_player.volume_db = volume_db
	sfx_player.play()


func kali(portrait: String, text_es: String, text_en: String) -> Dictionary:
	return {"speaker": "Kali", "title_es": "Fixer de Grado 9", "title_en": "Grade 9 Fixer",
		"portrait": portrait, "side": "right", "es": text_es, "en": text_en}
