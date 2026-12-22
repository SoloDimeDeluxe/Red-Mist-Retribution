extends Node2D

# A W Corp train passing along a track painted in a background picture.
# Lives inside the background's TextureRect, scaled so its coordinates are the picture's own pixels.
# The track is a line from p_near to p_far (where the train's wheels touch). With depth_ratio > 1
# the far end is further away: the train gets smaller and slower as it goes, like in perspective.
# The train is drawn as a strip of thin slices that follow the track, cut where the track goes
# behind something (clip_min_x / clip_max_x).

var texture: Texture2D
var p_near: Vector2
var p_far: Vector2
var height_near: float = 100.0     # train height at the near end, in picture pixels
var depth_ratio: float = 1.0       # how much further the far end is (1 = flat, no perspective)
var clip_min_x: float = -99999.0
var clip_max_x: float = 99999.0
var tint: Color = Color(0.8, 0.8, 0.88)

var head: float = 0.0              # where the front of the train is, along the track (0 = p_near, 1 = p_far)
var train_length: float = 0.5      # in the same track units
var running: bool = false

const SLICES = 40


func setup(track: Dictionary, train_texture: Texture2D) -> void:
	texture = train_texture
	p_near = track["near"]
	p_far = track["far"]
	height_near = track["height"]
	depth_ratio = track.get("depth", 1.0)
	clip_min_x = track.get("clip_min_x", -99999.0)
	clip_max_x = track.get("clip_max_x", 99999.0)
	# Length on screen at the near end = texture length at that height; in track units that's divided
	# by how many pixels one track unit covers there (more in perspective: the near end is stretched)
	var length_px = texture.get_width() * height_near / float(texture.get_height())
	train_length = length_px / (p_near.distance_to(p_far) * depth_ratio)


func depth(s: float) -> float:
	return max(1.0 + (depth_ratio - 1.0) * s, 0.05)


# 0..1 position on screen between p_near and p_far for a point s along the track
func screen_t(s: float) -> float:
	if is_equal_approx(depth_ratio, 1.0):
		return s
	return (1.0 - 1.0 / depth(s)) / (1.0 - 1.0 / depth_ratio)


func track_point(s: float) -> Vector2:
	return p_near.lerp(p_far, screen_t(s))


func height_at(s: float) -> float:
	return height_near / depth(s)


# Track position where the picture's x equals the given value (the track always goes left to right)
func s_at_x(x: float) -> float:
	var low = -1.0 / max(depth_ratio - 1.0, 0.001) + 0.05 if depth_ratio > 1.0 else -50.0
	var high = 50.0
	if track_point(low).x > x:
		return low
	if track_point(high).x < x:
		return high
	for i in 40:
		var mid = (low + high) * 0.5
		if track_point(mid).x < x:
			low = mid
		else:
			high = mid
	return (low + high) * 0.5


# Start and end of the run: from the front showing up at the clip edge to the tail gone at the other one
func start_head() -> float:
	return s_at_x(max(clip_min_x, -400.0))


func end_head() -> float:
	return s_at_x(min(clip_max_x, 1800.0)) + train_length


func _draw() -> void:
	if not running or texture == null:
		return
	var tail = head - train_length
	var s_from = max(tail, s_at_x(clip_min_x))
	var s_to = min(head, s_at_x(clip_max_x))
	if depth_ratio > 1.0:
		s_from = max(s_from, -1.0 / (depth_ratio - 1.0) + 0.05)
	if s_to <= s_from:
		return
	var colors = PackedColorArray([tint, tint, tint, tint])
	var previous_bottom = track_point(s_from)
	var previous_u = (s_from - tail) / train_length
	for i in range(1, SLICES + 1):
		var s = lerp(s_from, s_to, float(i) / SLICES)
		var bottom = track_point(s)
		var u = (s - tail) / train_length
		var points = PackedVector2Array([
			previous_bottom - Vector2(0, height_at(lerp(s_from, s_to, float(i - 1) / SLICES))),
			bottom - Vector2(0, height_at(s)),
			bottom,
			previous_bottom])
		var uvs = PackedVector2Array([Vector2(previous_u, 0), Vector2(u, 0), Vector2(u, 1), Vector2(previous_u, 1)])
		draw_polygon(points, colors, uvs, texture)
		previous_bottom = bottom
		previous_u = u
