extends Area2D

const HANA_LOGO = preload("res://assets/ui/hana_logo.png")

# Tutorial message that appears at the bottom of the screen while Gebura is inside this area.
# Write keys as {action_name} in the text (for example "{move_left}") and they are replaced by
# the real key or button, so it stays right after remapping and when using a controller.
# Optionally it can wait for the player to do something and then show a "done" message.

enum Goal { NONE, MOVE_DISTANCE, PRESS_ACTION, PLAYER_COUNTER }

@export var area_size: Vector2 = Vector2(300, 200)
@export_multiline var message: String = "Usá {move_left} / {move_right} para moverte"
@export var goal: Goal = Goal.NONE
@export var goal_distance: float = 120.0           # for MOVE_DISTANCE: pixels walked in total
@export var goal_action: String = ""               # for PRESS_ACTION: the action to press
# for PLAYER_COUNTER: something Gebura counts ("hit", "combo_finisher", "spear", "spear_hit")
# and how many more times it has to happen after entering the area
@export var goal_counter: String = ""
@export var goal_count: int = 1
@export_multiline var done_message: String = "¡Bien!"
# English versions (used when the game is in English; empty = falls back to the Spanish text)
@export_multiline var message_en: String = ""
@export_multiline var done_message_en: String = ""

# Phases: a prompt can start inactive and be switched on by the previous one when it's done.
@export var start_active: bool = true
@export var next_prompt: NodePath                  # prompt that takes over (same place) after this one is done
@export var next_prompt_delay: float = 2.5
# Values set on Gebura when this prompt becomes active, e.g. {"stagger": 99.0, "stagger_cap": 99.0}
@export var player_settings: Dictionary = {}
@export var show_hud: bool = false                 # make the HUD visible when this prompt becomes active
@export var remove_when_done: NodePath             # e.g. a gate wall that opens when the goal is met
@export var also_remove_when_done: Array[NodePath] = []   # more things to remove (e.g. the section's enemies)
@export var force_stagger_duration: float = 0.0    # if > 0, Gebura gets staggered on entering, for this long
@export var heal_player: bool = false              # full HP and an empty Stagger bar when this prompt starts

# Abilities to unlock: "variable name:Name shown", for example "has_jump:Salto"
@export var unlock_on_enter: PackedStringArray = []
@export var unlock_on_done: PackedStringArray = []

# The three ways to play. Prompts show the keys of whichever one the player used last.
enum Scheme { KEYBOARD_MOUSE, KEYBOARD_ONLY, CONTROLLER }
static var scheme: Scheme = Scheme.KEYBOARD_MOUSE

# Keys that only exist in one of the two keyboard layouts (the rest, like A/D/Space, are shared)
const KEYBOARD_ONLY_KEYS = [KEY_J, KEY_K, KEY_L, KEY_U, KEY_I, KEY_O]
const MOUSE_LAYOUT_KEYS = [KEY_SHIFT, KEY_Q, KEY_E, KEY_R]

var player: Node2D = null
var last_player_x: float = 0.0
var walked_distance: float = 0.0
var is_done: bool = false
var counter_at_enter: int = 0
var is_active: bool = true
var has_started: bool = false                      # settings and unlocks already applied

var layer: CanvasLayer
var panel: PanelContainer
var label: Label
var panel_tween: Tween


func _ready() -> void:
	add_to_group("tutorial_prompts")
	is_active = start_active
	# Trigger area
	var shape = RectangleShape2D.new()
	shape.size = area_size
	var collision = CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	collision_layer = 0
	collision_mask = 1          # Gebura's body is on layer 1
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# On-screen panel, bottom center
	layer = CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	# Hana Association look: white panel, black text and border, gold accent line on the left
	style.bg_color = Color(0.97, 0.97, 0.96, 0.95)
	style.border_color = Color(0.08, 0.08, 0.09)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var logo = TextureRect.new()
	logo.texture = HANA_LOGO
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(16, 16)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(logo)

	label = Label.new()
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.07))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(label)
	panel.modulate.a = 0.0
	panel.visible = false


