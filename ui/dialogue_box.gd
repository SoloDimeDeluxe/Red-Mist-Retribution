class_name DialogueBox
extends CanvasLayer

# Visual novel style dialogue (like the story scenes of Library of Ruina).
# The game pauses, the speaker's portrait slides in, and the text types itself out.
#
# How to use it from any script:
#     await DialogueBox.play(get_tree(), lines)
# Each line is a Dictionary:
#     {"speaker": "Kali", "title_es": "...", "title_en": "...",
#      "portrait": "res://assets/portraits/gebura/gebura_tired.png", "side": "right",
#      "es": "Texto en español", "en": "English text"}
# Optional: "portrait_scale": 0.7 to show a portrait smaller (e.g. someone drawn very big).
# Speakers who aren't talking stay on screen but get darker.

signal finished

const BASE_CHARS_PER_SECOND = 40.0
const PORTRAIT_HEIGHT = 560.0        # tall on purpose: shows her from the head to the thighs
const RED = Color(0.9, 0.16, 0.12)

# Sounds: a little beep while the text types, a chime when a new character starts talking.
# Typing: "CASHIER-REGISTER-KEYBOARD-BEEP-CALC" - newagesoup (freesound.org, CC0)
# Speaker: "hint" - dland (freesound.org, CC0)
const TEXT_BLIPS = [
	preload("res://assets/audio/sfx/text_blip_1.ogg"),
	preload("res://assets/audio/sfx/text_blip_2.ogg"),
	preload("res://assets/audio/sfx/text_blip_3.ogg"),
	preload("res://assets/audio/sfx/text_blip_4.ogg"),
]
const SPEAKER_SOUND = preload("res://assets/audio/sfx/dialogue_speaker.ogg")
# Line done (you press to move on, or the dialogue closes): "Pokey Button Press" - adhdreaming (freesound.org)
const LINE_DONE_SOUND = preload("res://assets/audio/sfx/dialogue_next.ogg")
const LINE_DONE_VOLUME_DB = -8.0
const CHARS_PER_BLIP = 3              # one beep every few letters, so it doesn't turn into a buzz
const BLIP_VOLUME_DB = -14.0
const SPEAKER_VOLUME_DB = -8.0

var blip_players: Array = []
var next_blip_player: int = 0
var last_blip_char: int = 0
var last_speaker: String = ""
var speaker_player: AudioStreamPlayer
var line_done_player: AudioStreamPlayer

var lines: Array = []
var line_index: int = -1
var visible_chars: float = 0.0
var is_typing: bool = false
var portraits: Dictionary = {}       # side -> TextureRect
var portrait_paths: Dictionary = {}  # side -> texture path currently shown
var portrait_base_y: Dictionary = {} # side -> resting height of that portrait
var was_paused: bool = false

var root: Control
var name_label: Label
var title_label: Label
var text_label: Label
var next_marker: ColorRect
var blink_time: float = 0.0


static func play(tree: SceneTree, dialogue_lines: Array) -> void:
	var box = DialogueBox.new()
	box.lines = dialogue_lines
	tree.current_scene.add_child(box)
	await box.finished


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("dialogue")
	was_paused = get_tree().paused
	get_tree().paused = true
	build()
	setup_sounds()
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.2)
	next_line()


func build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# Darken the game a bit so the scene reads as a "story moment"
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	# Portrait slots (left and right), behind the text box
	for side in ["left", "right"]:
		var portrait = TextureRect.new()
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.visible = false
		root.add_child(portrait)
		portraits[side] = portrait

	# Text area: a dark band fading up from the bottom
	var gradient = Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0.0))
	gradient.add_point(0.35, Color(0.03, 0.01, 0.01, 0.85))
	gradient.set_color(gradient.get_point_count() - 1, Color(0.03, 0.01, 0.01, 0.95))
	var gradient_texture = GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(0, 1)
	var band = TextureRect.new()
	band.texture = gradient_texture
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.position = Vector2(0, 220)
	band.size = Vector2(640, 140)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)

	# Name plate: the title small and tilted above the name, like in LoR
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 8)
	title_label.add_theme_color_override("font_color", Color(0.8, 0.72, 0.68))
	title_label.position = Vector2(40, 256)
	title_label.rotation_degrees = -4
	root.add_child(title_label)

	name_label = Label.new()
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", Color(1, 1, 1))
	name_label.add_theme_color_override("font_outline_color", Color(0.25, 0.02, 0.02))
	name_label.add_theme_constant_override("outline_size", 5)
	name_label.position = Vector2(38, 264)
	name_label.rotation_degrees = -4
	root.add_child(name_label)

	var underline = ColorRect.new()
	underline.color = RED
	underline.position = Vector2(40, 290)
	underline.size = Vector2(120, 2)
	underline.rotation_degrees = -4
	root.add_child(underline)

	text_label = Label.new()
	text_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.add_theme_font_size_override("font_size", 11)
	text_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.9))
	text_label.position = Vector2(56, 296)
	text_label.size = Vector2(430, 60)
	root.add_child(text_label)

	# Small red diamond that blinks when the line is finished
	next_marker = ColorRect.new()
	next_marker.color = RED
	next_marker.size = Vector2(6, 6)
	next_marker.pivot_offset = Vector2(3, 3)
	next_marker.rotation_degrees = 45
	next_marker.position = Vector2(492, 346)
	next_marker.visible = false
	root.add_child(next_marker)

	var skip_hint = Label.new()
	skip_hint.text = "DIALOGUE_SKIP"
	skip_hint.add_theme_font_size_override("font_size", 8)
	skip_hint.add_theme_color_override("font_color", Color(0.6, 0.55, 0.55))
	skip_hint.position = Vector2(560, 344)
	root.add_child(skip_hint)


