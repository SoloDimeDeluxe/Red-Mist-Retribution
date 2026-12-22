extends Node

# Story scene after the tutorial: "Trámite de Validación".
# Kali waits in line at the Hana branch to get her license stamped while the clock
# crawls towards 3:13 AM (the Night in the Backstreets). Then she's thrown out.
# Everything is built in code, like the intro cutscene.

const BACKGROUND = "res://assets/backgrounds/hana_hq_hall.png"
const RAIN = preload("res://assets/audio/sfx/rain_loop.ogg")
const TICK = preload("res://assets/audio/sfx/clock_tick.ogg")
const STAMP = preload("res://assets/audio/sfx/stamp_thud.ogg")
const BEEP = preload("res://assets/audio/sfx/confirm_beep.ogg")
const DOOR = preload("res://assets/audio/sfx/door_slam.ogg")
const SIREN = preload("res://assets/audio/sfx/siren_313.ogg")
# People waiting: "AmbLm Ext Day Applause People Crowd Walla..." - ludwigmueller (freesound.org, CC0), a calm stretch, muffled
const MURMUR = preload("res://assets/audio/sfx/crowd_murmur_loop.ogg")
# "Keyboard typing 1 sentence" - luutoo (freesound.org, CC BY 3.0)
const TYPING = preload("res://assets/audio/sfx/keyboard_typing.ogg")
# "Printing page (SoundAction 258)" - alexarje (freesound.org, CC BY 4.0)
const PRINTING = preload("res://assets/audio/sfx/printing_page.ogg")
# "Sigh2" - topschool (freesound.org, CC0)
const SIGH = preload("res://assets/audio/sfx/kali_sigh.ogg")
# Loudspeaker on/off: "Walkie Talkie Beep" - SoundBiterSFX (freesound.org, CC0)
const SPEAKER_BEEP = preload("res://assets/audio/sfx/speaker_beep.ogg")
const NEXT_SCENE = "res://ui/main_menu.tscn"

const KALI_NEUTRAL = "res://assets/portraits/kali/kali_fixer_base.png"
const KALI_ANNOYED = "res://assets/portraits/kali/kali_fixer_annoyed.png"
const KALI_SIGH = "res://assets/portraits/kali/kali_fixer_sigh.png"
# The Hana examiner at his desk: announces the results and later throws everyone out
const CLERK = "res://assets/portraits/hana_clerk.png"
const CLERK_SCALE = 0.72    # he's drawn much bigger than Kali

var root: Control
var background: TextureRect
var fade: ColorRect
var top_layer: CanvasLayer
var location_label: Label
var clock_label: Label
var end_label: Label
var rain_player: AudioStreamPlayer
var tick_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var siren_player: AudioStreamPlayer
var murmur_player: AudioStreamPlayer
var office_player: AudioStreamPlayer    # typing and printing at the counters
var voice_player: AudioStreamPlayer     # Kali's sigh
var office_timer: float = 3.0
var office_active: bool = true

var tick_interval: float = 1.0      # seconds between clock ticks (shorter = more tension)
var tick_volume_db: float = -16.0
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
	root.position = Vector2.ZERO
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
	background.modulate = Color(0.82, 0.82, 0.86)    # a bit dim: it's the middle of the night
	root.add_child(background)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0)
	fade.size = Vector2(640, 360)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	# Location and clock on their own layer, above the dialogue box
	top_layer = CanvasLayer.new()
	top_layer.layer = 99
	add_child(top_layer)
	location_label = make_corner_label(9, 8)
	location_label.text = "Asociación Hana – Sucursal del Distrito 23 · Sala de espera" if spanish() \
		else "Hana Association – District 23 Branch · Waiting Room"
	clock_label = make_corner_label(14, 22)
	clock_label.text = ""

	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 16)
	end_label.add_theme_color_override("font_color", Color(0.9, 0.16, 0.12))
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_label.size = Vector2(640, 360)
	end_label.modulate.a = 0.0
	top_layer.add_child(end_label)

	rain_player = make_player(RAIN, "SFX", true)
	murmur_player = make_player(MURMUR, "SFX", true)
	office_player = make_player(TYPING, "SFX")
	voice_player = make_player(SIGH, "SFX")
	tick_player = make_player(TICK, "SFX")
	sfx_player = make_player(STAMP, "SFX")
	siren_player = make_player(SIREN, "SFX")