func _input(event: InputEvent) -> void:
	# Work out which way of playing the player is using right now
	var new_scheme = scheme
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and abs(event.axis_value) > 0.5):
		new_scheme = Scheme.CONTROLLER
	elif event is InputEventMouseButton and event.pressed:
		new_scheme = Scheme.KEYBOARD_MOUSE
	elif event is InputEventKey and event.pressed:
		var code = event.physical_keycode
		if code in KEYBOARD_ONLY_KEYS:
			new_scheme = Scheme.KEYBOARD_ONLY
		elif code in MOUSE_LAYOUT_KEYS:
			new_scheme = Scheme.KEYBOARD_MOUSE
		elif scheme == Scheme.CONTROLLER:
			# A shared key (A, D, Space...) after using the controller: back to keyboard
			new_scheme = Scheme.KEYBOARD_MOUSE
	if new_scheme != scheme:
		# The scheme is shared by every prompt, so the one that notices the change
		# has to refresh all of them (before, only the first prompt in the level updated its text)
		scheme = new_scheme
		for prompt in get_tree().get_nodes_in_group("tutorial_prompts"):
			prompt.refresh_text()


func _process(_delta: float) -> void:
	if player == null or is_done or not is_active:
		return
	match goal:
		Goal.MOVE_DISTANCE:
			walked_distance += abs(player.global_position.x - last_player_x)
			last_player_x = player.global_position.x
			if walked_distance >= goal_distance:
				complete()
		Goal.PRESS_ACTION:
			if goal_action != "" and Input.is_action_just_pressed(goal_action):
				complete()
		Goal.PLAYER_COUNTER:
			if player.has_method("get_action_count") and player.get_action_count(goal_counter) - counter_at_enter >= goal_count:
				complete()


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	player = body
	last_player_x = body.global_position.x
	if is_active:
		start_phase()


func start_phase() -> void:
	# First time this prompt is active with Gebura inside: apply its setup
	if not has_started:
		has_started = true
		unlock(unlock_on_enter)
		for key in player_settings:
			player.set(key, player_settings[key])
		if heal_player and player.has_method("heal_fully"):
			player.heal_fully()
		if force_stagger_duration > 0 and player.has_method("force_stagger"):
			player.force_stagger(force_stagger_duration)
		if show_hud:
			for hud in get_tree().get_nodes_in_group("hud"):
				hud.visible = true
		if player.has_method("get_action_count"):
			counter_at_enter = player.get_action_count(goal_counter)
	refresh_text()
	show_panel()


# Called by the previous phase when it's done
func activate() -> void:
	is_active = true
	if player != null:
		start_phase()


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player = null
		if is_active:
			hide_panel()


func complete() -> void:
	is_done = true
	unlock(unlock_on_done)
	if not remove_when_done.is_empty() and has_node(remove_when_done):
		get_node(remove_when_done).queue_free()
	for path in also_remove_when_done:
		if has_node(path):
			get_node(path).queue_free()
	if not next_prompt.is_empty() and has_node(next_prompt):
		hand_over_to_next()
	refresh_text()
	# Little pop so the player notices it worked
	var tween = panel.create_tween()
	tween.tween_property(panel, "scale", Vector2(1.08, 1.08), 0.08)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.08)


func hand_over_to_next() -> void:
	# Let the player read the "done" message, then the next phase takes over
	await get_tree().create_timer(next_prompt_delay).timeout
	is_active = false
	hide_panel()
	get_node(next_prompt).activate()


func unlock(abilities: PackedStringArray) -> void:
	if player == null or not player.has_method("unlock_ability"):
		return
	for entry in abilities:
		var parts = entry.split(":")
		# The ability's name is translated (the Spanish name is also the translation key)
		player.unlock_ability(parts[0], tr(parts[1]) if parts.size() > 1 else "")


func refresh_text() -> void:
	if label == null:
		return
	var english = GameSettings.language == "en"
	var start_text = message_en if english and message_en != "" else message
	var end_text = done_message_en if english and done_message_en != "" else done_message
	var text = end_text if is_done and end_text != "" else start_text
	label.text = fill_keys(text)
	# Re-center after the size changes
	await get_tree().process_frame
	panel.reset_size()
	panel.position = Vector2((640 - panel.size.x) / 2.0, 14)
	panel.pivot_offset = panel.size / 2.0