func setup_sounds() -> void:
	# Two blip players taking turns, so beeps can overlap a little without cutting each other
	for i in 2:
		var player = AudioStreamPlayer.new()
		player.bus = "SFX"
		player.volume_db = BLIP_VOLUME_DB
		add_child(player)
		blip_players.append(player)
	speaker_player = AudioStreamPlayer.new()
	speaker_player.bus = "SFX"
	speaker_player.stream = SPEAKER_SOUND
	speaker_player.volume_db = SPEAKER_VOLUME_DB
	add_child(speaker_player)
	line_done_player = AudioStreamPlayer.new()
	line_done_player.bus = "SFX"
	line_done_player.stream = LINE_DONE_SOUND
	line_done_player.volume_db = LINE_DONE_VOLUME_DB
	add_child(line_done_player)


func play_blip() -> void:
	var player: AudioStreamPlayer = blip_players[next_blip_player]
	next_blip_player = (next_blip_player + 1) % blip_players.size()
	player.stream = TEXT_BLIPS[randi() % TEXT_BLIPS.size()]
	player.pitch_scale = randf_range(0.95, 1.1)
	player.play()


# ---------- Lines ----------

func next_line() -> void:
	line_index += 1
	if line_index >= lines.size():
		finish()
		return
	var line: Dictionary = lines[line_index]
	var spanish = GameSettings.language == "es"

	# Chime when someone new starts talking (the first line of a scene, or a change of speaker)
	var speaker: String = line.get("speaker", "")
	if speaker != last_speaker:
		speaker_player.play()
		last_speaker = speaker
	last_blip_char = 0

	name_label.text = line.get("speaker", "")
	title_label.text = line.get("title_es" if spanish else "title_en", line.get("title_es", ""))
	text_label.text = line.get("es" if spanish else "en", line.get("es", ""))
	text_label.visible_characters = 0
	visible_chars = 0.0
	is_typing = true
	next_marker.visible = false

	var side: String = line.get("side", "right")
	if line.has("portrait"):
		show_portrait(side, line["portrait"], line.get("portrait_scale", 1.0))
	# The one talking is lit, the rest are darker
	for other_side in portraits:
		var portrait: TextureRect = portraits[other_side]
		portrait.modulate = Color(1, 1, 1) if other_side == side else Color(0.4, 0.4, 0.45)


func show_portrait(side: String, path: String, scale: float = 1.0) -> void:
	var portrait: TextureRect = portraits[side]
	var texture: Texture2D = load(path)
	if texture == null:
		return
	var is_new = not portrait.visible
	var same_picture = portrait_paths.get(side, "") == path
	portrait.texture = texture
	portrait_paths[side] = path
	var height = PORTRAIT_HEIGHT * scale
	var width = height * texture.get_width() / float(texture.get_height())
	portrait.size = Vector2(width, height)
	var target_x = 640.0 - width - 40.0 if side == "right" else 40.0
	# Smaller portraits sit a bit lower, so they don't float at the top of the screen
	var base_y = 12.0 + PORTRAIT_HEIGHT * (1.0 - scale) * 0.4
	portrait_base_y[side] = base_y
	portrait.position = Vector2(target_x, base_y)
	portrait.visible = true
	if is_new:
		# Slide in from the side
		portrait.position.x += 30.0 if side == "right" else -30.0
		portrait.self_modulate.a = 0.0
		var tween = portrait.create_tween().set_parallel(true)
		tween.tween_property(portrait, "position:x", target_x, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(portrait, "self_modulate:a", 1.0, 0.25)
	elif not same_picture:
		# New expression: a tiny hop
		var tween = portrait.create_tween()
		tween.tween_property(portrait, "position:y", base_y - 4.0, 0.06)
		tween.tween_property(portrait, "position:y", base_y, 0.08)


func _process(delta: float) -> void:
	if is_typing:
		visible_chars += BASE_CHARS_PER_SECOND * GameSettings.text_speed * delta
		text_label.visible_characters = int(visible_chars)
		# Typing beep every few new letters
		if int(visible_chars) - last_blip_char >= CHARS_PER_BLIP:
			last_blip_char = int(visible_chars)
			play_blip()
		if visible_chars >= text_label.get_total_character_count():
			finish_typing()
	else:
		blink_time += delta
		next_marker.visible = fmod(blink_time, 0.8) < 0.5


func finish_typing() -> void:
	is_typing = false
	text_label.visible_characters = -1
	blink_time = 0.0
	next_marker.visible = true


func _input(event: InputEvent) -> void:
	# Skip the whole scene
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		finish()
		return
	var advance = event.is_action_pressed("ui_accept") or event.is_action_pressed("attack") \
		or event.is_action_pressed("jump") or event.is_action_pressed("interact") \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not advance:
		return
	get_viewport().set_input_as_handled()
	# First press finishes the line, the next one moves on
	if is_typing:
		finish_typing()
	else:
		# The line is over: little press sound, then the next one (or the end of the dialogue)
		line_done_player.play()
		next_line()


func finish() -> void:
	set_process_input(false)
	set_process(false)
	var tween = root.create_tween()
	tween.tween_property(root, "modulate:a", 0.0, 0.2)
	await tween.finished
	get_tree().paused = was_paused
	finished.emit()
	queue_free()
