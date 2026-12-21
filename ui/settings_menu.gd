extends Control

# Settings screen: Screen, Audio, Controls and Gameplay tabs.
# Built in code. Every change is applied and saved right away.
# Used by the main menu (and later it can be reused by the pause menu).

signal closed

const FONT_SIZE = 10
const ROW_HEIGHT = 18

var tabs: TabContainer
var controls_grid: GridContainer
var rebind_action: String = ""
var rebind_column: int = -1          # 0 = keyboard 1, 1 = keyboard 2, 2 = controller
var rebind_button: Button = null
var help_label: Label
var resolution_option: OptionButton


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 360)
	GameSettings.ensure_loaded(get_tree())
	build()


func build() -> void:
	for child in get_children():
		child.queue_free()

	# Dark panel over the menu
	var shade = ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.02, 0.96)
	shade.position = Vector2.ZERO
	shade.size = Vector2(640, 360)    # explicit size so it always covers the screen
	add_child(shade)

	var title = Label.new()
	title.text = "SETTINGS_TITLE"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.95, 0.3, 0.25))
	title.position = Vector2(24, 10)
	add_child(title)

	tabs = TabContainer.new()
	tabs.position = Vector2(24, 38)
	tabs.size = Vector2(592, 286)
	tabs.add_theme_font_size_override("font_size", FONT_SIZE)
	add_child(tabs)

	tabs.add_child(build_screen_tab())
	tabs.add_child(build_audio_tab())
	tabs.add_child(build_controls_tab())
	tabs.add_child(build_gameplay_tab())
	tabs.set_tab_title(0, tr("TAB_SCREEN"))
	tabs.set_tab_title(1, tr("TAB_AUDIO"))
	tabs.set_tab_title(2, tr("TAB_CONTROLS"))
	tabs.set_tab_title(3, tr("TAB_GAMEPLAY"))

	var back = Button.new()
	back.text = "BACK"
	back.add_theme_font_size_override("font_size", FONT_SIZE + 2)
	back.position = Vector2(24, 330)
	back.custom_minimum_size = Vector2(90, 22)
	back.pressed.connect(close)
	add_child(back)

	tabs.get_tab_bar().grab_focus.call_deferred()
	UiSounds.attach(self)


func close() -> void:
	GameSettings.save_settings()
	closed.emit()


# ---------- Generic rows ----------

func make_page(page_name: String) -> VBoxContainer:
	var scroll = ScrollContainer.new()
	scroll.name = page_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	return box


func make_row(parent: Container, text_key: String) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	var label = Label.new()
	label.text = text_key
	label.custom_minimum_size = Vector2(260, 0)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	row.add_child(label)
	parent.add_child(row)
	return row


func add_option_row(parent: Container, text_key: String, options: Array, selected: int, on_change: Callable) -> OptionButton:
	var row = make_row(parent, text_key)
	var option = OptionButton.new()
	option.custom_minimum_size = Vector2(240, 0)
	option.add_theme_font_size_override("font_size", FONT_SIZE)
	option.get_popup().add_theme_font_size_override("font_size", FONT_SIZE)
	for text in options:
		option.add_item(tr(text))
	option.select(selected)
	option.item_selected.connect(on_change)
	row.add_child(option)
	return option


func add_toggle_row(parent: Container, text_key: String, value: bool, on_change: Callable) -> CheckButton:
	var row = make_row(parent, text_key)
	var toggle = CheckButton.new()
	toggle.button_pressed = value
	toggle.text = tr("ON") if value else tr("OFF")
	toggle.add_theme_font_size_override("font_size", FONT_SIZE)
	toggle.toggled.connect(func(pressed):
		toggle.text = tr("ON") if pressed else tr("OFF")
		on_change.call(pressed))
	row.add_child(toggle)
	return toggle


