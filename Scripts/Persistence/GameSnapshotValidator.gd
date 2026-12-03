extends RefCounted
## Application boundary validation: no loader or UI mutation runs during preflight.
const Session = preload("res://Scripts/Hex/HexSession.gd")
const EQUIPMENT := [
	"head_equipment",
	"chest_equipment",
	"back_equipment",
	"feet_equipment",
	"hands_equipment",
	"main_weapon_equipment",
	"offhand_weapon_equipment"
]
const INTEGER_FIELDS := [
	"max_hp",
	"current_hp",
	"slot_number",
	"inventory_slots",
	"level",
	"experience",
	"xp_to_next_level",
	"speed",
	"physical_attack",
	"physical_defense",
	"magical_attack",
	"magical_defense"
]

static func validate(data: Variant, systems: Dictionary) -> bool:
	if not data is Dictionary:
		return false

	for key in ["alchemy", "hex", "shop", "hex_decks", "dialogs", "flags", "quests", "player"]:
		if not data.get(key) is Dictionary:
			return false

	return (
		valid_destination(data)
		and systems.alchemy.valid_collection(data.alchemy)
		and valid_story(data)
		and systems.quests.valid_quests(data.quests)
		and valid_player(data.player)
		and valid_companions(data.get("companions"))
		and valid_dialogs(data.dialogs, systems.dialogs)
		and valid_flags(data.flags, systems.flags)
		and valid_shop(data.shop, systems.shop)
		and valid_hex(data.hex, data.hex_decks, systems.alchemy.legacy_catalog_enabled)
		and (not systems.alchemy.legacy_catalog_enabled or valid_inventory(data.get("inventory")))
	)

static func valid_destination(data: Dictionary) -> bool:
	var path = data.get("player_scene")
	var point = data.get("player_position")

	return (
		path is String
		and path.begins_with("res://")
		and ResourceLoader.exists(path, "PackedScene")
		and point is Vector2
		and point.is_finite()
	)

static func valid_player(data: Dictionary) -> bool:
	for key in INTEGER_FIELDS:
		if not integer(data.get(key)):
			return false

	if not data.get("id") is String or not data.get("name") is String:
		return false

	for key in ["battle_scale", "xp_growth_rate"]:
		if not number(data.get(key)) or data[key] <= 0:
			return false

	if (
		data.max_hp < 1
		or data.current_hp > data.max_hp
		or data.level < 1
		or data.xp_to_next_level < 1
	):
		return false

	if (
		not resource_path(data.get("visual_scene"), "PackedScene")
		or not resource_path(data.get("portrait_texture"), "Texture2D")
	):
		return false

	if (
		not data.get("inventory") is Array
		or not data.inventory.all(func(path): return item_path(path))
	):
		return false

	return EQUIPMENT.all(func(key): return equipment_path(data.get(key, "")))

static func valid_companions(data: Variant) -> bool:
	if not data is Array:
		return false

	var ids := {}

	for entry in data:
		if (
			not entry is Dictionary
			or not entry.get("id") is String
			or entry.id.is_empty()
			or ids.has(entry.id)
		):
			return false

		if (
			not entry.get("name") is String
			or not entry.get("description") is String
			or not entry.get("hide_npc", true) is bool
		):
			return false

		var path = entry.get("resource_path")

		if not path is String or not path.begins_with("res://") or not ResourceLoader.exists(path):
			return false

		var definition = load(path)

		if not definition is AllyResource or definition.id != entry.id:
			return false

		ids[entry.id] = true

	return true

static func valid_dialogs(data: Dictionary, dialogs: Node) -> bool:
	if data.size() != dialogs.dialog_registry.size():
		return false

	for npc in data:
		if not dialogs.dialog_registry.has(npc) or not data[npc] is Dictionary:
			return false

		var definition: DialogResource = dialogs.dialog_registry[npc]

		if data[npc].size() != definition.entries.size():
			return false

		for id in data[npc]:
			if (
				not definition.entries.any(func(entry): return entry.id == id)
				or not integer(data[npc][id], DialogState.State.size() - 1)
			):
				return false

	return true

