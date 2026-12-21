class_name ItemPopup
extends CanvasLayer

# "New item!" screen: the game pauses and the item appears in the middle with a shine.
#
#     await ItemPopup.show_item(get_tree(), item)
# item = {"id": "...", "image": "res://...", "image_en": "res://... (optional)", "name_es": "...", "name_en": "...",
#         "desc_es": "...", "desc_en": "..."}

signal finished

const GOLD = Color(0.92, 0.78, 0.45)
# Sound: "Warm Success Notification" - zenosounds (freesound.org, CC BY 4.0)
const OBTAINED_SOUND = preload("res://assets/audio/sfx/item_obtained.ogg")
const CARD_WIDTH = 360.0

var item: Dictionary = {}
var root: Control
var continue_label: Label
var can_close: bool = false
var blink_time: float = 0.0
var was_paused: bool = false


static func show_item(tree: SceneTree, item_data: Dictionary) -> void:
	var popup = ItemPopup.new()
	popup.item = item_data
	tree.current_scene.add_child(popup)
	await popup.finished


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	was_paused = get_tree().paused
	get_tree().paused = true
	build()
	play_obtained_sound()


func play_obtained_sound() -> void:
	var player = AudioStreamPlayer.new()
	player.bus = "SFX"
	player.stream = OBTAINED_SOUND
	player.volume_db = -4.0
	add_child(player)
	player.play()


func build() -> void:
	var spanish = GameSettings.language == "es"
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.8)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	shade.modulate.a = 0.0
	shade.create_tween().tween_property(shade, "modulate:a", 1.0, 0.25)

	var title = make_label("ITEM_OBTAINED", 16, GOLD)
	title.position = Vector2(0, 22)
	root.add_child(title)
	title.modulate.a = 0.0
	title.create_tween().tween_property(title, "modulate:a", 1.0, 0.4).set_delay(0.15)

	# The item itself, popping in
	# English version of the picture if there is one (e.g. the license card with English text)
	var image_path: String = item.get("image", "")
	if not spanish and item.get("image_en", "") != "":
		image_path = item["image_en"]
	var texture: Texture2D = load(image_path)
	var card = TextureRect.new()
	card.texture = texture
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var height = CARD_WIDTH * 0.64
	if texture:
		height = CARD_WIDTH * texture.get_height() / float(texture.get_width())
	card.size = Vector2(CARD_WIDTH, height)
	card.position = Vector2((640 - CARD_WIDTH) / 2.0, 54)
	card.pivot_offset = card.size / 2.0
	card.clip_contents = true
	root.add_child(card)

	# Golden glow behind the card
	var glow_gradient = Gradient.new()
	glow_gradient.set_color(0, Color(GOLD.r, GOLD.g, GOLD.b, 0.45))
	glow_gradient.set_color(1, Color(GOLD.r, GOLD.g, GOLD.b, 0.0))
	var glow_texture = GradientTexture2D.new()
	glow_texture.gradient = glow_gradient
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(1.0, 0.5)
	var glow = TextureRect.new()
	glow.texture = glow_texture
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.size = card.size * 1.6
	glow.position = card.position - (glow.size - card.size) / 2.0
	root.add_child(glow)
	root.move_child(glow, card.get_index())
	var breathe = glow.create_tween().set_loops()
	breathe.tween_property(glow, "modulate:a", 0.5, 1.2)
	breathe.tween_property(glow, "modulate:a", 1.0, 1.2)

	card.scale = Vector2(0.2, 0.2)
	card.rotation_degrees = -8
	card.modulate.a = 0.0
	var pop = card.create_tween().set_parallel(true)
	pop.tween_property(card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(card, "rotation_degrees", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(card, "modulate:a", 1.0, 0.2)

	# A shine sweeping across the card
	var shine = ColorRect.new()
	shine.color = Color(1, 1, 1, 0.35)
	shine.size = Vector2(26, height * 2.0)
	shine.rotation_degrees = 20
	shine.position = Vector2(-80, -height * 0.4)
	card.add_child(shine)
	var sweep = shine.create_tween().set_loops()
	sweep.tween_interval(0.5)
	sweep.tween_property(shine, "position:x", CARD_WIDTH + 60.0, 0.7).set_trans(Tween.TRANS_SINE)
	sweep.tween_callback(func(): shine.position.x = -80.0)
	sweep.tween_interval(1.6)

	var item_name = make_label(item.get("name_es" if spanish else "name_en", ""), 13, Color(1, 1, 1))
	item_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	item_name.position = Vector2(0, 54 + height + 10)
	root.add_child(item_name)

	var description = make_label(item.get("desc_es" if spanish else "desc_en", ""), 9, Color(0.82, 0.78, 0.76))
	description.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	description.position = Vector2(0, 54 + height + 30)
	root.add_child(description)

	continue_label = make_label("ITEM_CONTINUE", 8, Color(0.65, 0.6, 0.58))
	continue_label.position = Vector2(0, 340)
	continue_label.visible = false
	root.add_child(continue_label)

	# A short moment before it can be closed, so a held button doesn't skip it
	get_tree().create_timer(0.8, true).timeout.connect(func():
		can_close = true
		continue_label.visible = true)


func make_label(text: String, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.size = Vector2(640, 20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 4)
	return label


func _process(delta: float) -> void:
	if can_close:
		blink_time += delta
		continue_label.modulate.a = 0.5 + 0.5 * sin(blink_time * 4.0)


func _input(event: InputEvent) -> void:
	if not can_close:
		return
	var pressed = event.is_action_pressed("ui_accept") or event.is_action_pressed("attack") \
		or event.is_action_pressed("jump") or event.is_action_pressed("interact") \
		or event.is_action_pressed("pause") \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	can_close = false
	var out = root.create_tween()
	out.tween_property(root, "modulate:a", 0.0, 0.25)
	await out.finished
	get_tree().paused = was_paused
	finished.emit()
	queue_free()
