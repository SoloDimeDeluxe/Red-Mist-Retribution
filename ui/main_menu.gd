extends Control

# Title screen: Start (goes to the tutorial), Settings, Language and Quit.
# Everything is built in code, like the HUD.

const FIRST_LEVEL = "res://levels/tutorial.tscn"
const GEBURA_SPRITE = "res://assets/sprites/gebura/mimicry/gebura_mimicry_idle.png"
const RED = Color(0.9, 0.16, 0.12)
# Music: "Town - Urban Knights" by Mandraw (Lobotomy Corporation OST - Project Moon)
const MENU_MUSIC = preload("res://assets/audio/music/town_urban_knights_lobcorp.ogg")
const MUSIC_VOLUME_DB = -8.0

var music_player: AudioStreamPlayer

var menu_box: VBoxContainer
var start_button: Button
var settings_button: Button
var language_button: Button
var credits_button: Button
var credits_menu: Control = null
var settings_menu: Control = null
var is_leaving: bool = false


func _ready() -> void:
	GameSettings.ensure_loaded(get_tree())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	build_background()
	build_title()
	build_buttons()
	build_footer()
	UiSounds.attach(self)
	UiSounds.focus_quietly(start_button)
	start_music()

	# Fade in from black
	var fade = make_fade(1.0)
	fade.create_tween().tween_property(fade, "modulate:a", 0.0, 0.6)


# ---------- Background ----------

func build_background() -> void:
	# Dark gradient, almost black at the top and a deep red at the bottom
	var gradient = Gradient.new()
	gradient.set_color(0, Color(0.05, 0.03, 0.03))
	gradient.set_color(1, Color(0.22, 0.03, 0.03))
	var gradient_texture = GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(0, 1)
	var background = TextureRect.new()
	background.texture = gradient_texture
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	# Red glow behind Gebura
	var glow_gradient = Gradient.new()
	glow_gradient.set_color(0, Color(0.85, 0.1, 0.06, 0.55))
	glow_gradient.set_color(1, Color(0.85, 0.1, 0.06, 0.0))
	var glow_texture = GradientTexture2D.new()
	glow_texture.gradient = glow_gradient
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(1.0, 0.5)
	glow_texture.width = 256
	glow_texture.height = 256
	var glow = TextureRect.new()
	glow.texture = glow_texture
	glow.position = Vector2(300, 20)
	glow.size = Vector2(360, 360)
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	# Breathe slowly
	var breathe = glow.create_tween().set_loops()
	breathe.tween_property(glow, "modulate:a", 0.6, 2.0)
	breathe.tween_property(glow, "modulate:a", 1.0, 2.0)

	# Gebura on the right
	var texture = load(GEBURA_SPRITE)
	if texture:
		var gebura = TextureRect.new()
		gebura.texture = texture
		gebura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		gebura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gebura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gebura.flip_h = true                      # looking towards the menu
		gebura.size = Vector2(320, 320)
		gebura.position = Vector2(320, 40)
		gebura.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(gebura)

	# Red mist rising from the floor
	var mist = CPUParticles2D.new()
	mist.amount = 60
	mist.lifetime = 5.0
	mist.preprocess = 5.0
	mist.position = Vector2(320, 380)
	mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist.emission_rect_extents = Vector2(340, 10)
	mist.direction = Vector2(0, -1)
	mist.spread = 25.0
	mist.gravity = Vector2(0, 0)
	mist.initial_velocity_min = 10.0
	mist.initial_velocity_max = 30.0
	mist.scale_amount_min = 8.0
	mist.scale_amount_max = 20.0
	var mist_colors = Gradient.new()
	mist_colors.set_color(0, Color(0.8, 0.08, 0.05, 0.0))
	mist_colors.add_point(0.3, Color(0.8, 0.08, 0.05, 0.12))
	mist_colors.set_color(mist_colors.get_point_count() - 1, Color(0.5, 0.02, 0.02, 0.0))
	mist.color_ramp = mist_colors
	var dot = GradientTexture2D.new()
	var dot_gradient = Gradient.new()
	dot_gradient.set_color(0, Color(1, 1, 1, 1))
	dot_gradient.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = dot_gradient
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32
	mist.texture = dot
	add_child(mist)

	# Dark band behind the menu so the text reads well
	var band = ColorRect.new()
	band.color = Color(0, 0, 0, 0.45)
	band.position = Vector2(0, 0)
	band.size = Vector2(270, 360)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)


# ---------- Title ----------