static func valid_flags(data: Dictionary, flags: Node) -> bool:
	var known: Dictionary = flags.save_flags()

	return (
		data.size() == known.size()
		and data.keys().all(func(key): return known.has(key) and data[key] is bool)
	)

static func valid_shop(data: Dictionary, shop: Node) -> bool:
	if data.get("version") != 1 or not data.get("collection") is Dictionary:
		return false

	return data.collection.keys().all(
		func(id):
			return (
				id is String
				and shop.valid_print(id, true)
				and integer(data.collection[id])
				and data.collection[id] > 0
			)
	)

static func valid_hex(match_data: Dictionary, decks: Dictionary, legacy_mode: bool) -> bool:
	if not legacy_mode:
		return true

	var candidate = Session.new()

	if not candidate.initialize():
		return false

	if not match_data.is_empty():
		if match_data.get("version") != 1 or not match_data.get("game") is Dictionary:
			return false

		if candidate.request({"op": "load", "game": match_data.game}).is_empty():
			return false

	if decks.is_empty():
		return true

	if (
		decks.get("version") != 1
		or not decks.get("active") is Array
		or not decks.get("decks") is Array
	):
		return false

	if not candidate.request({"op": "deckcheck", "cards": decks.active}).get("valid", false):
		return false

	var ids := {}

	for deck in decks.decks:
		if (
			not deck is Dictionary
			or not deck.get("id") is String
			or ids.has(deck.id)
			or not deck.get("name") is String
			or not deck.get("cards") is Array
		):
			return false

		if not candidate.request({"op": "deckcheck", "cards": deck.cards, "draft": true}).get(
			"valid", false
		):
			return false

		ids[deck.id] = true

	return true

static func valid_inventory(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != 3 or not data.get("slots") is Dictionary:
		return false

	if (
		not data.get("world_items") is Dictionary
		or not data.get("grid_order") is Array
		or not data.get("hotbar") is Array
	):
		return false

	if (
		data.hotbar.size() != 10
		or not data.hotbar.all(func(id): return id is String)
		or not data.grid_order.all(func(id): return id is String)
	):
		return false

	for key in data.slots:
		var entry = data.slots[key]

		if (
			not key is String
			or not key.is_valid_int()
			or int(key) < 0
			or int(key) > 4096
			or not entry is Dictionary
		):
			return false

		if (
			not item_path(entry.get("item_path"))
			or not integer(entry.get("quantity"))
			or entry.quantity < 1
		):
			return false

	for entry in data.world_items.values():
		if (
			not entry is Dictionary
			or not entry.get("position") is Array
			or entry.position.size() != 2
			or not entry.position.all(number)
		):
			return false

	return true

static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func integer(value: Variant, maximum := 2147483647) -> bool:
	return number(value) and value >= 0 and value <= maximum and value == int(value)

static func resource_path(value: Variant, type: String) -> bool:
	return value is String and value.begins_with("res://") and ResourceLoader.exists(value, type)

static func item_path(value: Variant) -> bool:
	return (
		value is String
		and value.begins_with("res://")
		and ResourceLoader.exists(value)
		and load(value) is ItemResource
	)

static func equipment_path(value: Variant) -> bool:
	return (
		value is String
		and (
			value.is_empty() or (ResourceLoader.exists(value) and load(value) is EquipmentResource)
		)
	)

static func valid_story(data: Dictionary) -> bool:
	var story = data.alchemy.get("story", {})

	if story.is_empty():
		return true

	if story.get("quests") != data.quests or story.get("flags") != data.flags:
		return false

	var progression: Dictionary = story.get("player_progress", {})

	return progression.keys().all(func(key): return data.player.get(key) == progression[key])
