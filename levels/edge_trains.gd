extends Node2D

# Section 4 of Mission 1: where the two tracks come out of the tunnel over the City and curve up into the
# sky (Valentin's design). No doors and no Sweepers here, but the trains still run: every few seconds one
# comes out of the tunnel (from the left), follows its track up the curve and keeps going up and to the
# right until it's out of sight. Anyone on that track when it goes by dies. Before it comes: an alarm and
# a red light along the track. The first one comes along the track she arrived on, to push her on.
# The numbers are in the picture's own pixels (1515x640); setup() gets its place and scale.

const TRAIN_TEXTURE = preload("res://assets/sprites/w_train.png")
# "Sci-Fi Whoosh.wav" - sonicboom_sfx (freesound.org, CC BY 3.0)
const TRAIN_SOUND = preload("res://assets/audio/sfx/w_train_whoosh.ogg")
const ALARM_SOUND = preload("res://assets/audio/sfx/tunnel_alarm.wav")
# "Body Hit On Metal Fence 1" and "2" - Gammelsmurfen778 (freesound.org, CC0), cut into single hits
const HIT_SOUNDS = [
	preload("res://assets/audio/sfx/train_hit_1.ogg"), preload("res://assets/audio/sfx/train_hit_2.ogg"),
	preload("res://assets/audio/sfx/train_hit_3.ogg"), preload("res://assets/audio/sfx/train_hit_4.ogg"),
	preload("res://assets/audio/sfx/train_hit_5.ogg")]

# path: the route the train takes, left to right, following Valentin's yellow lines but with only a few
# points; it's smoothed into a curve when the street is built, so the train moves naturally.
# Past its last point it keeps going the same way until it's out of sight (up into the sky).
# walk: the line she walks on along that track (to know if she's on it when the train goes by).
# height: how tall the train is drawn (picture px).
const LANES = [
	{"height": 62.0,
		"path": [Vector2(0, 181), Vector2(450, 181), Vector2(540, 168), Vector2(640, 126), Vector2(720, 72),
			Vector2(790, 8), Vector2(830, -60)],
		"walk": [Vector2(0, 184), Vector2(480, 183), Vector2(520, 170), Vector2(576, 148),
			Vector2(626, 128), Vector2(682, 100), Vector2(732, 70), Vector2(758, 58)]},
	{"height": 78.0,
		"path": [Vector2(0, 463), Vector2(500, 463), Vector2(620, 429), Vector2(720, 366), Vector2(800, 292),
			Vector2(860, 218), Vector2(895, 145), Vector2(908, 60), Vector2(910, -100)],
		"walk": [Vector2(0, 430), Vector2(420, 428), Vector2(545, 422), Vector2(607, 405),
			Vector2(670, 377), Vector2(720, 346), Vector2(770, 302), Vector2(820, 246), Vector2(857, 202),
			Vector2(882, 159), Vector2(904, 121), Vector2(925, 103)]},
]
const SLICES = 64               # the train is drawn in slices so it can follow the curve
const ON_TRACK_DISTANCE = 12.0  # how close (level px) her feet have to be to the track to count as on it

enum Phase { WAIT, WARN, PASS }

@export var first_wait: float = 3.0
@export var wait_min: float = 3.5
@export var wait_max: float = 7.0
@export var warn_time: float = 1.6
@export var train_speed: float = 1400.0

var active: bool = false
var origin: Vector2 = Vector2.ZERO
var picture_scale: float = 0.75
var phase: Phase = Phase.WAIT
var phase_time: float = 0.0
var wait_time: float = 3.0
var lane: int = 0
var paths: Array = []           # per track: its points in level px, extended into the tunnel and the sky
var path_lengths: Array = []    # per track: distance along the path at each point
var walks: Array = []           # per track: the line she walks on, in level px
var lane_lights: Array = []
var trains: Array = []          # one drawing per track
var head: float = 0.0           # distance along the path of the train's front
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
		var drawn: Array = lane_data["path"]
		var points = PackedVector2Array()
		# Comes from deep in the tunnel...
		points.append(to_level(drawn[0]) + Vector2(-2000, 0))
		for point in drawn:
			points.append(to_level(point))
		points = smooth(points)
		# ...and goes on the way the end of the track points, out into the sky
		var last = points[points.size() - 1]
		var direction = (last - points[points.size() - 2]).normalized()
		points.append(last + direction * 2500.0)
		paths.append(points)
		var lengths = PackedFloat32Array([0.0])
		for i in range(1, points.size()):
			lengths.append(lengths[i - 1] + points[i].distance_to(points[i - 1]))
		path_lengths.append(lengths)
		var walk = PackedVector2Array()
		for point in lane_data["walk"]:
			walk.append(to_level(point))
		walks.append(walk)

		# The alarm light: a red glow along the track
		var light = Line2D.new()
		var height = lane_data["height"] * picture_scale
		for point in lane_data["walk"]:
			light.add_point(to_level(point) + Vector2(0, -height / 2.0))
		light.width = height
		light.default_color = Color(1.0, 0.1, 0.05, 0.0)
		var additive = CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		light.material = additive
		light.z_index = 14
		add_child(light)
		lane_lights.append(light)

		var drawing = Node2D.new()
		drawing.visible = false
		drawing.z_index = 15
		drawing.draw.connect(draw_train.bind(drawing, trains.size()))
		add_child(drawing)
		trains.append(drawing)
	alarm_player = make_player(ALARM_SOUND, -8.0)
	train_player = make_player(TRAIN_SOUND, -2.0)
	hit_sound_player = make_player(null, 0.0)