func make_corner_label(font_size: int, top: float) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.85))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_layer.add_child(label)
	# Pinned to the top right corner and growing to the left
	label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -8
	label.offset_left = -8
	label.offset_top = top
	label.modulate.a = 0.0
	return label


func make_player(stream: AudioStream, bus: String, loop: bool = false) -> AudioStreamPlayer:
	var player = AudioStreamPlayer.new()
	# Loops are set on a copy, so the same sound used elsewhere doesn't start looping too
	if loop and stream and "loop" in stream:
		stream = stream.duplicate()
		stream.loop = true
	player.stream = stream
	player.bus = bus
	add_child(player)
	return player


# ---------- Clock ticking and blinking ----------

func _process(delta: float) -> void:
	# Now and then someone types at the counters, or a page gets printed
	if office_active:
		office_timer -= delta
		if office_timer <= 0:
			office_timer = randf_range(3.0, 7.0)
			var typing = randf() < 0.7
			play_office(TYPING if typing else PRINTING, -7.0 if typing else -12.0, randf_range(1.5, 3.5))
	if tick_interval > 0:
		tick_timer -= delta
		if tick_timer <= 0:
			tick_timer = tick_interval
			tick_player.volume_db = tick_volume_db
			tick_player.pitch_scale = randf_range(0.97, 1.03)
			tick_player.play()
	# From 02:56 the clock blinks soft red
	if clock_alert:
		blink_time += delta
		var pulse = 0.5 + 0.5 * sin(blink_time * 5.0)
		clock_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.88).lerp(Color(1.0, 0.25, 0.2), pulse))


func set_clock(text: String, alert: bool = false) -> void:
	clock_label.text = text
	clock_alert = alert
	if not alert:
		clock_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.85))
	# Little pop when the time changes
	clock_label.pivot_offset = clock_label.size / 2
	var tween = create_tween()
	tween.tween_property(clock_label, "scale", Vector2(1.25, 1.25), 0.06)
	tween.tween_property(clock_label, "scale", Vector2.ONE, 0.12)


# Black screen while the minutes fly by (fast ticking, the clock runs to the next time)
func time_skip(from_minutes: int, to_minutes: int, alert: bool = false) -> void:
	var to_black = create_tween()
	to_black.tween_property(fade, "modulate:a", 1.0, 0.4)
	await to_black.finished
	var old_interval = tick_interval
	tick_interval = 0.07
	var steps = 18
	for i in steps + 1:
		var minutes = int(lerp(float(from_minutes), float(to_minutes), float(i) / steps))
		clock_label.text = format_clock(minutes)
		await get_tree().create_timer(0.07).timeout
	tick_interval = old_interval
	set_clock(format_clock(to_minutes), alert)
	var from_black = create_tween()
	from_black.tween_property(fade, "modulate:a", 0.0, 0.4)
	await from_black.finished


func format_clock(minutes_after_midnight: int) -> String:
	return "%02d:%02d AM" % [minutes_after_midnight / 60, minutes_after_midnight % 60]


# ---------- The scene ----------

