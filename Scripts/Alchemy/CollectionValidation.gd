extends RefCounted
const ObjectState = preload("res://Scripts/Alchemy/WorldObjectState.gd")
const Story = preload("res://Scripts/Progression/StorySnapshot.gd")
var cards: Dictionary
var items: Dictionary
var deck: RefCounted
var player_limits: PlayerResource
var _spawnable_sprite_keys: Dictionary = {}

func _init(
	cards_by_id: Dictionary,
	card_resources: Dictionary,
	decks: RefCounted,
	player: PlayerResource,
	sprite_resources: Array[WorldSpriteResource]
) -> void:
	cards = cards_by_id
	items = card_resources
	deck = decks
	player_limits = player

	for sprite in sprite_resources:
		_spawnable_sprite_keys[sprite.sprite_key] = true

func eligible_cards(item_id: String) -> Array:
	var card: Dictionary = cards.get(items.get(item_id, {}).get("card_id", ""), {})

	return [] if card.is_empty() else [card]

func valid(data: Dictionary) -> bool:
	if data.get("version") != 8 or not _valid_quick_slots(data.get("quick_slots")):
		return false

	if data.has("story") and not Story.valid(data.story):
		return false

	for key in ["collection", "consumed", "discoveries", "seen_items", "sprite_spawn_history"]:
		if not data.get(key) is Dictionary:
			return false

	return (
		_valid_counts(data)
		and _valid_seen(data.get("seen_items", {}))
		and _valid_seen(data.get("inscribed_item_types", {}))
		and BlankCardInventory.valid_snapshot(data.get("blank_cards", {}))
		and _valid_sprite_spawn_history(data.sprite_spawn_history)
		and _valid_discoveries(data)
		and deck.valid_library(data.get("decks"), func(id): return cards.has(id))
		and _valid_object_records(data)
		and _valid_spawned_sprites(data.objects)
		and _valid_progress(data.get("progress"))
	)

func _valid_quick_slots(data: Variant) -> bool:
	return (
		data is Array
		and data.size() == 10
		and data.all(func(id): return id is String and (id.is_empty() or cards.has(id)))
	)

func _valid_sprite_spawn_history(data: Dictionary) -> bool:
	if not data.get("rolls") is Dictionary:
		return false

	for roll in data.rolls.values():
		if not (roll is int or roll is float):
			return false

		if not is_finite(float(roll)) or roll < 0 or roll >= 1:
			return false

	return true

func _valid_object_records(data: Dictionary) -> bool:
	if not data.get("objects") is Dictionary:
		return false

	var counts := {}

	for id in data.objects:
		var record = data.objects[id]

		if not ObjectState.is_valid_record(id, record, items):
			return false

		if record.state == "card":
			counts[record.card] = int(counts.get(record.card, 0)) + 1

	return (
		counts.size() == data.collection.size()
		and counts.keys().all(func(id): return counts[id] == int(data.collection.get(id, -1)))
	)

func _valid_spawned_sprites(objects: Dictionary) -> bool:
	for object in objects.values():
		if object.get("spawned_sprite", false) and not _spawnable_sprite_keys.has(object.item):
			return false

	return true

func _valid_discoveries(data: Dictionary) -> bool:
	for item_id in data.discoveries:
		if not items.has(item_id) or not data.discoveries[item_id] is Array:
			return false

		var eligible := eligible_cards(item_id).map(func(card): return card.id)

		for id in data.discoveries[item_id]:
			if not id in eligible:
				return false

	return true

func _valid_seen(data: Variant) -> bool:
	if not data is Dictionary:
		return false

	return data.keys().all(func(id): return items.has(id) and data[id] is bool and data[id])

func _valid_counts(data: Dictionary) -> bool:
	for id in data.collection:
		var count = data.collection[id]

		if not cards.has(id) or not (count is int or count is float):
			return false

		if not is_finite(float(count)) or count <= 0 or float(count) != float(int(count)):
			return false

	for id in data.consumed:
		if not id is String or id.is_empty() or not items.has(data.consumed[id]):
			return false

	return true

func _valid_progress(data: Variant) -> bool:
	if not data is Dictionary:
		return false

	for key in ["day", "serial", "stamina", "food_restored"]:
		var number = data.get(key)

		if (
			not (number is int or number is float)
			or not is_finite(float(number))
			or number < 0
			or number != int(number)
		):
			return false

	return (
		data.day >= 1
		and data.stamina <= player_limits.max_stamina
		and data.food_restored <= player_limits.food_daily_cap
	)