# Chaikin corner cutting: every pass replaces each corner with two points, so a handful of points turns
# into a smooth curve (the first and last points stay where they are)
func smooth(points: PackedVector2Array, passes: int = 4) -> PackedVector2Array:
	for _pass in passes:
		var result = PackedVector2Array([points[0]])
		for i in range(points.size() - 1):
			var a = points[i]
			var b = points[i + 1]
			result.append(a.lerp(b, 0.25))
			result.append(a.lerp(b, 0.75))
		result.append(points[points.size() - 1])
		points = result
	return points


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
	alarm_player.stop()
	train_player.stop()
	for i in trains.size():
		trains[i].visible = false
		lane_lights[i].default_color.a = 0.0
	# The first train comes along the track she's on
	lane = 0
	var player = get_tree().get_first_node_in_group("player")
	if player and value:
		var feet = Vector2(player.global_position.x, player.get_feet_y())
		lane = 0 if distance_to_walk(0, feet) <= distance_to_walk(1, feet) else 1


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
			lane_lights[lane].default_color = Color(1.0, 0.1, 0.05, 0.1 + 0.08 * sin(phase_time * 18.0))
			if phase_time >= warn_time:
				start_train()
		Phase.PASS:
			update_train(delta)


func start_train() -> void:
	phase = Phase.PASS
	phase_time = 0.0
	train_height = LANES[lane]["height"] * picture_scale
	train_length = TRAIN_TEXTURE.get_width() * train_height / float(TRAIN_TEXTURE.get_height())
	# Its front just short of the left edge of the street
	head = closest_on(lane, to_level(LANES[lane]["path"][0]))[0] - 40.0
	trains[lane].visible = true
	trains[lane].queue_redraw()
	train_player.play()
	lane_lights[lane].default_color = Color(0.3, 0.6, 1.0, 0.09)
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("shake_camera"):
		player.shake_camera(2.5, 1.0)


func update_train(delta: float) -> void:
	head += train_speed * delta
	trains[lane].queue_redraw()
	check_hit()
	# Gone once its last car is out of the street, up in the sky
	var tail = point_at(lane, head - train_length)[0]
	if tail.y < origin.y - 80.0 or tail.x > origin.x + 1600.0:
		trains[lane].visible = false
		lane_lights[lane].default_color.a = 0.0
		lane = randi() % 2
		phase = Phase.WAIT
		phase_time = 0.0
		wait_time = randf_range(wait_min, wait_max)


# The point at distance s along a track, and the angle the track has there
func point_at(lane_index: int, s: float) -> Array:
	var points: PackedVector2Array = paths[lane_index]
	var lengths: PackedFloat32Array = path_lengths[lane_index]
	s = clamp(s, 0.0, lengths[lengths.size() - 1])
	for i in range(1, points.size()):
		if s <= lengths[i]:
			var t = (s - lengths[i - 1]) / max(lengths[i] - lengths[i - 1], 0.001)
			var direction = points[i] - points[i - 1]
			return [points[i - 1].lerp(points[i], t), direction.angle()]
	return [points[points.size() - 1], 0.0]


# Distance along a track of the point closest to p, and how far p is from it
func closest_on(lane_index: int, p: Vector2) -> Array:
	var points: PackedVector2Array = paths[lane_index]
	var lengths: PackedFloat32Array = path_lengths[lane_index]
	var best_s = 0.0
	var best_distance = INF
	for i in range(1, points.size()):
		var closest = Geometry2D.get_closest_point_to_segment(p, points[i - 1], points[i])
		var distance = closest.distance_to(p)
		if distance < best_distance:
			best_distance = distance
			best_s = lengths[i - 1] + closest.distance_to(points[i - 1])
	return [best_s, best_distance]


func distance_to_walk(lane_index: int, p: Vector2) -> float:
	var walk: PackedVector2Array = walks[lane_index]
	var best = INF
	for i in range(1, walk.size()):
		best = min(best, Geometry2D.get_closest_point_to_segment(p, walk[i - 1], walk[i]).distance_to(p))
	return best


func draw_train(drawing: Node2D, lane_index: int) -> void:
	if not drawing.visible or lane_index != lane:
		return
	var tex_w = float(TRAIN_TEXTURE.get_width())
	var tex_h = float(TRAIN_TEXTURE.get_height())
	var slice_tex = tex_w / SLICES
	var slice_len = train_length / SLICES
	var tint = Color(0.8, 0.8, 0.88)
	for i in SLICES:
		# Slice 0 is the front (the right end of the picture: the train goes to the right)
		var place = point_at(lane_index, head - (i + 0.5) * slice_len)
		drawing.draw_set_transform(place[0] - drawing.global_position, place[1], Vector2.ONE)
		var region = Rect2(tex_w - (i + 1) * slice_tex, 0, slice_tex, tex_h)
		drawing.draw_texture_rect_region(TRAIN_TEXTURE, Rect2(-slice_len / 2.0 - 0.5, -train_height, slice_len + 1.0, train_height), region, tint)
	drawing.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func check_hit() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.get("is_dying") == true:
		return
	var feet = Vector2(player.global_position.x, player.get_feet_y())
	# On that track, and somewhere along the train (measured along the train's route)
	if distance_to_walk(lane, feet) > ON_TRACK_DISTANCE:
		return
	var along = closest_on(lane, feet)[0]
	if along < head - train_length - 9.0 or along > head + 9.0:
		return
	if player.get("is_hidden") == true:
		player.stop_hide()
	if player.get("is_climbing") == true:
		player.stop_climb()
	hit_sound_player.stream = HIT_SOUNDS.pick_random()
	hit_sound_player.pitch_scale = randf_range(0.92, 1.05)
	hit_sound_player.play()
	player.die_from_instakill(1, "blunt")
