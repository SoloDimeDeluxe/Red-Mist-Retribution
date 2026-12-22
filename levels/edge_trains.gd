extends Node2D

# Section 4 of Mission 1: where the two tracks come out of the tunnel, over the City (Valentin's design).
# No doors and no Sweepers here, but the trains still run: every few seconds one comes out of the tunnel
# (from the left), runs along a track and goes up its curved end, off to the upper right.
# Anyone on that track when it goes by dies. Before it comes, an alarm and a red light over the track.
# The numbers are in the picture's own pixels (1493x640); setup() gets its place and scale.

const TRAIN_TEXTURE = preload("res://assets/sprites/w_train.png")
# "Sci-Fi Whoosh.wav" - sonicboom_sfx (freesound.org, CC BY 3.0)
const TRAIN_SOUND = preload("res://assets/audio/sfx/w_train_whoosh.ogg")
const ALARM_SOUND = preload("res://assets/audio/sfx/tunnel_alarm.wav")
# "Body Hit On Metal Fence 1" and "2" - Gammelsmurfen778 (freesound.org, CC0), cut into single hits
const HIT_SOUNDS = [
	preload("res://assets/audio/sfx/train_hit_1.ogg"), preload("res://assets/audio/sfx/train_hit_2.ogg"),
	preload("res://assets/audio/sfx/train_hit_3.ogg"), preload("res://assets/audio/sfx/train_hit_4.ogg"),
	preload("res://assets/audio/sfx/train_hit_5.ogg")]

# top/bottom: the band where a body with its feet in it gets hit. train_top: where its roof is drawn.
# end_x: where the walkable track ends. bend_x: where its end starts curving up. clip_x: the mouth of the
# track's end (past it the train is out of sight).
const LANES = [
	{"top": 84.0, "bottom": 192.0, "train_top": 120.0, "end_x": 615.0, "bend_x": 545.0, "clip_x": 648.0},
	{"top": 330.0, "bottom": 440.0, "train_top": 350.0, "end_x": 600.0, "bend_x": 525.0, "clip_x": 642.0},
]
const BEND_RADIUS = 90.0        # level px
const BEND_ANGLE = 0.5          # radians it climbs at the end
const SLICES = 48               # the train is drawn in slices so it can follow the curve

enum Phase { WAIT, WARN, PASS }

@export var first_wait: float = 4.0
@export var wait_min: float = 3.5
@export var wait_max: float = 7.0
@export var warn_time: float = 1.6
@export var train_speed: float = 1500.0

var active: bool = false
var origin: Vector2 = Vector2.ZERO
var picture_scale: float = 0.75
var phase: Phase = Phase.WAIT
var phase_time: float = 0.0
var wait_time: float = 4.0
var lane: int = 0
var lane_lights: Array = []
var trains: Array = []          # one drawing per track, each inside a window cut where the track ends
var head: float = 0.0           # level px along the track from its bend to the train's front
var train_length: float = 0.0
var train_height: float = 0.0
var alarm_player: AudioStreamPlayer
var train_player: AudioStreamPlayer
var hit_sound_player: AudioStreamPlayer


func to_level(point: Vector2) -> Vector2:
	return origin + point * picture_scale


func setup(start: Vector2, scale_factor: float) -> void:
	origin = start
	picture_scale = scale_factor
	for lane_data in LANES:
		var light = ColorRect.new()
		light.position = to_level(Vector2(0, lane_data["top"]))
		light.size = Vector2(lane_data["end_x"], lane_data["bottom"] - lane_data["top"]) * picture_scale
		light.color = Color(1.0, 0.1, 0.05, 0.0)
		light.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var additive = CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		light.material = additive
		light.z_index = 14
		add_child(light)
		lane_lights.append(light)
		# The train is only seen up to where its track bends away
		var window = Polygon2D.new()
		var a = to_level(Vector2(-20, 0))
		var b = to_level(Vector2(lane_data["clip_x"], lane_data["bottom"] + 6.0))
		window.polygon = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
		window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		window.z_index = 15
		add_child(window)
		var drawing = Node2D.new()
		drawing.visible = false
		drawing.draw.connect(draw_train.bind(drawing, lane_data))
		window.add_child(drawing)
		trains.append(drawing)
	alarm_player = make_player(ALARM_SOUND, -8.0)
	train_player = make_player(TRAIN_SOUND, -2.0)
	hit_sound_player = make_player(null, 0.0)


func make_player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "SFX"
	player.volume_db = volume
	add_child(player)
	return player


func set_active(value: bool) -> void:
	if value == active:
		return
	active = value
	phase = Phase.WAIT
	phase_time = 0.0
	wait_time = first_wait
	lane = randi() % 2
	alarm_player.stop()
	train_player.stop()
	for i in trains.size():
		trains[i].visible = false
		lane_lights[i].color.a = 0.0