func add_slider_row(parent: Container, text_key: String, value: float, min_value: float, max_value: float, step: float, as_percent: bool, on_change: Callable) -> HSlider:
	var row = make_row(parent, text_key)
	var slider = HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(200, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label = Label.new()
	value_label.add_theme_font_size_override("font_size", FONT_SIZE)
	value_label.custom_minimum_size = Vector2(44, 0)
	var show_value = func(v):
		value_label.text = ("%d%%" % int(round(v * 100))) if as_percent else ("%.2f" % v)
	show_value.call(value)
	slider.value_changed.connect(func(v):
		show_value.call(v)
		on_change.call(v))
	row.add_child(value_label)
	return slider


# ---------- Screen ----------

func build_screen_tab() -> Control:
	var page = make_page("Screen")
	var resolution_names = []
	for resolution in GameSettings.RESOLUTIONS:
		resolution_names.append("%d x %d" % [resolution.x, resolution.y])
	var fps_names = []
	for limit in GameSettings.FPS_LIMITS:
		fps_names.append(str(limit) if limit > 0 else "NO_LIMIT")

	add_option_row(page, "WINDOW_MODE", ["WINDOWED", "BORDERLESS", "FULLSCREEN"], GameSettings.window_mode, func(index):
		GameSettings.window_mode = index
		resolution_option.disabled = index != GameSettings.WindowMode.WINDOWED
		apply_and_save_screen())
	resolution_option = add_option_row(page, "RESOLUTION", resolution_names, GameSettings.resolution_index, func(index):
		GameSettings.resolution_index = index
		apply_and_save_screen())
	resolution_option.disabled = GameSettings.window_mode != GameSettings.WindowMode.WINDOWED
	add_toggle_row(page, "VSYNC", GameSettings.vsync, func(pressed):
		GameSettings.vsync = pressed
		apply_and_save_screen())
	add_option_row(page, "FPS_LIMIT", fps_names, GameSettings.fps_limit_index, func(index):
		GameSettings.fps_limit_index = index
		apply_and_save_screen())
	add_toggle_row(page, "SHOW_FPS", GameSettings.show_fps, func(pressed):
		GameSettings.show_fps = pressed
		GameSettings.apply_fps_overlay(get_tree())
		GameSettings.save_settings())
	return page.get_parent()


func apply_and_save_screen() -> void:
	GameSettings.apply_screen()
	GameSettings.save_settings()


# ---------- Audio ----------

func build_audio_tab() -> Control:
	var page = make_page("Audio")
	add_slider_row(page, "MASTER_VOLUME", GameSettings.master_volume, 0.0, 1.0, 0.05, true, func(v):
		GameSettings.master_volume = v
		apply_and_save_audio())
	add_slider_row(page, "MUSIC_VOLUME", GameSettings.music_volume, 0.0, 1.0, 0.05, true, func(v):
		GameSettings.music_volume = v
		apply_and_save_audio())
	add_slider_row(page, "SFX_VOLUME", GameSettings.sfx_volume, 0.0, 1.0, 0.05, true, func(v):
		GameSettings.sfx_volume = v
		apply_and_save_audio())
	return page.get_parent()


func apply_and_save_audio() -> void:
	GameSettings.apply_audio()
	GameSettings.save_settings()


# ---------- Gameplay ----------

func build_gameplay_tab() -> Control:
	var page = make_page("Gameplay")
	add_slider_row(page, "SCREEN_SHAKE", GameSettings.screen_shake, 0.0, 1.0, 0.1, true, func(v):
		GameSettings.screen_shake = v
		GameSettings.save_settings())
	add_toggle_row(page, "SCREEN_FLASHES", GameSettings.screen_flashes, func(pressed):
		GameSettings.screen_flashes = pressed
		GameSettings.save_settings())
	add_toggle_row(page, "DAMAGE_NUMBERS", GameSettings.damage_numbers, func(pressed):
		GameSettings.damage_numbers = pressed
		GameSettings.save_settings())
	add_slider_row(page, "TEXT_SPEED", GameSettings.text_speed, 0.5, 3.0, 0.25, false, func(v):
		GameSettings.text_speed = v
		GameSettings.save_settings())
	return page.get_parent()


# ---------- Controls ----------

func build_controls_tab() -> Control:
	var page = make_page("Controls")

	help_label = Label.new()
	help_label.text = "CONTROLS_HELP"
	help_label.add_theme_font_size_override("font_size", FONT_SIZE - 1)
	help_label.add_theme_color_override("font_color", Color(0.75, 0.7, 0.7))
	page.add_child(help_label)

	controls_grid = GridContainer.new()
	controls_grid.columns = 4
	controls_grid.add_theme_constant_override("h_separation", 6)
	controls_grid.add_theme_constant_override("v_separation", 3)
	page.add_child(controls_grid)
	fill_controls_grid()

	add_slider_row(page, "STICK_DEADZONE", GameSettings.stick_deadzone, 0.05, 0.8, 0.05, false, func(v):
		GameSettings.stick_deadzone = v
		GameSettings.apply_deadzone()
		GameSettings.save_settings())
	add_toggle_row(page, "VIBRATION", GameSettings.vibration, func(pressed):
		GameSettings.vibration = pressed
		GameSettings.save_settings())

	var reset = Button.new()
	reset.text = "RESET_CONTROLS"
	reset.add_theme_font_size_override("font_size", FONT_SIZE)
	reset.custom_minimum_size = Vector2(160, 20)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(func():
		cancel_rebind()
		GameSettings.reset_controls()
		GameSettings.save_settings()
		fill_controls_grid())
	page.add_child(reset)
	return page.get_parent()


func fill_controls_grid() -> void:
	for child in controls_grid.get_children():
		child.queue_free()
	for header in ["COLUMN_ACTION", "COLUMN_KEYBOARD_1", "COLUMN_KEYBOARD_2", "COLUMN_CONTROLLER"]:
		var label = Label.new()
		label.text = header
		label.add_theme_font_size_override("font_size", FONT_SIZE)
		label.add_theme_color_override("font_color", Color(0.95, 0.4, 0.35))
		controls_grid.add_child(label)

	for action in GameSettings.REMAPPABLE_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var name_label = Label.new()
		name_label.text = "ACTION_" + action
		name_label.custom_minimum_size = Vector2(150, 0)
		name_label.add_theme_font_size_override("font_size", FONT_SIZE)
		controls_grid.add_child(name_label)
		for column in 3:
			var button = Button.new()
			button.custom_minimum_size = Vector2(118, 16)
			button.add_theme_font_size_override("font_size", FONT_SIZE - 1)
			button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			var event = get_binding(action, column)
			button.text = GameSettings.event_to_display_text(event) if event else "-"
			button.pressed.connect(start_rebind.bind(action, column, button))
			controls_grid.add_child(button)
	# The rebuilt buttons need their sounds too
	UiSounds.attach(controls_grid)


# The event in a given column: the 1st or 2nd keyboard/mouse binding, or the 1st controller one
func get_binding(action: String, column: int) -> InputEvent:
	var keyboard = []
	var controller = []
	for event in InputMap.action_get_events(action):
		if GameSettings.is_keyboard_event(event):
			keyboard.append(event)
		elif GameSettings.is_controller_event(event):
			controller.append(event)
	if column < 2:
		return keyboard[column] if column < keyboard.size() else null
	return controller[0] if controller.size() > 0 else null


func start_rebind(action: String, column: int, button: Button) -> void:
	cancel_rebind()
	rebind_action = action
	rebind_column = column
	rebind_button = button
	button.text = tr("PRESS_BUTTON") if column == 2 else tr("PRESS_KEY")


func cancel_rebind() -> void:
	if rebind_button and is_instance_valid(rebind_button):
		var event = get_binding(rebind_action, rebind_column)
		rebind_button.text = GameSettings.event_to_display_text(event) if event else "-"
	rebind_action = ""
	rebind_column = -1
	rebind_button = null


func _input(event: InputEvent) -> void:
	if rebind_action == "":
		# Esc / B goes back when not rebinding
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close()
		return

	# Waiting for a new binding: Esc cancels
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		cancel_rebind()
		return

	var new_event: InputEvent = null
	if rebind_column < 2:
		if event is InputEventKey and event.pressed and not event.echo:
			new_event = InputEventKey.new()
			new_event.physical_keycode = event.physical_keycode
		elif event is InputEventMouseButton and event.pressed:
			new_event = InputEventMouseButton.new()
			new_event.button_index = event.button_index
	else:
		if event is InputEventJoypadButton and event.pressed:
			new_event = InputEventJoypadButton.new()
			new_event.button_index = event.button_index
		elif event is InputEventJoypadMotion and abs(event.axis_value) > 0.6:
			new_event = InputEventJoypadMotion.new()
			new_event.axis = event.axis
			new_event.axis_value = 1.0 if event.axis_value > 0 else -1.0
	if new_event == null:
		return

	get_viewport().set_input_as_handled()
	# Swap the old binding in that column for the new one, keeping the order of the others
	# (so "Keyboard 1" stays the first keyboard binding)
	var old_event = get_binding(rebind_action, rebind_column)
	var events = InputMap.action_get_events(rebind_action)
	var new_list = []
	var replaced = false
	for existing in events:
		if old_event and existing == old_event and not replaced:
			new_list.append(new_event)
			replaced = true
		else:
			new_list.append(existing)
	if not replaced:
		new_list.append(new_event)
	InputMap.action_erase_events(rebind_action)
	for item in new_list:
		InputMap.action_add_event(rebind_action, item)
	GameSettings.save_settings()
	rebind_action = ""
	rebind_column = -1
	rebind_button = null
	# Rebuild so the columns show the bindings in their real order
	fill_controls_grid.call_deferred()