func show_panel() -> void:
	if panel_tween:
		panel_tween.kill()
	panel.visible = true
	panel_tween = panel.create_tween()
	panel_tween.tween_property(panel, "modulate:a", 1.0, 0.2)


func hide_panel() -> void:
	if panel_tween:
		panel_tween.kill()
	panel_tween = panel.create_tween()
	panel_tween.tween_property(panel, "modulate:a", 0.0, 0.2)
	panel_tween.tween_callback(func(): panel.visible = false)


# ---------- Key names ----------

func fill_keys(text: String) -> String:
	# Replace every {action} with the key or button bound to it
	var result = text
	var regex = RegEx.new()
	regex.compile("\\{([a-z_]+)\\}")
	for match_result in regex.search_all(text):
		var action = match_result.get_string(1)
		if InputMap.has_action(action):
			result = result.replace(match_result.get_string(0), "[" + key_name_for(action) + "]")
	return result


func key_name_for(action: String) -> String:
	var events = InputMap.action_get_events(action)

	if scheme == Scheme.CONTROLLER:
		for event in events:
			if event is InputEventJoypadButton:
				return joypad_button_name(event.button_index)
			if event is InputEventJoypadMotion:
				return joypad_axis_name(event.axis, event.axis_value)
		return action

	# Keyboard: pick the binding that belongs to the current layout first
	var preferred = null
	var fallback = null
	for event in events:
		if event is InputEventMouseButton:
			if scheme == Scheme.KEYBOARD_MOUSE and preferred == null:
				preferred = event
		elif event is InputEventKey:
			var code = event.physical_keycode if event.physical_keycode != 0 else event.keycode
			var only_keyboard_key = code in KEYBOARD_ONLY_KEYS
			var mouse_layout_key = code in MOUSE_LAYOUT_KEYS
			if scheme == Scheme.KEYBOARD_ONLY and only_keyboard_key and preferred == null:
				preferred = event
			elif scheme == Scheme.KEYBOARD_MOUSE and mouse_layout_key and preferred == null:
				preferred = event
			elif fallback == null and not (scheme == Scheme.KEYBOARD_MOUSE and only_keyboard_key) and not (scheme == Scheme.KEYBOARD_ONLY and mouse_layout_key):
				fallback = event

	var chosen = preferred if preferred != null else fallback
	if chosen is InputEventMouseButton:
		match chosen.button_index:
			MOUSE_BUTTON_LEFT:
				return tr("KEY_MOUSE_LEFT")
			MOUSE_BUTTON_RIGHT:
				return tr("KEY_MOUSE_RIGHT")
			_:
				return "Mouse %d" % chosen.button_index
	if chosen is InputEventKey:
		var code = chosen.physical_keycode if chosen.physical_keycode != 0 else chosen.keycode
		return OS.get_keycode_string(code)
	return action


func joypad_button_name(button: int) -> String:
	match button:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_START: return "Start"
		JOY_BUTTON_BACK: return "Select"
		JOY_BUTTON_DPAD_UP: return "Cruceta arriba"
		JOY_BUTTON_DPAD_DOWN: return "Cruceta abajo"
		JOY_BUTTON_DPAD_LEFT: return "Cruceta izq."
		JOY_BUTTON_DPAD_RIGHT: return "Cruceta der."
	return "Botón %d" % button


func joypad_axis_name(axis: int, value: float) -> String:
	match axis:
		JOY_AXIS_LEFT_X: return "Stick izq."
		JOY_AXIS_LEFT_Y: return "Stick izq."
		JOY_AXIS_RIGHT_X: return "Stick der."
		JOY_AXIS_RIGHT_Y: return "Stick der."
		JOY_AXIS_TRIGGER_LEFT: return "LT"
		JOY_AXIS_TRIGGER_RIGHT: return "RT"
	return "Eje %d" % axis
