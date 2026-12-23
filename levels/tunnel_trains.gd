extends Node2D

# Section 3 of Mission 1: the W Corp tunnel (Valentin's design).
# Two tracks, one above the other. Trains go by on one at a time, taking turns.
# Each track has security doors that stay shut (solid, their roof too) until that track's train comes:
# they open just before it and stay open a few seconds after it's gone. So the way through is to wait
# between the two tracks while the train goes by and then run through the open doors before they
# shut, switching tracks from door to door.
# Anyone on a track when its train goes by dies: Kali, and the Sweepers that were chasing someone
# (patrolling Sweepers know the timetable and never get caught).
# All the numbers below are in the picture's own pixels (1493x640); setup() gets its place and scale.

const TRAIN_TEXTURE = preload("res://assets/sprites/w_train.png")
const DOORS_TEXTURE = preload("res://assets/backgrounds/m1_tunnel_doors.png")
const LIGHTS_TEXTURE = preload("res://assets/backgrounds/m1_tunnel_lights.png")   # the frames' lights in red (shut)
const FRAMES_TEXTURE = preload("res://assets/backgrounds/m1_tunnel_frames.png")   # the post of each door closest to the camera
const FRAMES_CLOSED_TEXTURE = preload("res://assets/backgrounds/m1_tunnel_frames_closed.png")   # same, red lights
const RAILS_TEXTURE = preload("res://assets/backgrounds/m1_tunnel_rails.png")     # the catwalk's railing
# "Sci-Fi Whoosh.wav" - sonicboom_sfx (freesound.org, CC BY 3.0)
const TRAIN_SOUND = preload("res://assets/audio/sfx/w_train_whoosh.ogg")
const ALARM_SOUND = preload("res://assets/audio/sfx/tunnel_alarm.wav")
const SWEEPER_SCENE = preload("res://enemies/sweeper.tscn")
# "hotel_room_door_opening.wav" - joedeshon (freesound.org, CC BY 4.0)
const DOOR_SOUND = preload("res://assets/audio/sfx/tunnel_door_open.ogg")
# "Body Hit On Metal Fence 1" and "2" - Gammelsmurfen778 (freesound.org, CC0), cut into single hits
const HIT_SOUNDS = [
	preload("res://assets/audio/sfx/train_hit_1.ogg"), preload("res://assets/audio/sfx/train_hit_2.ogg"),
	preload("res://assets/audio/sfx/train_hit_3.ogg"), preload("res://assets/audio/sfx/train_hit_4.ogg"),
	preload("res://assets/audio/sfx/train_hit_5.ogg")]
const PICTURE_WIDTH = 1493.0
const PANEL_MARGIN = 7.0       # level px added on each side of a shut door's solid part
# Where the Sweepers stand on each track (feet), in picture px: upper track, lower walkway
const LANE_FEET = [187.0, 428.0]
const TINT = Color(0.85, 0.85, 0.92)       # same night tint as the background picture

# top/bottom: the band the train fills (a body with its feet in there gets hit).
# train_top: where the train's roof is drawn (low enough for it to fit through the doorways).
# door_top/door_bottom: the shut door, from its roof down to the track.
# doors: [the door panel (the part that moves, as drawn), the frame's x range (its roof is always solid)]
# The upper doors open upwards into the ceiling and the lower ones downwards into the floor, like FNAF's.
# direction: which way that track's trains go (1 = to the right)
const LANES = [
	{"top": 84.0, "bottom": 192.0, "train_top": 126.0, "door_top": 80.0, "door_bottom": 187.0, "direction": 1, "opens_up": true, "doors": [
		[[Vector2(387, 111), Vector2(421, 124), Vector2(422, 185), Vector2(387, 185)], Vector2(368, 432)],
		[[Vector2(774, 135), Vector2(781, 100), Vector2(781, 185), Vector2(774, 185)], Vector2(766, 786)],
		[[Vector2(893, 130), Vector2(906, 96), Vector2(906, 185), Vector2(893, 185)], Vector2(883, 925)],
		[[Vector2(1011, 127), Vector2(1041, 97), Vector2(1041, 185), Vector2(1011, 185)], Vector2(1000, 1057)],
		[[Vector2(1331, 138), Vector2(1397, 103), Vector2(1397, 186), Vector2(1331, 186)], Vector2(1320, 1425)]]},
	{"top": 340.0, "bottom": 466.0, "train_top": 362.0, "door_top": 338.0, "door_bottom": 463.0, "direction": -1, "opens_up": false, "doors": [
		[[Vector2(537, 352), Vector2(580, 352), Vector2(580, 444), Vector2(537, 444)], Vector2(505, 588)],
		[[Vector2(912, 352), Vector2(955, 352), Vector2(955, 450), Vector2(912, 450)], Vector2(904, 985)],
		[[Vector2(1303, 355), Vector2(1390, 355), Vector2(1390, 460), Vector2(1303, 460)], Vector2(1288, 1428)]]},
]

