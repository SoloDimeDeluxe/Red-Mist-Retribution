extends Control

# Credits screen (opened from the main menu). Scrolls with the mouse wheel,
# up / down or the stick. Add new entries to SECTIONS.

signal closed

const RED = Color(0.9, 0.16, 0.12)

# [title key, [lines...]]. Lines starting with "KEY_" are translated, the rest are shown as they are.
const SECTIONS = [
	["CREDITS_GAME", ["Valentin Reyes (SoloDimeDeluxe)"]],
	["CREDITS_BASED_ON", ["Library of Ruina / Limbus Company - Project Moon", "CREDITS_FANGAME_NOTE"]],
	["CREDITS_ART", ["CREDITS_ART_GEBURA", "CREDITS_ART_STAGGER", "CREDITS_ART_HANA_HALL", "CREDITS_ART_DUMMY", "CREDITS_ART_KALI", "CREDITS_ART_MENU", "CREDITS_ART_CLERK", "CREDITS_ART_SWEEPER", "CREDITS_ART_VAGRANT", "CREDITS_ART_CRATES", "CREDITS_ART_STREETS", "CREDITS_ART_FUEL_TANK", "CREDITS_ART_AHN"]],
	["CREDITS_MUSIC", ["\"Town - Urban Knights\" - Mandraw (Lobotomy Corporation OST, Project Moon)", "\"Backstreets\" - Limbus Company OST, Project Moon", "\"Intervallo V-2 Boss Battle Theme 1\" - Limbus Company OST, Project Moon", "\"Little Apprentice\" - Tim Beek"]],
	["CREDITS_SFX", ["CREDITS_SFX_RAIN", "\"swipes and whooshes tshirt fast and short swings\" - Soundholder (freesound.org, CC BY 3.0)", "\"Bloody Blade 2\" - Kreastricon62 (freesound.org, CC0)", "\"Swords Clash - High Quality #3\" - Christopherderp (freesound.org, CC0)", "\"Silverware sword hits and ringouts\" - Artninja (freesound.org)", "\"Dice Roll Single Die\" - miaopolus (freesound.org, CC BY-NC 4.0)", "\"SwordClash\" - amaiguri (freesound.org)", "\"Staggered\" - Limbus Company SFX, Project Moon", "\"Whoosh Short 5\" - Mellau (freesound.org, CC BY-NC 4.0)", "\"Warm Success Notification\" - zenosounds (freesound.org, CC BY 4.0)", "\"Sci-Fi Confirmation Chime - Prismatic HUD\" - oddwaveaudio (freesound.org, CC0)", "\"UI Confirm Positive Chime V03\" - zenosounds (freesound.org, CC BY 4.0)", "\"CASHIER-REGISTER-KEYBOARD-BEEP-CALC\" - newagesoup (freesound.org, CC0)", "\"hint\" - dland (freesound.org, CC0)", "\"Pokey Button Press\" - adhdreaming (freesound.org)", "\"knife sharpen 03\" - Anthousai (freesound.org, CC0)", "\"Custom_yasmoasa_koyama_heaven_feel_heavy_sword_hit\" - Artninja (freesound.org, CC BY 4.0) + magnuswaker, Logicogonist", "\"whip\" - morgantj (freesound.org, CC BY 4.0)", "\"WhipStick 21\" - Department64 (freesound.org, CC BY 4.0)", "\"Metal Bullet Ricochets\" - mikiko850 (freesound.org, CC BY 4.0)", "\"AmbLm Ext Day Applause People Crowd Walla\" - ludwigmueller (freesound.org, CC0)", "\"Keyboard typing 1 sentence\" - luutoo (freesound.org, CC BY 3.0)", "\"Printing page (SoundAction 258)\" - alexarje (freesound.org, CC BY 4.0)", "\"Sigh2\" - topschool (freesound.org, CC0)", "\"Walkie Talkie Beep\" - SoundBiterSFX (freesound.org, CC0)", "\"Alert signal\" - paulnorthyorks (freesound.org, CC BY 4.0)", "\"Sci-Fi Whoosh.wav\" - sonicboom_sfx (freesound.org, CC BY 3.0)", "\"Single Iron hit hard\" - Mrthenoronha (freesound.org, CC BY-NC 4.0)", "\"HUH 003\" - frenkfurth (freesound.org, CC0)", "\"ladderclimb3.wav\" - freesound.org/s/478053 (CC0)", "\"Coin_C_07.wav\" - cabled_mess (freesound.org, CC0)", "\"dying female\" - AmeAngelofSin (freesound.org, CC BY 4.0)", "\"Fall debris (crash)\" - xkeril (freesound.org, CC0)", "\"Stampede\" - bevibeldesign (freesound.org, CC0)", "\"hotel_room_door_opening.wav\" - joedeshon (freesound.org, CC BY 4.0)", "\"Body Hit On Metal Fence 1\" / \"2\" - Gammelsmurfen778 (freesound.org, CC0)"]],
	["CREDITS_ENGINE", ["Godot Engine - godotengine.org", "CREDITS_GODOT_LICENSE", "CREDITS_FONT_CINZEL"]],
]

var scroll: ScrollContainer
var back_button: Button


func _ready() -> void:
	# Explicit size: with only anchors it could end up 0x0 and the dark background wouldn't cover anything
	position = Vector2.ZERO
	size = Vector2(640, 360)

	var shade = ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.02, 1.0)    # fully opaque: nothing from the menu shows through
	shade.position = Vector2.ZERO
	shade.size = Vector2(640, 360)
	add_child(shade)

	var title = Label.new()
	title.text = "MENU_CREDITS"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", RED)
	title.position = Vector2(24, 10)
	add_child(title)

	scroll = ScrollContainer.new()
	scroll.position = Vector2(24, 40)
	scroll.size = Vector2(592, 282)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	scroll.add_child(box)

	for section in SECTIONS:
		var heading = Label.new()
		heading.text = section[0]
		heading.add_theme_font_size_override("font_size", 11)
		heading.add_theme_color_override("font_color", Color(0.95, 0.4, 0.35))
		box.add_child(heading)
		for line in section[1]:
			var label = Label.new()
			label.text = line
			# Names and titles stay exactly as written; only the KEY lines get translated
			if not line.begins_with("CREDITS_"):
				label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size = Vector2(570, 0)
			label.add_theme_font_size_override("font_size", 10)
			label.add_theme_color_override("font_color", Color(0.9, 0.86, 0.84))
			box.add_child(label)
		var gap = Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		box.add_child(gap)

	# Godot's license text: the MIT license asks for it to be included with the game
	var license = Label.new()
	license.text = Engine.get_license_text()
	license.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	license.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	license.custom_minimum_size = Vector2(570, 0)
	license.add_theme_font_size_override("font_size", 7)
	license.add_theme_color_override("font_color", Color(0.6, 0.56, 0.55))
	box.add_child(license)

	back_button = Button.new()
	back_button.text = "BACK"
	back_button.add_theme_font_size_override("font_size", 12)
	back_button.position = Vector2(24, 330)
	back_button.custom_minimum_size = Vector2(90, 22)
	back_button.pressed.connect(func(): closed.emit())
	add_child(back_button)
	UiSounds.attach(self)
	UiSounds.focus_quietly.call_deferred(back_button)


func _process(delta: float) -> void:
	# Scroll with up / down (keys or stick)
	var direction = Input.get_axis("move_up", "move_down")
	if direction != 0:
		scroll.scroll_vertical += int(direction * 220.0 * delta)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