func run() -> void:
	rain_player.volume_db = -60.0
	rain_player.play()
	murmur_player.volume_db = -60.0
	murmur_player.play()
	var sounds_in = create_tween().set_parallel(true)
	sounds_in.tween_property(rain_player, "volume_db", -18.0, 2.0)     # rain on the windows, muffled
	sounds_in.tween_property(murmur_player, "volume_db", -9.0, 2.0)   # people waiting
	fade.modulate.a = 1.0
	var intro = create_tween().set_parallel(true)
	intro.tween_property(fade, "modulate:a", 0.0, 1.2)
	intro.tween_property(location_label, "modulate:a", 1.0, 1.2)
	await intro.finished

	# Part 1: the announcement
	await announce([
		speaker_line("Atención a todos los aspirantes aprobados. Su examen práctico ha sido registrado como satisfactorio.",
			"Attention all passing applicants. Your practical exam has been logged as satisfactory."),
		speaker_line("Sin embargo, su credencial provisional aún no tiene validez legal. Formarán fila en la ventanilla 4 para el sellado oficial y el alta en la red de contratos.",
			"However, your provisional credential holds no legal validity yet. Form a line at Counter 4 for official stamping and registration into the contract network."),
	])
	await say([kali(KALI_ANNOYED,
		"¿Otra fila más? Ya rompí sus muñecos y me entregaron el plástico. ¿Qué diferencia hace un maldito sello?",
		"Another line? I already smashed your dummies and got the card. What difference does a damn stamp make?")])
	await announce([speaker_line(
		"Sin el sello de validación, cualquier contrato que acepte será considerado actividad ilegal de Sindicato. Siguiente.",
		"Without the validation stamp, any contract you accept will be classified as illegal Syndicate activity. Next.")])

	# Part 2: hours in line
	create_tween().tween_property(clock_label, "modulate:a", 1.0, 0.3)
	await time_skip(10, 1 * 60 + 45)
	voice_player.volume_db = -4.0
	voice_player.play()
	await get_tree().create_timer(1.2).timeout
	await say([kali(KALI_SIGH,
		"Esto no avanza nada... Apenas somos veinte personas y llevan más de dos horas revisando papeles.",
		"This isn't moving at all... There are barely twenty of us and they've spent over two hours checking paperwork.")])

	await time_skip(1 * 60 + 45, 2 * 60 + 30)
	murmur_player.volume_db = -12.0          # fewer people left in line
	tick_volume_db = -12.0
	await say([kali(KALI_NEUTRAL,
		"Tch. Ya pasó la medianoche hace rato... Si no apuran el paso, me va a agarrar la madrugada en la calle.",
		"Tch. It's well past midnight already... If they don't hurry up, I'm going to get caught outside in the early hours.")])

	await time_skip(2 * 60 + 30, 2 * 60 + 56, true)
	murmur_player.volume_db = -16.0
	tick_volume_db = -6.0                 # the ticking gets louder
	tick_interval = 0.75
	await say([kali(KALI_ANNOYED,
		"Malditos burócratas, la hora se me está comiendo y se acercan las 3:13... Si no termino pronto, va a empezar la Noche en los Backstreets.",
		"Damn bureaucrats, time is eating me alive and 3:13 is almost here... If I don't finish soon, the Night in the Backstreets is going to start.")])

	# Part 3: the stamp and the eviction (03:04)
	await time_skip(2 * 60 + 56, 3 * 60 + 4, true)
	office_active = false
	play_office(PRINTING, -4.0, 2.2)        # her registration gets printed...
	await get_tree().create_timer(2.4).timeout
	play_sfx(STAMP, 0.0)                     # ...and stamped
	await get_tree().create_timer(0.35).timeout
	play_sfx(BEEP, -6.0)
	await get_tree().create_timer(0.4).timeout
	await say([
		npc("Evaluador de Hana", "Hana Examiner",
			"Registro completado. Ya figura como Fixer de Grado 9 activa. Por favor, despejen el edificio de inmediato; la sucursal cierra por mantenimiento nocturno.",
			"Registration complete. You are now listed as an active Grade 9 Fixer. Please clear the building immediately; this branch is closing for nightly maintenance."),
		kali(KALI_ANNOYED,
			"¡¿Despejar el edificio?! ¡Miren el reloj, son más de las tres! ¿Nos van a tirar afuera justo antes de que salgan los Sweepers?!",
			"Clear the building?! Look at the clock, it's past three! Are you seriously throwing us out right before the Sweepers come out?!",
			true),
		npc("Evaluador de Hana", "Hana Examiner",
			"Las instalaciones de la Asociación no son un refugio público. Si no pueden sobrevivir a una noche en los Backstreets, su licencia no vale nada. Fuera.",
			"Association facilities are not public shelters. If you cannot survive a single night in the Backstreets, your license is worthless. Out."),
		kali(KALI_ANNOYED,
			"...Basuras. Algún día me voy a acordar de esto. Ahora no queda otra que correr antes de que den las 3:13.",
			"...Scum. I'm going to remember this someday. Right now, I have no choice but to run before 3:13 hits.",
			true),
	])

	# Black, armored door closing, distant 3:13 siren
	tick_interval = 0.0
	var out = create_tween().set_parallel(true)
	out.tween_property(fade, "modulate:a", 1.0, 0.6)
	out.tween_property(location_label, "modulate:a", 0.0, 0.6)
	out.tween_property(clock_label, "modulate:a", 0.0, 0.6)
	out.tween_property(murmur_player, "volume_db", -60.0, 0.6)
	await out.finished
	play_sfx(DOOR, -2.0)
	await get_tree().create_timer(1.4).timeout
	create_tween().tween_property(rain_player, "volume_db", -8.0, 1.0)    # now she's outside
	siren_player.volume_db = -10.0
	siren_player.play()
	await get_tree().create_timer(2.0).timeout

	# Mission 1 isn't made yet: end of the demo
	end_label.text = "MISIÓN 1 — PRÓXIMAMENTE\n\nGracias por jugar la demo" if spanish() \
		else "MISSION 1 — COMING SOON\n\nThanks for playing the demo"
	var card = create_tween()
	card.tween_property(end_label, "modulate:a", 1.0, 1.0)
	card.tween_interval(3.0)
	card.tween_property(end_label, "modulate:a", 0.0, 1.0)
	card.parallel().tween_property(rain_player, "volume_db", -60.0, 1.0)
	card.parallel().tween_property(siren_player, "volume_db", -60.0, 1.0)
	await card.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(NEXT_SCENE)


