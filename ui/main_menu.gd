extends Control

# Title screen: Start (goes to the tutorial), Settings, Language, Credits and Quit.
# Main art of Gebura on the right, gothic menu on the left.
# Everything is built in code, like the HUD.

const FIRST_LEVEL = "res://levels/tutorial.tscn"
const BACKGROUND_ART = "res://assets/backgrounds/menu_red_mist.png"
const TITLE_ART = "res://assets/ui/menu_title.png"
const DIAMOND = preload("res://assets/ui/menu_diamond.png")
const DIAMOND_ACTIVE = preload("res://assets/ui/menu_diamond_active.png")
const MENU_FONT_PATH = "res://assets/fonts/Cinzel.ttf"
const RED = Color(0.9, 0.16, 0.12)
const TEXT_IDLE = Color(0.86, 0.82, 0.8)
const TEXT_ACTIVE = Color(0.95, 0.2, 0.16)
# Music: "Town - Urban Knights" by Mandraw (Lobotomy Corporation OST - Project Moon)
const MENU_MUSIC = preload("res://assets/audio/music/town_urban_knights_lobcorp.ogg")
const MUSIC_VOLUME_DB = -8.0

var music_player: AudioStreamPlayer

var menu_box: VBoxContainer
var menu_font: Font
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
	var back = ColorRect.new()
	back.color = Color(0.03, 0.01, 0.01)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)

	# Main art: Gebura with Mimicry, with free space on the left for the menu
	var texture = load(BACKGROUND_ART)
	if texture:
		var art = TextureRect.new()
		art.texture = texture
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size = Vector2(640, 360)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)

	# Darkness from the left so the title and the buttons read well
	var shade_gradient = Gradient.new()
	shade_gradient.set_color(0, Color(0, 0, 0, 0.78))
	shade_gradient.add_point(0.32, Color(0, 0, 0, 0.55))
	shade_gradient.set_color(shade_gradient.get_point_count() - 1, Color(0, 0, 0, 0.0))
	var shade_texture = GradientTexture2D.new()
	shade_texture.gradient = shade_gradient
	shade_texture.fill_from = Vector2(0, 0)
	shade_texture.fill_to = Vector2(1, 0)
	var shade = TextureRect.new()
	shade.texture = shade_texture
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2(0, 0)
	shade.size = Vector2(400, 360)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	# Red mist rising from the floor
	var mist = CPUParticles2D.new()
	mist.amount = 50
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
	mist_colors.add_point(0.3, Color(0.8, 0.08, 0.05, 0.1))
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


# ---------- Title ----------

func build_title() -> void:
	# Serif font for the menu (Cinzel, SIL Open Font License)
	var font_file = load(MENU_FONT_PATH)
	if font_file:
		var variation = FontVariation.new()
		variation.base_font = font_file
		variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
		menu_font = variation

	# Title drawn as an image: worn silver letters over a red brush ring
	var title_texture = load(TITLE_ART)
	if title_texture:
		var title = TextureRect.new()
		title.texture = title_texture
		title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		title.position = Vector2(4, 14)
		title.size = Vector2(280, 120)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(title)
		# The ring breathes slowly, like the mist
		var breathe = title.create_tween().set_loops()
		breathe.tween_property(title, "modulate", Color(1, 0.88, 0.88), 2.2)
		breathe.tween_property(title, "modulate", Color(1, 1, 1), 2.2)

	var tagline = Label.new()
	tagline.text = "MENU_SUBTITLE"
	tagline.add_theme_font_size_override("font_size", 8)
	tagline.add_theme_color_override("font_color", Color(0.7, 0.62, 0.6))
	tagline.position = Vector2(40, 134)
	add_child(tagline)


# ---------- Buttons ----------

func build_buttons() -> void:
	menu_box = VBoxContainer.new()
	menu_box.position = Vector2(34, 180)
	menu_box.add_theme_constant_override("separation", 3)
	add_child(menu_box)

	start_button = make_menu_button("MENU_START", start_game)
	settings_button = make_menu_button("MENU_SETTINGS", open_settings)
	language_button = make_menu_button("MENU_LANGUAGE", toggle_language)
	credits_button = make_menu_button("MENU_CREDITS", open_credits)
	make_menu_button("MENU_QUIT", func(): get_tree().quit())


func make_menu_button(text_key: String, on_press: Callable) -> Button:
	# Each entry: a diamond, the text in capitals and a thin line under it.
	# The selected one turns red and glows (like a gothic game menu).
	var button = Button.new()
	button.custom_minimum_size = Vector2(170, 24)
	var empty = StyleBoxEmpty.new()
	for style_name in ["normal", "hover", "focus", "pressed", "disabled"]:
		button.add_theme_stylebox_override(style_name, empty)

	var diamond = TextureRect.new()
	diamond.texture = DIAMOND
	diamond.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	diamond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	diamond.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	diamond.size = Vector2(14, 14)
	diamond.position = Vector2(0, 4)
	diamond.pivot_offset = Vector2(7, 7)
	diamond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(diamond)

	var label = Label.new()
	label.text = text_key
	label.uppercase = true
	if menu_font:
		label.add_theme_font_override("font", menu_font)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", TEXT_IDLE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 3)
	label.position = Vector2(22, 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)

	# Thin line under the text, fading to the right
	var line_gradient = Gradient.new()
	line_gradient.set_color(0, Color(1, 1, 1, 0.55))
	line_gradient.set_color(1, Color(1, 1, 1, 0.0))
	var line_texture = GradientTexture2D.new()
	line_texture.gradient = line_gradient
	line_texture.width = 64
	line_texture.height = 1
	var line = TextureRect.new()
	line.texture = line_texture
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.position = Vector2(20, 21)
	line.size = Vector2(115, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)

	button.set_meta("diamond", diamond)
	button.set_meta("label", label)
	button.set_meta("line", line)
	button.focus_entered.connect(func(): set_button_active(button, true))
	button.focus_exited.connect(func(): set_button_active(button, false))
	# The mouse moves the selection too, so keyboard / controller and mouse never disagree
	button.mouse_entered.connect(button.grab_focus)
	button.pressed.connect(on_press)
	menu_box.add_child(button)
	return button


func set_button_active(button: Button, active: bool) -> void:
	var diamond: TextureRect = button.get_meta("diamond")
	var label: Label = button.get_meta("label")
	var line: TextureRect = button.get_meta("line")
	diamond.texture = DIAMOND_ACTIVE if active else DIAMOND
	label.add_theme_color_override("font_color", TEXT_ACTIVE if active else TEXT_IDLE)
	line.modulate = Color(1.0, 0.25, 0.2, 1.0) if active else Color(1, 1, 1, 1)
	line.size.y = 2 if active else 1
	# The selected entry slides a little to the right
	var tween = button.create_tween().set_parallel(true)
	tween.tween_property(label, "position:x", 26.0 if active else 22.0, 0.12)
	tween.tween_property(diamond, "scale", Vector2(1.15, 1.15) if active else Vector2.ONE, 0.12)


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