func build_title() -> void:
	var title = Label.new()
	title.text = "RED MIST"
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", RED)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.0))
	title.add_theme_constant_override("outline_size", 8)
	title.position = Vector2(32, 40)
	add_child(title)

	var subtitle = Label.new()
	subtitle.text = "R E T R I B U T I O N"
	subtitle.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.92, 0.85, 0.8))
	subtitle.position = Vector2(36, 92)
	add_child(subtitle)

	var line = ColorRect.new()
	line.color = RED
	line.position = Vector2(36, 114)
	line.size = Vector2(180, 2)
	add_child(line)

	var tagline = Label.new()
	tagline.text = "MENU_SUBTITLE"
	tagline.add_theme_font_size_override("font_size", 9)
	tagline.add_theme_color_override("font_color", Color(0.7, 0.62, 0.6))
	tagline.position = Vector2(36, 120)
	add_child(tagline)


# ---------- Buttons ----------

func build_buttons() -> void:
	menu_box = VBoxContainer.new()
	menu_box.position = Vector2(36, 170)
	menu_box.add_theme_constant_override("separation", 4)
	add_child(menu_box)

	start_button = make_menu_button("MENU_START", start_game)
	settings_button = make_menu_button("MENU_SETTINGS", open_settings)
	language_button = make_menu_button("MENU_LANGUAGE", toggle_language)
	credits_button = make_menu_button("MENU_CREDITS", open_credits)
	make_menu_button("MENU_QUIT", func(): get_tree().quit())


func make_menu_button(text_key: String, on_press: Callable) -> Button:
	var button = Button.new()
	button.text = text_key
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(190, 24)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.85, 0.8, 0.78))
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	button.add_theme_color_override("font_pressed_color", RED)

	# Flat look: nothing normally, a red bar on the left when hovered / selected
	var empty = StyleBoxEmpty.new()
	empty.content_margin_left = 10
	var highlighted = StyleBoxFlat.new()
	highlighted.bg_color = Color(0.6, 0.05, 0.04, 0.35)
	highlighted.border_color = RED
	highlighted.border_width_left = 3
	highlighted.content_margin_left = 10
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", highlighted)
	button.add_theme_stylebox_override("focus", highlighted)
	button.add_theme_stylebox_override("pressed", highlighted)

	# The mouse moves the selection too, so keyboard / controller and mouse never disagree
	button.mouse_entered.connect(button.grab_focus)
	button.pressed.connect(on_press)
	menu_box.add_child(button)
	return button


func build_footer() -> void:
	var hint = Label.new()
	hint.text = "MENU_HINT"
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color(0.55, 0.5, 0.5))
	hint.position = Vector2(36, 340)
	add_child(hint)

	var version = Label.new()
	version.text = "v0.1 demo"
	version.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	version.add_theme_font_size_override("font_size", 8)
	version.add_theme_color_override("font_color", Color(0.55, 0.5, 0.5))
	version.position = Vector2(590, 340)
	add_child(version)


func start_music() -> void:
	# A constant can't be changed, so the loop is set on a variable holding the same stream
	var stream: AudioStream = MENU_MUSIC
	if "loop" in stream:
		stream.loop = true
	music_player = AudioStreamPlayer.new()
	music_player.stream = stream
	music_player.bus = "Music"
	music_player.volume_db = -40.0
	add_child(music_player)
	music_player.play()
	create_tween().tween_property(music_player, "volume_db", MUSIC_VOLUME_DB, 1.5)


func make_fade(alpha: float) -> ColorRect:
	var fade = ColorRect.new()
	fade.color = Color(0, 0, 0)
	fade.modulate.a = alpha
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	return fade


# ---------- Actions ----------

func start_game() -> void:
	if is_leaving:
		return
	is_leaving = true
	var fade = make_fade(0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween = fade.create_tween().set_parallel(true)
	tween.tween_property(fade, "modulate:a", 1.0, 0.5)
	# The music fades out with the picture
	tween.tween_property(music_player, "volume_db", -40.0, 0.5)
	tween.chain()
	tween.tween_callback(func(): get_tree().change_scene_to_file(FIRST_LEVEL))


func open_settings() -> void:
	if settings_menu:
		return
	menu_box.visible = false
	settings_menu = preload("res://ui/settings_menu.gd").new()
	add_child(settings_menu)
	settings_menu.closed.connect(close_settings)


func close_settings() -> void:
	if settings_menu:
		settings_menu.queue_free()
		settings_menu = null
	menu_box.visible = true
	UiSounds.focus_quietly(settings_button)


func open_credits() -> void:
	if credits_menu:
		return
	menu_box.visible = false
	credits_menu = preload("res://ui/credits_menu.gd").new()
	add_child(credits_menu)
	credits_menu.closed.connect(close_credits)


func close_credits() -> void:
	if credits_menu:
		credits_menu.queue_free()
		credits_menu = null
	menu_box.visible = true
	UiSounds.focus_quietly(credits_button)


func toggle_language() -> void:
	GameSettings.language = "en" if GameSettings.language == "es" else "es"
	GameSettings.apply_language()
	GameSettings.save_settings()
	UiSounds.focus_quietly(language_button)
