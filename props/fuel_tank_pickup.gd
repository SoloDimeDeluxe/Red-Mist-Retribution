extends Node2D

# E.G.O. Gift: a Sweeper's fuel tank. A Sweeper that dies in the Mission 1 tunnel can drop it.
# It pops out of the body, lands on the floor and bobs there until Kali walks over it.
# Sprite: Limbus Company E.G.O Gift art (Project Moon), taken from Dante's Planner (dante-planner.com).
#
#     FuelTankPickup.spawn(parent, feet_position)

const TEXTURE = preload("res://assets/sprites/items/sweeper_fuel_tank.png")
const ITEM_ID = "sweeper_fuel_tank"
const HEIGHT = 20.0                    # on screen, in level px
const ITEM = {
	"id": ITEM_ID,
	"image": "res://assets/sprites/items/sweeper_fuel_tank.png",
	"name_es": "Regalo E.G.O.: Tanque de combustible",
	"name_en": "E.G.O. Gift: Fuel Tank",
	"desc_es": "El tanque de un Sweeper, todavía cargado. Equipado, tu dash se vuelve una estocada como el Trash Disposal (3 cargas, que se recargan matando Sweepers). Se podrá equipar más adelante.",
	"desc_en": "A Sweeper's tank, still full. Equipped, your dash becomes a thrust like the Trash Disposal (3 charges, refilled by killing Sweepers). It can be equipped later on.",
}

var sprite: Sprite2D
var floor_y: float = 0.0
var velocity: Vector2 = Vector2.ZERO
var landed: bool = false
var age: float = 0.0
var collected: bool = false


static func spawn(parent: Node, at: Vector2) -> Node2D:
	var tank = load("res://props/fuel_tank_pickup.gd").new()
	tank.position = at + Vector2(0, -20)
	tank.floor_y = at.y
	tank.velocity = Vector2(randf_range(-40.0, 40.0), -170.0)
	tank.z_index = 17                  # over the train: it's the reward, it must be seen
	parent.add_child(tank)
	return tank


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = Vector2.ONE * HEIGHT / float(TEXTURE.get_height())
	sprite.offset = Vector2(0, -TEXTURE.get_height() / 2.0)
	add_child(sprite)


func _process(delta: float) -> void:
	age += delta
	if not landed:
		velocity.y += 600.0 * delta
		position += velocity * delta
		sprite.rotation += delta * 8.0
		if position.y >= floor_y and velocity.y > 0.0:
			position.y = floor_y
			landed = true
			sprite.rotation = 0.0
		return
	# Bobbing and a soft red glow so it stands out
	sprite.position.y = sin(age * 3.0) * 2.0 - 2.0
	sprite.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.3, 0.8, 0.8), 0.5 + 0.5 * sin(age * 5.0))
	var player = get_tree().get_first_node_in_group("player")
	if collected or player == null or player.get("is_dying") == true:
		return
	var feet = player.get_feet_y()
	if abs(player.global_position.x - global_position.x) < 14.0 and abs(feet - global_position.y) < 28.0:
		collect()


func collect() -> void:
	collected = true
	Inventory.add(ITEM_ID)
	visible = false
	await ItemPopup.show_item(get_tree(), ITEM)
	queue_free()
