class_name GameSettings
extends RefCounted

# All the player's options in one place: loaded once, applied to the game and saved to
# user://settings.cfg. Everything is static, so any script can read GameSettings.screen_shake
# without needing an autoload.

const SAVE_PATH = "user://settings.cfg"

# Actions the player can remap (in the order they show up in the controls tab)
const REMAPPABLE_ACTIONS = [
	"move_left", "move_right", "move_up", "move_down",
	"jump", "attack", "block", "dash", "focus_spirit", "onrush",
	"manifest_ego", "ego_vertical", "ego_horizontal", "interact", "pause",
]
const MOVE_ACTIONS = ["move_left", "move_right", "move_up", "move_down"]

enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }
const RESOLUTIONS = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS_LIMITS = [30, 60, 120, 144, 0]   # 0 = no limit

# --- Screen ---
static var window_mode: int = WindowMode.WINDOWED
static var resolution_index: int = 0
static var vsync: bool = true
static var fps_limit_index: int = 1
static var show_fps: bool = false
# --- Audio (0.0 to 1.0) ---
static var master_volume: float = 1.0
static var music_volume: float = 0.8
static var sfx_volume: float = 0.8
# --- Gameplay / accessibility ---
static var screen_shake: float = 1.0       # 0 = off, 1 = normal
static var screen_flashes: bool = true
static var damage_numbers: bool = true
static var text_speed: float = 1.0         # for the dialogue scenes
# --- Controls ---
static var stick_deadzone: float = 0.2
static var vibration: bool = true
# --- Language ---
static var language: String = "es"

static var is_loaded: bool = false
static var fps_overlay: CanvasLayer = null


# Call this from anywhere before using the settings (the menu and Gebura both do)
static func ensure_loaded(tree: SceneTree) -> void:
	if is_loaded:
		return
	is_loaded = true
	setup_translations()
	setup_audio_buses()
	load_settings()
	apply_all(tree)


# ---------- Save / load ----------

static func save_settings() -> void:
	var config = ConfigFile.new()
	config.set_value("screen", "window_mode", window_mode)
	config.set_value("screen", "resolution_index", resolution_index)
	config.set_value("screen", "vsync", vsync)
	config.set_value("screen", "fps_limit_index", fps_limit_index)
	config.set_value("screen", "show_fps", show_fps)
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("gameplay", "screen_shake", screen_shake)
	config.set_value("gameplay", "screen_flashes", screen_flashes)
	config.set_value("gameplay", "damage_numbers", damage_numbers)
	config.set_value("gameplay", "text_speed", text_speed)
	config.set_value("controls", "stick_deadzone", stick_deadzone)
	config.set_value("controls", "vibration", vibration)
	config.set_value("language", "language", language)
	# Key bindings: every action as a list of short texts ("key:65", "joybutton:0"...)
	for action in REMAPPABLE_ACTIONS:
		var saved = []
		for event in InputMap.action_get_events(action):
			var text = event_to_save_text(event)
			if text != "":
				saved.append(text)
		config.set_value("bindings", action, saved)
	config.save(SAVE_PATH)


static func load_settings() -> void:
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		language = "es" if OS.get_locale_language() == "es" else "en"
		return
	window_mode = config.get_value("screen", "window_mode", window_mode)
	resolution_index = config.get_value("screen", "resolution_index", resolution_index)
	vsync = config.get_value("screen", "vsync", vsync)
	fps_limit_index = config.get_value("screen", "fps_limit_index", fps_limit_index)
	show_fps = config.get_value("screen", "show_fps", show_fps)
	master_volume = config.get_value("audio", "master", master_volume)
	music_volume = config.get_value("audio", "music", music_volume)
	sfx_volume = config.get_value("audio", "sfx", sfx_volume)
	screen_shake = config.get_value("gameplay", "screen_shake", screen_shake)
	screen_flashes = config.get_value("gameplay", "screen_flashes", screen_flashes)
	damage_numbers = config.get_value("gameplay", "damage_numbers", damage_numbers)
	text_speed = config.get_value("gameplay", "text_speed", text_speed)
	stick_deadzone = config.get_value("controls", "stick_deadzone", stick_deadzone)
	vibration = config.get_value("controls", "vibration", vibration)
	language = config.get_value("language", "language", language)
	if config.has_section("bindings"):
		for action in REMAPPABLE_ACTIONS:
			if not config.has_section_key("bindings", action) or not InputMap.has_action(action):
				continue
			var events = []
			for text in config.get_value("bindings", action):
				var event = event_from_save_text(text)
				if event:
					events.append(event)
			if events.size() > 0:
				InputMap.action_erase_events(action)
				for event in events:
					InputMap.action_add_event(action, event)


