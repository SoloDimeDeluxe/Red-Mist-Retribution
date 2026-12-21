class_name Inventory
extends RefCounted

# Key items Gebura has collected (licenses, keys, documents...).
# Static, so any script can do Inventory.add("id") / Inventory.has("id").
# When the save system exists, this list gets saved with the rest of the game.

static var items: Array = []


static func add(item_id: String) -> void:
	if not items.has(item_id):
		items.append(item_id)


static func has(item_id: String) -> bool:
	return items.has(item_id)
