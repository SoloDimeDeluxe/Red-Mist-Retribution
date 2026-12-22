extends Area2D

# Simple enemy projectile: flies in a straight line, can't be blocked.
# The dash goes through it (Gebura is invulnerable while dashing); walls stop it.

var direction: int = 1
var speed: float = 200.0
var damage: int = 20
var max_distance: float = 700.0

var travelled: float = 0.0
var dodged_by_dash: bool = false
var reflected: bool = false        # parried: now it flies back and hits enemies


func _ready() -> void:
	add_to_group("projectiles")
	collision_layer = 0
	collision_mask = 1 | 16          # walls and floors (1) + Gebura's hurtbox (16)
	monitoring = true
	monitorable = false

	var shape = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = Vector2(10, 6)          # a bit smaller than it looks, so close dodges feel fair
	shape.shape = rect
	add_child(shape)

	# Looks: an orange diamond with a fading tail
	var tail = Line2D.new()
	tail.points = PackedVector2Array([Vector2(-direction * 18, 0), Vector2(0, 0)])
	tail.width = 4.0
	var tail_colors = Gradient.new()
	tail_colors.set_color(0, Color(1.0, 0.5, 0.15, 0.0))
	tail_colors.set_color(1, Color(1.0, 0.6, 0.2, 0.8))
	tail.gradient = tail_colors
	add_child(tail)

	var body = Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(8, 0), Vector2(0, -4), Vector2(-8, 0), Vector2(0, 4)])
	body.color = Color(1.0, 0.75, 0.3)
	add_child(body)

	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position.x += direction * speed * delta
	travelled += speed * delta
	if travelled >= max_distance:
		queue_free()
		return
	# Still overlapping Gebura (for example, the dash just ended inside it)
	for area in get_overlapping_areas():
		handle_area(area)


func _on_area_entered(area: Area2D) -> void:
	handle_area(area)


func handle_area(area: Area2D) -> void:
	var target = area.get_parent()
	# Sent back by a parry: it hits enemies (not Gebura)
	if reflected:
		if target.is_in_group("player") or not target.has_method("take_hit"):
			return
		target.take_hit(damage, direction, "pierce")
		queue_free()
		return
	if not target.is_in_group("player"):
		return
	# Already dodged: it passed through her, so it can't hit her anymore.
	# (Before, if the dash ended while the projectile was still inside her, it hit anyway.)
	if dodged_by_dash:
		return
	# Dashing through it: no damage, it keeps flying
	if target.is_dashing:
		if not dodged_by_dash:
			dodged_by_dash = true
			target.count_action("dash_dodge")
			target.spawn_floating_text("¡Esquivado!", Color(0.6, 0.9, 1.0))
			target.play_dodge_sound()
		return
	# Parry: it bounces back the way it came (a normal block still doesn't stop it)
	if target.has_method("try_parry_projectile") and target.try_parry_projectile(damage, direction):
		reflect()
		return
	target.take_hit(damage, direction, null, false, true, "pierce")   # projectiles are pierce damage
	queue_free()


func reflect() -> void:
	reflected = true
	direction = -direction
	speed *= 1.3
	travelled = 0.0
	collision_mask = 1 | 8           # walls and floors + enemy hurtboxes
	scale.x = -scale.x               # the tail now trails the other way
	modulate = Color(1.0, 0.35, 0.3) # red: it's Gebura's now


func _on_body_entered(body: Node2D) -> void:
	if body is StaticBody2D:
		queue_free()