# ---------- Applying ----------

static func apply_all(tree: SceneTree) -> void:
	apply_screen()
	apply_audio()
	apply_deadzone()
	apply_language()
	apply_fps_overlay(tree)


static func apply_screen() -> void:
	match window_mode:
		WindowMode.FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		WindowMode.BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var size = RESOLUTIONS[clamp(resolution_index, 0, RESOLUTIONS.size() - 1)]
			DisplayServer.window_set_size(size)
			# Keep the window centered on the screen
			var screen = DisplayServer.window_get_current_screen()
			var screen_rect = DisplayServer.screen_get_usable_rect(screen)
			DisplayServer.window_set_position(screen_rect.position + (screen_rect.size - size) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS_LIMITS[clamp(fps_limit_index, 0, FPS_LIMITS.size() - 1)]


static func setup_audio_buses() -> void:
	# The project only has "Master": add Music and SFX so the sliders already work when sounds arrive
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")


static func apply_audio() -> void:
	set_bus_volume("Master", master_volume)
	set_bus_volume("Music", music_volume)
	set_bus_volume("SFX", sfx_volume)


static func set_bus_volume(bus_name: String, volume: float) -> void:
	var index = AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(max(volume, 0.001)))


static func apply_deadzone() -> void:
	for action in MOVE_ACTIONS:
		if InputMap.has_action(action):
			InputMap.action_set_deadzone(action, stick_deadzone)


static func apply_language() -> void:
	TranslationServer.set_locale(language)


static func apply_fps_overlay(tree: SceneTree) -> void:
	if tree == null:
		return
	if show_fps and fps_overlay == null:
		# Lives on the root, so it stays when the scene changes
		fps_overlay = CanvasLayer.new()
		fps_overlay.layer = 100
		var label = Label.new()
		label.position = Vector2(4, 348)      # bottom left, out of the way of the HUD and the labels
		label.add_theme_font_size_override("font_size", 8)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		label.add_theme_constant_override("outline_size", 3)
		fps_overlay.add_child(label)
		var timer = Timer.new()
		timer.wait_time = 0.25
		timer.autostart = true
		timer.timeout.connect(func(): label.text = "FPS: %d" % Engine.get_frames_per_second())
		fps_overlay.add_child(timer)
		tree.root.add_child.call_deferred(fps_overlay)
	elif not show_fps and fps_overlay != null:
		fps_overlay.queue_free()
		fps_overlay = null


static func reset_controls() -> void:
	InputMap.load_from_project_settings()
	apply_deadzone()


# ---------- Bindings as text ----------

static func event_to_save_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var code = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		return "key:%d" % code
	if event is InputEventMouseButton:
		return "mouse:%d" % event.button_index
	if event is InputEventJoypadButton:
		return "joybutton:%d" % event.button_index
	if event is InputEventJoypadMotion:
		return "joyaxis:%d:%d" % [event.axis, 1 if event.axis_value > 0 else -1]
	return ""


static func event_from_save_text(text: String) -> InputEvent:
	var parts = text.split(":")
	match parts[0]:
		"key":
			var key = InputEventKey.new()
			key.physical_keycode = int(parts[1])
			return key
		"mouse":
			var mouse = InputEventMouseButton.new()
			mouse.button_index = int(parts[1])
			return mouse
		"joybutton":
			var button = InputEventJoypadButton.new()
			button.button_index = int(parts[1])
			return button
		"joyaxis":
			var motion = InputEventJoypadMotion.new()
			motion.axis = int(parts[1])
			motion.axis_value = float(parts[2])
			return motion
	return null


