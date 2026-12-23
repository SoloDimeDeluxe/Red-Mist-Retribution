extends CanvasLayer

# Simple test HUD: HP, Stagger and Emotion bars, Spear charges and ability cooldowns.
# Everything is built in code; it reads the values straight from Gebura every frame.

const BAR_WIDTH = 120.0
const BAR_HEIGHT = 7.0
const LEFT = 8.0
const LABEL_WIDTH = 44.0
const FONT_SIZE = 9

var player: Node = null

var hp_bar: ProgressBar
var hp_text: Label
var stagger_bar: ProgressBar
var stagger_text: Label
var emotion_bar: ProgressBar
var emotion_text: Label
var emotion_fill: StyleBoxFlat
var emotion_title: Label
var spear_label: Label
var spear_pips: Array = []
var spear_recharge_label: Label
var abilities_label: Label
var ahn_label: Label
var ahn_icon: TextureRect
const AHN_TEXTURE = preload("res://assets/sprites/items/ahn_coin.png")
var shown_ahn: int = -1

const EMOTION_COLOR = Color(0.75, 0.05, 0.1)
const EMOTION_FULL_COLOR = Color(1.0, 0.2, 0.15)
const EGO_COLOR = Color(1.0, 0.45, 0.1)


func _ready() -> void:
	add_to_group("hud")
	var root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var hp_row = make_bar_row(root, "Vida", 8.0, Color(0.85, 0.15, 0.15))
	hp_bar = hp_row[0]
	hp_text = hp_row[1]

	var stagger_row = make_bar_row(root, "Stagger", 20.0, Color(0.95, 0.8, 0.2))
	stagger_bar = stagger_row[0]
	stagger_text = stagger_row[1]

	var emotion_row = make_bar_row(root, "Emoción", 32.0, EMOTION_COLOR)
	emotion_bar = emotion_row[0]
	emotion_text = emotion_row[1]
	emotion_fill = emotion_bar.get_theme_stylebox("fill")
	emotion_title = emotion_row[2]

	# Spear charges: small squares
	spear_label = make_label(root, "Spear", Vector2(LEFT, 42.0))
	spear_label.size = Vector2(LABEL_WIDTH, 12)
	for i in 3:
		var pip = ColorRect.new()
		pip.position = Vector2(LEFT + LABEL_WIDTH + i * 11.0, 46.0)
		pip.size = Vector2(8, 6)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(pip)
		spear_pips.append(pip)

	# Recharge time, right next to the squares
	spear_recharge_label = make_label(root, "", Vector2(LEFT + LABEL_WIDTH + 3 * 11.0 + 4.0, 42.0))

	abilities_label = make_label(root, "", Vector2(LEFT, 56.0))

	# Ahn, to the right of the bars (hidden until she picks up some)
	ahn_label = make_label(root, "", Vector2(LEFT + LABEL_WIDTH + BAR_WIDTH + 60.0, 4.0))
	ahn_label.add_theme_font_size_override("font_size", 11)
	ahn_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	ahn_label.visible = false
	# The coin itself, before the number
	ahn_icon = TextureRect.new()
	ahn_icon.texture = AHN_TEXTURE
	ahn_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ahn_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ahn_icon.size = Vector2(13, 13)
	ahn_icon.position = ahn_label.position + Vector2(-16.0, 1.0)
	ahn_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ahn_icon.visible = false
	root.add_child(ahn_icon)


func make_label(parent: Control, text: String, label_position: Vector2) -> Label:
	var label = Label.new()
	label.text = text
	label.position = label_position
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func make_bar_row(parent: Control, title: String, y: float, color: Color) -> Array:
	var title_label = make_label(parent, title, Vector2(LEFT, y - 4.0))
	title_label.size = Vector2(LABEL_WIDTH, 12)

	var bar = ProgressBar.new()
	bar.show_percentage = false
	bar.position = Vector2(LEFT + LABEL_WIDTH, y)
	bar.size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background = StyleBoxFlat.new()
	background.bg_color = Color(0.08, 0.08, 0.1, 0.85)
	background.border_color = Color(0, 0, 0)
	background.set_border_width_all(1)
	var fill = StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)

	var value_label = make_label(parent, "", Vector2(LEFT + LABEL_WIDTH + BAR_WIDTH + 5.0, y - 4.0))
	return [bar, value_label, title_label]


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return

	hp_bar.max_value = player.max_hp
	hp_bar.value = player.hp
	hp_text.text = "%d/%d" % [player.hp, player.max_hp]

	stagger_bar.max_value = player.max_stagger
	stagger_bar.value = player.stagger
	if player.is_staggered:
		# Tell the player whether the escape is available and what it costs
		if not player.has_stagger_escape:
			stagger_text.text = "¡STAGGER!"
		elif player.can_stagger_escape():
			stagger_text.text = tr("¡STAGGER! Dash: escapar (-%d vida)") % player.get_stagger_escape_hp_cost()
		else:
			stagger_text.text = "¡STAGGER! (vida insuficiente para escapar)"
	elif player.vulnerable_timer > 0:
		stagger_text.text = tr("%d/%d  ¡Vulnerable x2: %ds!") % [int(player.stagger), int(player.max_stagger), int(ceil(player.vulnerable_timer))]
	else:
		stagger_text.text = "%d/%d" % [int(player.stagger), int(player.max_stagger)]

	update_emotion_bar()
	update_spear_pips()
	update_abilities()
	update_ahn()