enum Phase { WAIT, WARN, PASS, HOLD }

@export var first_wait: float = 3.0       # before the first train once she arrives
@export var wait_time: float = 2.5        # between one train's doors shutting and the next alarm
@export var warn_time: float = 1.8        # alarm: the doors open, the train is coming
@export var hold_time: float = 2.5        # the doors stay open this long after the train is gone
@export var door_time: float = 0.45       # how long a door takes to open or shut
@export var train_speed: float = 1500.0   # level px per second

var active: bool = false
var origin: Vector2 = Vector2.ZERO
var picture_scale: float = 0.75
var phase: Phase = Phase.WAIT
var phase_time: float = 0.0
var lane: int = 0
var doors: Array = []          # per lane: Array of {sprite, shape, rect, solid, amount, target}
var lane_lights: Array = []    # per lane: a red/blue wash over the track
var train: Sprite2D
var train_left: float = 0.0    # level x of the train's left end
var train_length: float = 0.0
var pending_spawns: Array = []  # [lane, left x, right x] (level) waiting for an off-screen spot
var door_player: AudioStreamPlayer
var hit_sound_player: AudioStreamPlayer
var alarm_player: AudioStreamPlayer
var train_player: AudioStreamPlayer


func setup(start: Vector2, scale_factor: float) -> void:
	origin = start
	picture_scale = scale_factor
	for lane_data in LANES:
		var lane_doors: Array = []
		for door_data in lane_data["doors"]:
			lane_doors.append(make_door(door_data[0], door_data[1], lane_data))
		doors.append(lane_doors)
		# The wash of light over the track (red alarm, then the train's blue lights)
		var light = ColorRect.new()
		light.position = to_level(Vector2(0, lane_data["top"]))
		light.size = Vector2(PICTURE_WIDTH, lane_data["bottom"] - lane_data["top"]) * picture_scale
		light.color = Color(1.0, 0.1, 0.05, 0.0)
		light.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var additive = CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		light.material = additive
		light.z_index = 14
		add_child(light)
		lane_lights.append(light)

	# The catwalk's railing in front of Kali (she walks behind it)
	var rails = Sprite2D.new()
	rails.texture = RAILS_TEXTURE
	rails.centered = false
	rails.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rails.position = origin
	rails.scale = Vector2.ONE * picture_scale
	rails.modulate = TINT
	rails.z_index = 16
	add_child(rails)

	train = Sprite2D.new()
	train.texture = TRAIN_TEXTURE
	train.centered = false
	train.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	train.modulate = Color(0.8, 0.8, 0.88)
	train.z_index = 15              # in front of everyone on the track: it covers whoever it hits
	train.visible = false
	add_child(train)

	alarm_player = AudioStreamPlayer.new()
	alarm_player.stream = ALARM_SOUND
	alarm_player.bus = "SFX"
	alarm_player.volume_db = -8.0
	add_child(alarm_player)
	door_player = AudioStreamPlayer.new()
	door_player.stream = DOOR_SOUND
	door_player.bus = "SFX"
	door_player.volume_db = -4.0
	add_child(door_player)
	hit_sound_player = AudioStreamPlayer.new()
	hit_sound_player.bus = "SFX"
	add_child(hit_sound_player)
	train_player = AudioStreamPlayer.new()
	train_player.stream = TRAIN_SOUND
	train_player.bus = "SFX"
	train_player.volume_db = -2.0
	add_child(train_player)


func to_level(picture_point: Vector2) -> Vector2:
	return origin + picture_point * picture_scale


