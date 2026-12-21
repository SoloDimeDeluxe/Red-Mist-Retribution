extends Area2D

# Tutorial message that appears at the bottom of the screen while Gebura is inside this area.
# Write keys as {action_name} in the text (for example "{move_left}") and they are replaced by
# the real key or button, so it stays right after remapping and when using a controller.
# Optionally it can wait for the player to do something and then show a "done" message.

enum Goal { NONE, MOVE_DISTANCE, PRESS_ACTION }

@export var area_size: Vector2 = Vector2(300, 200)
@export_multiline var message: String = "Usá {move_left} / {move_right} para moverte"
@export var goal: Goal = Goal.NONE
@export var goal_distance: float = 120.0           # for MOVE_DISTANCE: pixels walked in total
@export var goal_action: String = ""               # for PRESS_ACTION: the action to press
@export_multiline var done_message: String = "¡Bien!"

# Last device used, shared by every prompt, so keys switch between keyboard and controller
static var using_controller: bool = false

var player: Node2D = null
var last_player_x: float = 0.0
var walked_distance: float = 0.0
var is_done: bool = false

var layer: CanvasLayer
var panel: PanelContainer
var label: Label
var panel_tween: Tween


func _ready() -> void:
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
	style.bg_color = Color(0.06, 0.04, 0.05, 0.88)
	style.border_color = Color(0.85, 0.2, 0.15)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)

	label = Label.new()
	label.add_theme_font_size_override("font_size", 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	panel.modulate.a = 0.0
	panel.visible = false


func _input(event: InputEvent) -> void:
	# Remember whether the player is on keyboard/mouse or on a controller
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and abs(event.axis_value) > 0.5):
		if not using_controller:
			using_controller = true
			refresh_text()
	elif event is InputEventKey or event is InputEventMouseButton:
		if using_controller:
			using_controller = false
			refresh_text()


func _process(_delta: float) -> void:
	if player == null or is_done:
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


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	player = body
	last_player_x = body.global_position.x
	refresh_text()
	show_panel()


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player = null
		hide_panel()


func complete() -> void:
	is_done = true
	refresh_text()
	# Little pop so the player notices it worked
	var tween = panel.create_tween()
	tween.tween_property(panel, "scale", Vector2(1.08, 1.08), 0.08)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.08)


func refresh_text() -> void:
	if label == null:
		return
	var text = done_message if is_done and done_message != "" else message
	label.text = fill_keys(text)
	# Re-center after the size changes
	await get_tree().process_frame
	panel.reset_size()
	panel.position = Vector2((640 - panel.size.x) / 2.0, 360 - panel.size.y - 18)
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
	for event in InputMap.action_get_events(action):
		if using_controller:
			if event is InputEventJoypadButton:
				return joypad_button_name(event.button_index)
			if event is InputEventJoypadMotion:
				return joypad_axis_name(event.axis, event.axis_value)
		else:
			if event is InputEventKey:
				var code = event.physical_keycode if event.physical_keycode != 0 else event.keycode
				return OS.get_keycode_string(code)
			if event is InputEventMouseButton:
				match event.button_index:
					MOUSE_BUTTON_LEFT:
						return "Clic izq."
					MOUSE_BUTTON_RIGHT:
						return "Clic der."
					_:
						return "Mouse %d" % event.button_index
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