# Plays a counter sound for a few seconds and fades it out (the files are long)
func play_office(stream: AudioStream, volume_db: float, seconds: float) -> void:
	office_player.stream = stream
	office_player.volume_db = volume_db
	office_player.pitch_scale = randf_range(0.95, 1.05)
	office_player.play(randf_range(0.0, max(stream.get_length() - seconds - 0.5, 0.0)))
	var tween = create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(office_player, "volume_db", -60.0, 0.4)
	tween.tween_callback(office_player.stop)


# Loudspeaker announcement: beep when the voice starts and when it stops
func announce(lines: Array) -> void:
	play_sfx(SPEAKER_BEEP, -6.0)
	await get_tree().create_timer(0.45).timeout
	await say(lines)
	play_sfx(SPEAKER_BEEP, -6.0)
	await get_tree().create_timer(0.5).timeout


func say(lines: Array) -> void:
	await DialogueBox.play(get_tree(), lines)
	get_tree().paused = false


func play_sfx(stream: AudioStream, volume_db: float) -> void:
	sfx_player.stream = stream
	sfx_player.volume_db = volume_db
	sfx_player.play()


# The loudspeaker voice has no face: Kali stays on screen, darkened, while it talks
func speaker_line(text_es: String, text_en: String) -> Dictionary:
	return {"speaker": "Altavoz" if spanish() else "Loudspeaker", "title_es": "Asociación Hana", "title_en": "Hana Association",
		"side": "left", "es": text_es, "en": text_en}


# The Hana examiner talks from the left; Kali stays on the right, darkened, while he talks
func npc(name_es: String, name_en: String, text_es: String, text_en: String) -> Dictionary:
	return {"speaker": name_es if spanish() else name_en, "title_es": "Asociación Hana", "title_en": "Hana Association",
		"portrait": CLERK, "portrait_scale": CLERK_SCALE, "side": "left", "es": text_es, "en": text_en}


func kali(portrait: String, text_es: String, text_en: String, licensed: bool = false) -> Dictionary:
	return {"speaker": "Kali",
		"title_es": "Fixer de Grado 9" if licensed else "Aspirante a Fixer",
		"title_en": "Grade 9 Fixer" if licensed else "Fixer applicant",
		"portrait": portrait, "side": "right", "es": text_es, "en": text_en}