func make_door(panel: Array, frame_x: Vector2, lane_data: Dictionary) -> Dictionary:
	# The panel is drawn through a window with its own shape: sliding, it goes into the frame and disappears
	var window = Polygon2D.new()
	var level_points = PackedVector2Array()
	var low = panel[0]
	var high = panel[0]
	for point in panel:
		level_points.append(to_level(point))
		low = Vector2(min(low.x, point.x), min(low.y, point.y))
		high = Vector2(max(high.x, point.x), max(high.y, point.y))
	window.polygon = level_points
	window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	window.z_index = -40
	add_child(window)
	var bounds = Rect2(low, high - low)
	var sprite = Sprite2D.new()
	sprite.texture = DOORS_TEXTURE
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = bounds.grow(2.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.position = to_level(bounds.position - Vector2(2, 2))
	sprite.scale = Vector2.ONE * picture_scale
	sprite.modulate = TINT
	window.add_child(sprite)
	# The background has the doors open (green lights): shut, the frame's lights turn red
	var lights = Sprite2D.new()
	lights.texture = LIGHTS_TEXTURE
	lights.centered = false
	lights.region_enabled = true
	var frame_rect = Rect2(frame_x.x - 8.0, lane_data["door_top"] - 12.0, frame_x.y - frame_x.x + 16.0, lane_data["door_bottom"] - lane_data["door_top"] + 30.0)
	lights.region_rect = frame_rect
	lights.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lights.position = to_level(frame_rect.position)
	lights.scale = Vector2.ONE * picture_scale
	lights.modulate = TINT
	lights.z_index = -39
	add_child(lights)
	# The door's post closest to the camera is drawn in front of the train and of Kali: they go through
	# the doorway (behind that post, in front of the far one)
	var front = Sprite2D.new()
	front.texture = FRAMES_TEXTURE
	front.centered = false
	front.region_enabled = true
	front.region_rect = frame_rect
	front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	front.position = lights.position
	front.scale = lights.scale
	front.modulate = TINT
	front.z_index = 16
	add_child(front)
	var front_closed = front.duplicate()
	front_closed.texture = FRAMES_CLOSED_TEXTURE
	front_closed.z_index = 17
	add_child(front_closed)
	# The frame's roof: always solid (she can stand on top of a door)
	add_box(Rect2(to_level(Vector2(frame_x.x, lane_data["door_top"])), Vector2(frame_x.y - frame_x.x, 6.0) * picture_scale))
	# The panel: solid while shut, from the roof down to the track
	# The whole door is solid while shut (frame included, the doors are drawn in perspective), plus a margin:
	# Kali's sprite (coat, arm) sticks out past her body, and without it she'd stop half inside the door
	var top_left = to_level(Vector2(min(low.x, frame_x.x), lane_data["door_top"] + 6.0)) - Vector2(PANEL_MARGIN, 0)
	var bottom_right = to_level(Vector2(max(high.x, frame_x.y), lane_data["door_bottom"])) + Vector2(PANEL_MARGIN, 0)
	var solid = Rect2(top_left, bottom_right - top_left)
	var shape = add_box(solid)
	var slide = bounds.size.y * picture_scale * (-1.0 if lane_data["opens_up"] else 1.0)
	return {"center_x": to_level(Vector2((frame_x.x + frame_x.y) / 2.0, 0)).x, "frame": Vector2(to_level(Vector2(frame_x.x, 0)).x, to_level(Vector2(frame_x.y, 0)).x),
		"side": 0, "passed": false, "sprite": sprite, "lights": lights, "front": front, "front_closed": front_closed, "shape": shape, "closed_y": sprite.position.y, "slide": slide, "solid": solid, "amount": 0.0, "target": 0.0}


func add_box(rect: Rect2) -> CollisionShape2D:
	var body = StaticBody2D.new()
	body.position = rect.get_center()
	var shape = CollisionShape2D.new()
	var box = RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	return shape


# Only runs while Kali is in this street: leaving it (or arriving) starts from shut doors and no train
func set_active(value: bool) -> void:
	if value == active:
		return
	active = value
	phase = Phase.WAIT
	phase_time = wait_time - first_wait
	lane = 1                    # the first train is on the lower track: she arrives up on the upper one
	train.visible = false
	alarm_player.stop()
	train_player.stop()
	for i in doors.size():
		lane_lights[i].color.a = 0.0
		for door in doors[i]:
			door["target"] = 0.0
			set_door_amount(door, 0.0)


func _process(delta: float) -> void:
	if not active:
		return
	check_doors_passed()
	try_pending_spawns()
	phase_time += delta
	match phase:
		Phase.WAIT:
			if phase_time >= wait_time:
				start_warning()
		Phase.WARN:
			# The red alarm light blinks over the track that's about to get its train
			lane_lights[lane].color = Color(1.0, 0.1, 0.05, 0.1 + 0.08 * sin(phase_time * 18.0))
			if phase_time >= warn_time:
				start_train()
		Phase.PASS:
			update_train(delta)
		Phase.HOLD:
			lane_lights[lane].color.a = move_toward(lane_lights[lane].color.a, 0.0, delta * 0.3)
			if phase_time >= hold_time:
				door_player.play()          # same sound for shutting
				for door in doors[lane]:
					door["target"] = 0.0
				lane_lights[lane].color.a = 0.0
				lane = 1 - lane
				set_phase(Phase.WAIT)
	for lane_doors in doors:
		for door in lane_doors:
			if door["amount"] != door["target"]:
				set_door_amount(door, move_toward(door["amount"], door["target"], delta / door_time))


func set_phase(value: Phase) -> void:
	phase = value
	phase_time = 0.0


func start_warning() -> void:
	set_phase(Phase.WARN)
	alarm_player.play()
	door_player.play()
	for door in doors[lane]:
		door["target"] = 1.0


func start_train() -> void:
	set_phase(Phase.PASS)
	var lane_data = LANES[lane]
	var height = (lane_data["bottom"] - lane_data["train_top"]) * picture_scale
	var train_scale = height / float(TRAIN_TEXTURE.get_height())
	train.scale = Vector2.ONE * train_scale
	train_length = TRAIN_TEXTURE.get_width() * train_scale
	train.flip_h = lane_data["direction"] < 0
	train.position.y = to_level(Vector2(0, lane_data["train_top"])).y
	# It comes in from the tunnel on one side
	train_left = origin.x - train_length if lane_data["direction"] > 0 else origin.x + PICTURE_WIDTH * picture_scale
	train.position.x = train_left
	train.visible = true
	train_player.play()
	lane_lights[lane].color = Color(0.3, 0.6, 1.0, 0.09)
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("shake_camera"):
		player.shake_camera(2.5, 1.2)


func update_train(delta: float) -> void:
	var lane_data = LANES[lane]
	var direction: int = lane_data["direction"]
	train_left += direction * train_speed * delta
	train.position.x = train_left
	check_hits(lane_data, direction)
	var room_right = origin.x + PICTURE_WIDTH * picture_scale
	var gone = train_left > room_right if direction > 0 else train_left + train_length < origin.x
	if gone:
		train.visible = false
		set_phase(Phase.HOLD)


# Whoever has their feet on the track where the train is right now
func check_hits(lane_data: Dictionary, direction: int) -> void:
	var band_top = to_level(Vector2(0, lane_data["top"])).y + 6.0
	var band_bottom = to_level(Vector2(0, lane_data["bottom"])).y + 6.0
	var player = get_tree().get_first_node_in_group("player")
	if player and player.get("is_dying") != true:
		var feet = player.get_feet_y()
		var x = player.global_position.x
		if feet > band_top and feet <= band_bottom and x + 9.0 >= train_left and x - 9.0 <= train_left + train_length:
			hit_player(player, direction)
	# Sweepers: only the ones she can see (the ones off screen get out of the way)
	for sweeper in get_tree().get_nodes_in_group("sweepers"):
		if not on_screen(sweeper.global_position + Vector2(0, -25)):
			continue
		var feet_y = sweeper.global_position.y
		var sx = sweeper.global_position.x
		if feet_y > band_top and feet_y <= band_bottom and sx >= train_left and sx <= train_left + train_length:
			if sweeper.has_method("hit_by_train") and sweeper.hit_by_train():
				play_hit()


func hit_player(player: Node, direction: int) -> void:
	if player.get("is_hidden") == true:
		player.stop_hide()
	if player.get("is_climbing") == true:
		player.stop_climb()
	play_hit()
	player.die_from_instakill(direction, "blunt")


func set_door_amount(door: Dictionary, amount: float) -> void:
	var was_solid = door["amount"] <= 0.5
	door["amount"] = amount
	# Opening: the panel slides into the ceiling (upper doors) or the floor (lower ones), and back when shutting
	door["sprite"].position.y = door["closed_y"] + door["slide"] * amount
	door["lights"].modulate.a = 1.0 - amount
	door["front_closed"].modulate.a = 1.0 - amount
	var solid_now = amount <= 0.5
	door["shape"].set_deferred("disabled", not solid_now)
	if solid_now and not was_solid:
		push_out(door)


# A door shutting on top of Kali pushes her out to the closest side
func push_out(door: Dictionary) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var solid: Rect2 = door["solid"]
	var feet = player.get_feet_y()
	var x = player.global_position.x
	if x + 9.0 < solid.position.x or x - 9.0 > solid.end.x or feet < solid.position.y or feet - 46.0 > solid.end.y:
		return
	if x < solid.get_center().x:
		player.global_position.x = solid.position.x - 10.0
	else:
		player.global_position.x = solid.end.x + 10.0


# ---------- More Sweepers: going through a door wakes up another one in the stretch she reached ----------

# Each door counts once: the first time she gets through it, on its own track
func check_doors_passed() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.get("is_dying") == true:
		return
	var x = player.global_position.x
	var feet = player.get_feet_y()
	for lane_index in doors.size():
		var lane_data = LANES[lane_index]
		var on_track = feet > to_level(Vector2(0, lane_data["top"] - 6.0)).y and feet <= to_level(Vector2(0, lane_data["bottom"] + 6.0)).y
		for door in doors[lane_index]:
			var side = -1 if x < door["center_x"] else 1
			if door["side"] != 0 and side != door["side"] and on_track and not door["passed"]:
				door["passed"] = true
				queue_spawn(lane_index, x)
			door["side"] = side


# The stretch of track between the doors around x
func queue_spawn(lane_index: int, x: float) -> void:
	var left = origin.x
	var right = origin.x + PICTURE_WIDTH * picture_scale
	for door in doors[lane_index]:
		var frame: Vector2 = door["frame"]
		if frame.y <= x:
			left = max(left, frame.y)
		elif frame.x >= x:
			right = min(right, frame.x)
	pending_spawns.append([lane_index, left + 10.0, right - 10.0])


# The design: one Sweeper per stretch of track (so she only ever sees one per track)
func stretch_has_sweeper(lane_index: int, left: float, right: float) -> bool:
	var feet_y = to_level(Vector2(0, LANE_FEET[lane_index])).y
	for sweeper in get_tree().get_nodes_in_group("sweepers"):
		var pos: Vector2 = sweeper.global_position
		if pos.x >= left - 12.0 and pos.x <= right + 12.0 and abs(pos.y - feet_y) < 30.0:
			return true
	return false


# It shows up out of sight: if the whole stretch is on screen, it waits until a part of it isn't
func try_pending_spawns() -> void:
	if pending_spawns.is_empty():
		return
	var camera = get_viewport().get_camera_2d()
	if camera == null:
		return
	var half = get_viewport_rect().size / camera.zoom / 2.0
	var center = camera.get_screen_center_position()
	var player = get_tree().get_first_node_in_group("player")
	for pending in pending_spawns.duplicate():
		var lane_index: int = pending[0]
		if stretch_has_sweeper(lane_index, pending[1], pending[2]):
			pending_spawns.erase(pending)
			continue
		var feet_y = to_level(Vector2(0, LANE_FEET[lane_index])).y
		var best_x = NAN
		var best_distance = -1.0
		var x: float = pending[1]
		while x <= pending[2]:
			var hidden = abs(x - center.x) > half.x + 24.0 or abs(feet_y - 30.0 - center.y) > half.y + 40.0
			var distance = abs(x - player.global_position.x) if player else 0.0
			if hidden and distance > best_distance:
				best_distance = distance
				best_x = x
			x += 8.0
		if is_nan(best_x):
			continue
		pending_spawns.erase(pending)
		spawn_sweeper(Vector2(best_x, feet_y))


func spawn_sweeper(at: Vector2) -> void:
	var sweeper = SWEEPER_SCENE.instantiate()
	sweeper.position = at
	sweeper.patrol_distance = 20.0
	sweeper.leash_distance = 60.0
	sweeper.stay_on_level = true
	get_parent().add_child(sweeper)


func play_hit() -> void:
	hit_sound_player.stream = HIT_SOUNDS.pick_random()
	hit_sound_player.pitch_scale = randf_range(0.92, 1.05)
	hit_sound_player.play()


func on_screen(point: Vector2) -> bool:
	var camera = get_viewport().get_camera_2d()
	if camera == null:
		return true
	var half = get_viewport_rect().size / camera.zoom / 2.0
	var center = camera.get_screen_center_position()
	return abs(point.x - center.x) <= half.x and abs(point.y - center.y) <= half.y