func _process(delta: float) -> void:
	if not active:
		return
	phase_time += delta
	match phase:
		Phase.WAIT:
			if phase_time >= wait_time:
				phase = Phase.WARN
				phase_time = 0.0
				alarm_player.play()
		Phase.WARN:
			lane_lights[lane].color = Color(1.0, 0.1, 0.05, 0.1 + 0.08 * sin(phase_time * 18.0))
			if phase_time >= warn_time:
				start_train()
		Phase.PASS:
			update_train(delta)


func start_train() -> void:
	phase = Phase.PASS
	phase_time = 0.0
	var lane_data = LANES[lane]
	train_height = (lane_data["bottom"] - lane_data["train_top"]) * picture_scale
	train_length = TRAIN_TEXTURE.get_width() * train_height / float(TRAIN_TEXTURE.get_height())
	head = origin.x - bend_point(lane_data).x          # its front comes out of the tunnel on the left
	trains[lane].visible = true
	trains[lane].queue_redraw()
	train_player.play()
	lane_lights[lane].color = Color(0.3, 0.6, 1.0, 0.09)
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("shake_camera"):
		player.shake_camera(2.5, 1.0)


func update_train(delta: float) -> void:
	var lane_data = LANES[lane]
	head += train_speed * delta
	trains[lane].queue_redraw()
	check_hit(lane_data)
	# Gone once its last car is past the mouth of the track's end
	if head - train_length > BEND_RADIUS * BEND_ANGLE + 60.0:
		trains[lane].visible = false
		lane_lights[lane].color.a = 0.0
		lane = randi() % 2
		phase = Phase.WAIT
		phase_time = 0.0
		wait_time = randf_range(wait_min, wait_max)


func bend_point(lane_data: Dictionary) -> Vector2:
	return to_level(Vector2(lane_data["bend_x"], lane_data["bottom"]))


# Where the track is (and which way it points) at distance s from its bend: flat before, then a curve up
func track_at(lane_data: Dictionary, s: float) -> Array:
	var start = bend_point(lane_data)
	if s <= 0.0:
		return [start + Vector2(s, 0), 0.0]
	var arc = BEND_RADIUS * BEND_ANGLE
	var phi = min(s, arc) / BEND_RADIUS
	var point = start + Vector2(BEND_RADIUS * sin(phi), -BEND_RADIUS * (1.0 - cos(phi)))
	if s > arc:
		point += Vector2(cos(BEND_ANGLE), -sin(BEND_ANGLE)) * (s - arc)
	return [point, -phi]


func draw_train(drawing: Node2D, lane_data: Dictionary) -> void:
	if not drawing.visible:
		return
	var tex_w = float(TRAIN_TEXTURE.get_width())
	var tex_h = float(TRAIN_TEXTURE.get_height())
	var slice_tex = tex_w / SLICES
	var slice_len = train_length / SLICES
	var tint = Color(0.8, 0.8, 0.88)
	for i in SLICES:
		# Slice 0 is the front (the right end of the picture: the train goes to the right)
		var center_s = head - (i + 0.5) * slice_len
		var place = track_at(lane_data, center_s)
		drawing.draw_set_transform(place[0] - drawing.global_position, place[1], Vector2.ONE)
		var region = Rect2(tex_w - (i + 1) * slice_tex, 0, slice_tex, tex_h)
		drawing.draw_texture_rect_region(TRAIN_TEXTURE, Rect2(-slice_len / 2.0 - 0.5, -train_height, slice_len + 1.0, train_height), region, tint)
	drawing.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func check_hit(lane_data: Dictionary) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.get("is_dying") == true:
		return
	var feet = player.get_feet_y()
	var x = player.global_position.x
	var band_top = to_level(Vector2(0, lane_data["top"])).y + 6.0
	var band_bottom = to_level(Vector2(0, lane_data["bottom"])).y + 6.0
	var end_x = to_level(Vector2(lane_data["end_x"], 0)).x
	var bend_x = bend_point(lane_data).x
	var train_left = bend_x + head - train_length
	var train_right = min(bend_x + head, end_x)
	if feet > band_top and feet <= band_bottom and x + 9.0 >= train_left and x - 9.0 <= train_right:
		if player.get("is_hidden") == true:
			player.stop_hide()
		if player.get("is_climbing") == true:
			player.stop_climb()
		hit_sound_player.stream = HIT_SOUNDS.pick_random()
		hit_sound_player.pitch_scale = randf_range(0.92, 1.05)
		hit_sound_player.play()
		player.die_from_instakill(1, "blunt")