static func is_keyboard_event(event: InputEvent) -> bool:
	return event is InputEventKey or event is InputEventMouseButton


static func is_controller_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


# Name shown in the controls tab (and usable anywhere else)
static func event_to_display_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var code = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		return OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT: return TranslationServer.translate("KEY_MOUSE_LEFT")
			MOUSE_BUTTON_RIGHT: return TranslationServer.translate("KEY_MOUSE_RIGHT")
			MOUSE_BUTTON_MIDDLE: return TranslationServer.translate("KEY_MOUSE_MIDDLE")
		return "Mouse %d" % event.button_index
	if event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_A: return "A"
			JOY_BUTTON_B: return "B"
			JOY_BUTTON_X: return "X"
			JOY_BUTTON_Y: return "Y"
			JOY_BUTTON_LEFT_SHOULDER: return "LB"
			JOY_BUTTON_RIGHT_SHOULDER: return "RB"
			JOY_BUTTON_LEFT_STICK: return "L3"
			JOY_BUTTON_RIGHT_STICK: return "R3"
			JOY_BUTTON_START: return "Start"
			JOY_BUTTON_BACK: return "Select"
			JOY_BUTTON_DPAD_UP: return "D-Pad Up"
			JOY_BUTTON_DPAD_DOWN: return "D-Pad Down"
			JOY_BUTTON_DPAD_LEFT: return "D-Pad Left"
			JOY_BUTTON_DPAD_RIGHT: return "D-Pad Right"
		return "Button %d" % event.button_index
	if event is InputEventJoypadMotion:
		var positive = event.axis_value > 0
		match event.axis:
			JOY_AXIS_LEFT_X: return "LS Right" if positive else "LS Left"
			JOY_AXIS_LEFT_Y: return "LS Down" if positive else "LS Up"
			JOY_AXIS_RIGHT_X: return "RS Right" if positive else "RS Left"
			JOY_AXIS_RIGHT_Y: return "RS Down" if positive else "RS Up"
			JOY_AXIS_TRIGGER_LEFT: return "LT"
			JOY_AXIS_TRIGGER_RIGHT: return "RT"
		return "Axis %d" % event.axis
	return "-"


# ---------- Translations (Spanish / English) ----------

