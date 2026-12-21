extends CanvasLayer

# Pause menu with the map. Opens with the "pause" action (Esc / Start).
# Left: Continue, Settings, Main menu. Right: the map of the level.
# It also keeps track of the parts of the level Gebura has explored (for the map).
# Gebura adds it to every level by herself, so levels don't need to include it.

const MAIN_MENU = "res://ui/main_menu.tscn"
const EXPLORE_CELL_SIZE = 128.0
const RED = Color(0.9, 0.16, 0.12)

var player: Node2D = null
var explored_cells: Dictionary = {}

var root: Control
var menu_box: VBoxContainer
var resume_button: Button
var settings_button: Button
var map_view: Control
var area_label: Label
var settings_menu: Control = null
var is_open: bool = false


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS     # keeps working while the game is paused
	build()
	UiSounds.attach(root)
	root.visible = false


func _process(_delta: float) -> void:
	if is_open or player == null or not is_instance_valid(player):
		return
	mark_explored(player.global_position)


# Gebura sees about a screen around her: mark those cells as explored
func mark_explored(world_position: Vector2) -> void:
	var center = Vector2i(floor(world_position.x / EXPLORE_CELL_SIZE), floor(world_position.y / EXPLORE_CELL_SIZE))
	for x in range(-2, 3):
		for y in range(-2, 2):
			explored_cells[center + Vector2i(x, y)] = true


func _unhandled_input(event: InputEvent) -> void:
	if settings_menu:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if is_open:
			close()
		else:
			open()
	elif is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# ---------- Building ----------

func build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var shade = ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.01, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)

	var title = Label.new()
	title.text = "PAUSE_TITLE"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", RED)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0, 0))
	title.add_theme_constant_override("outline_size", 6)
	title.position = Vector2(24, 24)
	root.add_child(title)

	menu_box = VBoxContainer.new()
	menu_box.position = Vector2(24, 80)
	menu_box.add_theme_constant_override("separation", 4)
	root.add_child(menu_box)
	resume_button = make_button("PAUSE_RESUME", close)
	settings_button = make_button("MENU_SETTINGS", open_settings)
	make_button("PAUSE_MAIN_MENU", go_to_main_menu)

	# Map on the right
	area_label = Label.new()
	area_label.add_theme_font_size_override("font_size", 11)
	area_label.add_theme_color_override("font_color", Color(0.92, 0.85, 0.8))
	area_label.position = Vector2(196, 26)
	root.add_child(area_label)

	map_view = preload("res://ui/map_view.gd").new()
	map_view.position = Vector2(196, 44)
	map_view.size = Vector2(420, 270)
	root.add_child(map_view)

	var help = Label.new()
	help.text = "MAP_HELP"
	help.add_theme_font_size_override("font_size", 8)
	help.add_theme_color_override("font_color", Color(0.65, 0.58, 0.56))
	help.position = Vector2(196, 318)
	root.add_child(help)


func make_button(text_key: String, on_press: Callable) -> Button:
	var button = Button.new()
	button.text = text_key
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(150, 22)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color(0.85, 0.8, 0.78))
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	var empty = StyleBoxEmpty.new()
	empty.content_margin_left = 8
	var highlighted = StyleBoxFlat.new()
	highlighted.bg_color = Color(0.6, 0.05, 0.04, 0.35)
	highlighted.border_color = RED
	highlighted.border_width_left = 3
	highlighted.content_margin_left = 8
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", highlighted)
	button.add_theme_stylebox_override("focus", highlighted)
	button.add_theme_stylebox_override("pressed", highlighted)
	button.mouse_entered.connect(button.grab_focus)
	button.pressed.connect(on_press)
	menu_box.add_child(button)
	return button


# ---------- Open / close ----------

func open() -> void:
	is_open = true
	get_tree().paused = true
	var level = get_tree().current_scene
	var area_name = level.get("area_name") if level and level.get("area_name") else (level.name if level else "")
	area_label.text = "%s: %s" % [tr("MAP_TITLE"), area_name]
	map_view.setup(level, explored_cells, EXPLORE_CELL_SIZE, player)
	root.visible = true
	UiSounds.focus_quietly(resume_button)


func close() -> void:
	is_open = false
	root.visible = false
	get_tree().paused = false


func open_settings() -> void:
	if settings_menu:
		return
	menu_box.visible = false
	settings_menu = preload("res://ui/settings_menu.gd").new()
	root.add_child(settings_menu)
	settings_menu.closed.connect(close_settings)


func close_settings() -> void:
	if settings_menu:
		settings_menu.queue_free()
		settings_menu = null
	menu_box.visible = true
	UiSounds.focus_quietly(settings_button)


func go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)