func update_ahn() -> void:
	if Inventory.ahn == shown_ahn:
		return
	var gained = shown_ahn >= 0 and Inventory.ahn > shown_ahn
	shown_ahn = Inventory.ahn
	ahn_label.visible = shown_ahn > 0
	ahn_icon.visible = shown_ahn > 0
	ahn_label.text = "Ahn: %d" % shown_ahn
	if gained:
		# Little pop when it goes up
		ahn_label.pivot_offset = ahn_label.size / 2
		var tween = create_tween()
		tween.tween_property(ahn_label, "scale", Vector2(1.3, 1.3), 0.06)
		tween.tween_property(ahn_label, "scale", Vector2.ONE, 0.12)


func update_emotion_bar() -> void:
	# Hidden until the Emotion Bar exists in the game
	var shown = player.has_emotion_bar
	emotion_bar.visible = shown
	emotion_text.visible = shown
	emotion_title.visible = shown
	if not shown:
		return
	emotion_bar.max_value = player.max_emotion
	emotion_bar.value = player.emotion

	if player.is_ego_active:
		emotion_fill.bg_color = EGO_COLOR
		emotion_text.text = "E.G.O."
		emotion_bar.modulate = Color.WHITE
	elif player.is_emotion_full():
		# Full: pulse and tell the player which key to press
		emotion_fill.bg_color = EMOTION_FULL_COLOR
		emotion_text.text = "¡Lista! (R)"
		var pulse = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 120.0)
		emotion_bar.modulate = Color(1, 1, 1) * (1.0 + pulse * 0.5)
	else:
		emotion_fill.bg_color = EMOTION_COLOR
		emotion_text.text = "%d%%" % int(player.emotion / player.max_emotion * 100.0)
		emotion_bar.modulate = Color.WHITE


func update_spear_pips() -> void:
	spear_label.text = "Spear" if player.has_full_spear else "Dash at."
	for i in spear_pips.size():
		var pip: ColorRect = spear_pips[i]
		pip.visible = i < player.spear_max_charges
		pip.color = Color(1.0, 0.3, 0.25) if i < player.spear_charges else Color(0.25, 0.25, 0.3)

	if player.spear_charges <= 0:
		spear_recharge_label.text = tr("(recargando: %.1fs)") % player.spear_recharge_timer
	else:
		spear_recharge_label.text = ""


func cooldown_text(ability_name: String, key: String, timer: float) -> String:
	if timer > 0:
		return "%s (%s): %.1fs" % [ability_name, key, timer]
	return tr("%s (%s): listo") % [ability_name, key]


func update_abilities() -> void:
	var lines = []
	if player.has_focus_spirit:
		if player.focus_active_timer > 0:
			var empowered_text = tr(" (potenciado)") if player.focus_empowered else ""
			lines.append(tr("%s (Q): activo %.1fs%s") % [player.get_focus_name(), player.focus_active_timer, empowered_text])
		else:
			lines.append(cooldown_text(player.get_focus_name(), "Q", player.focus_cooldown_timer))
	if player.has_onrush:
		lines.append(cooldown_text("Onrush" if player.has_full_onrush else tr("Ataque embestida"), "E", player.onrush_cooldown_timer))
	if player.is_ego_active:
		lines.append(cooldown_text("Vertical", "1", player.vertical_cooldown_timer))
		lines.append(cooldown_text("Horizontal", "2", player.horizontal_cooldown_timer))
	abilities_label.text = "\n".join(lines)