const TEXTS = {
	# Main menu
	"MENU_START": ["Empezar", "Start"],
	"MENU_SETTINGS": ["Configuración", "Settings"],
	"MENU_LANGUAGE": ["Idioma: Español", "Language: English"],
	"MENU_QUIT": ["Salir", "Quit"],
	"MENU_CREDITS": ["Créditos", "Credits"],
	# Credits
	"CREDITS_GAME": ["Juego hecho por", "Game by"],
	"CREDITS_BASED_ON": ["Basado en", "Based on"],
	"CREDITS_FANGAME_NOTE": ["Fangame no oficial y gratuito. Los personajes y el universo pertenecen a Project Moon.", "Free, unofficial fangame. The characters and setting belong to Project Moon."],
	"CREDITS_ART": ["Arte", "Art"],
	"CREDITS_ART_GEBURA": ["Sprites y retratos de Gebura: Library of Ruina, Project Moon", "Gebura's sprites and portraits: Library of Ruina, Project Moon"],
	"CREDITS_ART_STAGGER": ["Ícono de Stagger: Limbus Company, Project Moon", "Stagger icon: Limbus Company, Project Moon"],
	"CREDITS_ART_HANA_HALL": ["Sala de entrenamiento de la Hana (fondo del tutorial): Valentin Reyes, generada con IA (Gemini), inspirada en la Training Room de Mortal Kombat", "Hana training room (tutorial background): Valentin Reyes, AI-generated (Gemini), inspired by Mortal Kombat's Training Room"],
	"CREDITS_ART_DUMMY": ["Muñeco de entrenamiento: Valentin Reyes, generado con IA (Gemini)", "Training dummy: Valentin Reyes, AI-generated (Gemini)"],
	"CREDITS_ART_KALI": ["Retrato de Kali como Fixer: Valentin Reyes, basado en el diseño de Library of Ruina (Project Moon)", "Kali's Fixer portrait: Valentin Reyes, based on the Library of Ruina design (Project Moon)"],
	"CREDITS_ART_MENU": ["Arte del menú principal: Valentin Reyes, con Gebura y Mimicry de Library of Ruina (Project Moon)", "Main menu art: Valentin Reyes, featuring Gebura and Mimicry from Library of Ruina (Project Moon)"],
	"CREDITS_FONT_CINZEL": ["Fuente Cinzel - Natanael Gama (SIL Open Font License)", "Cinzel font - Natanael Gama (SIL Open Font License)"],
	"CREDITS_ART_CLERK": ["Evaluador de la Asociación Hana: Valentin Reyes", "Hana Association examiner: Valentin Reyes"],
	"CREDITS_ART_STREETS": ["Calles de la Misión 1: Valentin Reyes", "Mission 1 streets: Valentin Reyes"],
	"CREDITS_ART_CRATES": ["Cajas de madera: Valentin Reyes", "Wooden crates: Valentin Reyes"],
	"CREDITS_ART_VAGRANT": ["Ratas callejeras: Valentin Reyes", "Back Alley Rats: Valentin Reyes"],
	"CREDITS_ART_SWEEPER": ["Sweepers (Barrenderos): Valentin Reyes", "Sweepers: Valentin Reyes"],
	"CREDITS_ART_AHN": ["Moneda de Ahn: Valentin Reyes", "Ahn coin: Valentin Reyes"],
	"CREDITS_ART_FUEL_TANK": ["Regalo E.G.O. Tanque de combustible: arte de Limbus Company (Project Moon), obtenido de Dante's Planner (dante-planner.com)", "Fuel Tank E.G.O. Gift: Limbus Company art (Project Moon), taken from Dante's Planner (dante-planner.com)"],
	"CREDITS_MUSIC": ["Música", "Music"],
	"CREDITS_SFX": ["Efectos de sonido", "Sound effects"],
	"CREDITS_SFX_RAIN": ["Lluvia y pasos bajo la lluvia", "Rain and footsteps in the rain"],
	"CREDITS_ENGINE": ["Hecho con", "Made with"],
	"CREDITS_GODOT_LICENSE": ["Godot Engine se distribuye bajo la licencia MIT:", "Godot Engine is distributed under the MIT license:"],
	"MENU_SUBTITLE": ["Un fangame de Project Moon", "A Project Moon fangame"],
	"MENU_HINT": ["Fangame no oficial. Library of Ruina © Project Moon", "Unofficial fangame. Library of Ruina © Project Moon"],
	# In-game texts: the Spanish text itself is the key (labels translate it on their own)
	"¡FOCUS POTENCIADO!": ["¡FOCUS POTENCIADO!", "EMPOWERED FOCUS!"],
	"¡AURA POTENCIADA!": ["¡AURA POTENCIADA!", "EMPOWERED AURA!"],
	"¡CLASH GANADO!": ["¡CLASH GANADO!", "CLASH WON!"],
	"¡GUARDIA ROTA!": ["¡GUARDIA ROTA!", "GUARD BROKEN!"],
	"¡PARRY PERFECTO!": ["¡PARRY PERFECTO!", "PERFECT PARRY!"],
	"¡Vida y Stagger restaurados!": ["¡Vida y Stagger restaurados!", "HP and Stagger restored!"],
	"¡Esquivado!": ["¡Esquivado!", "Dodged!"],
	"¡ROTO!": ["¡ROTO!", "BROKEN!"],
	"INMUNE": ["INMUNE", "IMMUNE"],
	"¡Horda derrotada!": ["¡Horda derrotada!", "Horde defeated!"],
	"¡Caíste! La pelea vuelve a empezar": ["¡Caíste! La pelea vuelve a empezar", "You fell! The fight starts over"],
	"Vida": ["Vida", "HP"],
	"Emoción": ["Emoción", "Emotion"],
	"Dash at.": ["Dash at.", "Dash atk."],
	"¡STAGGER!": ["¡STAGGER!", "STAGGERED!"],
	"¡STAGGER! (vida insuficiente para escapar)": ["¡STAGGER! (vida insuficiente para escapar)", "STAGGERED! (not enough HP to escape)"],
	"¡Lista! (R)": ["¡Lista! (R)", "Ready! (R)"],
	"¡Nueva habilidad: %s!": ["¡Nueva habilidad: %s!", "New ability: %s!"],
	"¡Nueva habilidad!": ["¡Nueva habilidad!", "New ability!"],
	"Golpes: %d\nDaño: %d\nStagger: %d/%d": ["Golpes: %d\nDaño: %d\nStagger: %d/%d", "Hits: %d\nDamage: %d\nStagger: %d/%d"],
	"\nSolo le hace daño: %s": ["\nSolo le hace daño: %s", "\nOnly hurt by: %s"],
	"\nVulnerable x2: %ds": ["\nVulnerable x2: %ds", "\nVulnerable x2: %ds"],
	"¡STAGGER! Dash: escapar (-%d vida)": ["¡STAGGER! Dash: escapar (-%d vida)", "STAGGERED! Dash: escape (-%d HP)"],
	"%d/%d  ¡Vulnerable x2: %ds!": ["%d/%d  ¡Vulnerable x2: %ds!", "%d/%d  Vulnerable x2: %ds!"],
	"(recargando: %.1fs)": ["(recargando: %.1fs)", "(recharging: %.1fs)"],
	"%s (%s): listo": ["%s (%s): listo", "%s (%s): ready"],
	" (potenciado)": [" (potenciado)", " (empowered)"],
	"%s (Q): activo %.1fs%s": ["%s (Q): activo %.1fs%s", "%s (Q): active %.1fs%s"],
	"Ataque básico": ["Ataque básico", "Basic Attack"],
	"Ataque aéreo": ["Ataque aéreo", "Air Attack"],
	"Ataque dash": ["Ataque dash", "Dash Attack"],
	"Picada": ["Picada", "Dive"],
	"Aura resistente": ["Aura resistente", "Resilient Aura"],
	"Ataque embestida": ["Ataque embestida", "Charge Attack"],
	"Golpe": ["Golpe", "Strike"],
	"Golpe rompeguardia": ["Golpe rompeguardia", "Guard-breaking strike"],
	"Ataque": ["Ataque", "Attack"],
	"Salto": ["Salto", "Jump"],
	"Ataque hacia arriba": ["Ataque hacia arriba", "Up Attack"],
	"Bloqueo": ["Bloqueo", "Block"],
	"Escape de Stagger": ["Escape de Stagger", "Stagger Escape"],
	# Items
	"ITEM_OBTAINED": ["¡Has obtenido un nuevo ítem!", "You got a new item!"],
	"ITEM_CONTINUE": ["Presioná cualquier botón para continuar", "Press any button to continue"],
	# Intro cutscene
	"INTRO_LOCATION": ["Backstreets - Sede de la Asociación Hana", "Backstreets - Hana Association Branch"],
	"INTRO_MUSIC_CREDIT": ["Música: Backstreets - Limbus Company, Project Moon", "Music: Backstreets - Limbus Company, Project Moon"],
	# Dialogue
	"DIALOGUE_SKIP": ["Esc: saltar", "Esc: skip"],
	# Pause menu and map
	"PAUSE_TITLE": ["PAUSA", "PAUSED"],
	"PAUSE_RESUME": ["Continuar", "Resume"],
	"PAUSE_MAIN_MENU": ["Volver al menú", "Main menu"],
	"MAP_TITLE": ["Mapa", "Map"],
	"MAP_HELP": ["Izquierda / derecha o arrastrar: mover el mapa   Arriba / abajo o rueda: zoom", "Left / right or drag: move the map   Up / down or wheel: zoom"],
	# Settings
	"SETTINGS_TITLE": ["Configuración", "Settings"],
	"TAB_SCREEN": ["Pantalla", "Screen"],
	"TAB_AUDIO": ["Audio", "Audio"],
	"TAB_CONTROLS": ["Controles", "Controls"],
	"TAB_GAMEPLAY": ["Juego", "Gameplay"],
	"BACK": ["Volver", "Back"],
	"ON": ["Sí", "On"],
	"OFF": ["No", "Off"],
	"WINDOW_MODE": ["Modo de pantalla", "Display mode"],
	"WINDOWED": ["Ventana", "Windowed"],
	"BORDERLESS": ["Pantalla completa (sin bordes)", "Fullscreen (borderless)"],
	"FULLSCREEN": ["Pantalla completa (exclusiva)", "Fullscreen (exclusive)"],
	"RESOLUTION": ["Resolución de la ventana", "Window resolution"],
	"VSYNC": ["Sincronización vertical (VSync)", "Vertical sync (VSync)"],
	"FPS_LIMIT": ["Límite de FPS", "FPS limit"],
	"NO_LIMIT": ["Sin límite", "Unlimited"],
	"SHOW_FPS": ["Mostrar FPS", "Show FPS"],
	"MASTER_VOLUME": ["Volumen general", "Master volume"],
	"MUSIC_VOLUME": ["Música", "Music"],
	"SFX_VOLUME": ["Efectos", "Sound effects"],
	"SCREEN_SHAKE": ["Sacudón de pantalla", "Screen shake"],
	"SCREEN_FLASHES": ["Destellos de pantalla", "Screen flashes"],
	"DAMAGE_NUMBERS": ["Números de daño", "Damage numbers"],
	"TEXT_SPEED": ["Velocidad del texto", "Text speed"],
	"STICK_DEADZONE": ["Zona muerta del stick", "Stick dead zone"],
	"VIBRATION": ["Vibración del mando", "Controller vibration"],
	"CONTROLS_HELP": ["Hacé clic en un botón y apretá la tecla nueva (Esc cancela)", "Click a button and press the new key (Esc cancels)"],
	"COLUMN_ACTION": ["Acción", "Action"],
	"COLUMN_KEYBOARD_1": ["Teclado 1", "Keyboard 1"],
	"COLUMN_KEYBOARD_2": ["Teclado 2", "Keyboard 2"],
	"COLUMN_CONTROLLER": ["Mando", "Controller"],
	"PRESS_KEY": ["Apretá una tecla...", "Press a key..."],
	"PRESS_BUTTON": ["Apretá un botón...", "Press a button..."],
	"RESET_CONTROLS": ["Restaurar controles", "Reset controls"],
	"KEY_MOUSE_LEFT": ["Clic izq.", "Left click"],
	"KEY_MOUSE_RIGHT": ["Clic der.", "Right click"],
	"KEY_MOUSE_MIDDLE": ["Clic medio", "Middle click"],
	# Action names
	"ACTION_move_left": ["Izquierda", "Left"],
	"ACTION_move_right": ["Derecha", "Right"],
	"ACTION_move_up": ["Arriba", "Up"],
	"ACTION_move_down": ["Abajo / bajar", "Down / drop"],
	"ACTION_jump": ["Saltar", "Jump"],
	"ACTION_attack": ["Atacar", "Attack"],
	"ACTION_block": ["Bloquear / parry", "Block / parry"],
	"ACTION_dash": ["Dash", "Dash"],
	"ACTION_focus_spirit": ["Aura", "Aura"],
	"ACTION_onrush": ["Embestida", "Onrush"],
	"ACTION_manifest_ego": ["E.G.O.", "E.G.O."],
	"ACTION_ego_vertical": ["Greater Split: Vertical", "Greater Split: Vertical"],
	"ACTION_ego_horizontal": ["Greater Split: Horizontal", "Greater Split: Horizontal"],
	"ACTION_interact": ["Interactuar", "Interact"],
	"ACTION_pause": ["Pausa", "Pause"],
}


static func setup_translations() -> void:
	var spanish = Translation.new()
	spanish.locale = "es"
	var english = Translation.new()
	english.locale = "en"
	for key in TEXTS:
		spanish.add_message(key, TEXTS[key][0])
		english.add_message(key, TEXTS[key][1])
	TranslationServer.add_translation(spanish)
	TranslationServer.add_translation(english)
