class_name UiSounds
extends RefCounted

# Menu sounds: a chime when an option gets highlighted (mouse over it or moved to with keys / stick)
# and another one when it's clicked / confirmed.
#
#     UiSounds.attach(some_control)        # hooks every button inside it (call again after adding more)
#     UiSounds.focus_quietly(button)       # select a button from code without the hover chime
#
# Hover: "Sci-Fi Confirmation Chime - Prismatic HUD" - oddwaveaudio (freesound.org, CC0)
# Click: "UI Confirm Positive Chime V03" - zenosounds (freesound.org, CC BY 4.0)

const HOVER_SOUND = preload("res://assets/audio/sfx/ui_hover.ogg")
const CLICK_SOUND = preload("res://assets/audio/sfx/ui_click.ogg")
const HOVER_VOLUME_DB = -12.0
const CLICK_VOLUME_DB = -6.0

static var hover_player: AudioStreamPlayer = null
static var click_player: AudioStreamPlayer = null
static var last_hovered: Object = null
static var last_hover_time: int = 0
static var quiet_until: int = 0


static func attach(root: Node) -> void:
	if root is BaseButton and not root.has_meta("ui_sounds"):
		var button: BaseButton = root
		button.set_meta("ui_sounds", true)
		button.focus_entered.connect(func(): play_hover(button))
		button.mouse_entered.connect(func(): play_hover(button))
		button.pressed.connect(func(): play_click(button))
	for child in root.get_children():
		attach(child)


static func focus_quietly(control: Control) -> void:
	quiet_until = Time.get_ticks_msec() + 100
	last_hovered = control
	control.grab_focus()


static func play_hover(control: Control) -> void:
	var now = Time.get_ticks_msec()
	if now < quiet_until or not control.is_visible_in_tree():
		return
	# Mouse over + focus fire together: one chime per option
	if control == last_hovered and now - last_hover_time < 250:
		return
	last_hovered = control
	last_hover_time = now
	var player = get_player(control, false)
	if player:
		player.pitch_scale = randf_range(0.97, 1.03)
		player.play()


static func play_click(control: Control) -> void:
	var player = get_player(control, true)
	if player:
		player.play()


# The players live on the root of the tree, so they keep sounding when a menu closes or the scene changes
static func get_player(from_node: Node, is_click: bool) -> AudioStreamPlayer:
	if not from_node.is_inside_tree():
		return null
	var existing = click_player if is_click else hover_player
	if existing and is_instance_valid(existing):
		return existing
	var player = AudioStreamPlayer.new()
	player.bus = "SFX"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = CLICK_SOUND if is_click else HOVER_SOUND
	player.volume_db = CLICK_VOLUME_DB if is_click else HOVER_VOLUME_DB
	from_node.get_tree().root.add_child(player)
	if is_click:
		click_player = player
	else:
		hover_player = player
	return player
