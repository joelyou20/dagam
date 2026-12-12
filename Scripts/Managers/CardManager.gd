extends Node
## Card impressions and their physical sources share one atomic save.
signal changed
signal world_changed
signal state_restored
signal inscribed(card: Dictionary, source_metadata: Dictionary)

const SaveFile = preload("res://Scripts/Utils/AtomicSaveFile.gd")
const Catalog = preload("res://Scripts/Cards/CardCatalog.gd")
const Validation = preload("res://Scripts/Cards/CollectionValidation.gd")
const Story = preload("res://Scripts/Managers/StorySnapshot.gd")
const SpriteFactory = preload("res://Scripts/Sprites/WorldSpriteFactory.gd")
const ObjectState = preload("res://Scripts/World/WorldObjectState.gd")
const CollectionState = preload("res://Scripts/Cards/CardCollectionState.gd")
const Decks = preload("res://Scripts/Battle/CollectionDeck.gd")
const Stamina = preload("res://Scripts/Player/PlayerStamina.gd")
var catalog = Catalog.new()
var world_objects := ObjectState.new()
var card_collection := CollectionState.new()
var blank_cards := BlankCardInventory.new()
var inscribed_item_types: Dictionary = {}
var deck = Decks.new()

var save_path := "user://dagam-cards-v8.json"
var cards: Dictionary = {}
var items: Dictionary = {}
var sprite_spawn_history: Dictionary = {"rolls": {}}
var quick_slots: Array[String] = ["", "", "", "", "", "", "", "", "", ""]
var consumed: Dictionary = {}
var discoveries: Dictionary = {}
var seen_items: Dictionary = {}
var random := RandomNumberGenerator.new()
var _card_serial := 0

func _ready() -> void:
	random.randomize()

	if not catalog.load_catalog():
		push_error("Invalid content catalog: " + str(catalog.errors))

		return

	cards = catalog.card_snapshots()
	items = catalog.source_snapshots()

	load_collection({}, false)

	if GameStateManager.uses_legacy_collection_save() and FileAccess.file_exists(save_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(save_path))

		if saved is Dictionary:
			load_collection(saved, false)

	_record_encounters()

func card_for_item(item_id: String) -> Dictionary:
	return catalog.card_for_item(item_id)

func inscribe(instance_id: String, item_id: String) -> Dictionary:
	if instance_id.is_empty() or consumed.has(instance_id) or not items.has(item_id):
		return {"ok": false, "message": "This item is no longer available."}

	if InteractionHandler.is_blocked():
		return {"ok": false, "message": "Finish your current interaction first."}

	var result := apply_and_save(_inscribe_source.bind(instance_id, item_id), false)

	if result.ok:
		QuestManager.validate_active_quest_objectives()
		inscribed.emit(result.card, items[item_id])

	return result

func _inscribe_source(instance_id: String, item_id: String) -> Dictionary:
	var error := world_objects.inscription_error(instance_id, item_id)

	if not error.is_empty():
		return {"ok": false, "message": error}

	if PlayerManager.player.stamina < Stamina.INSCRIPTION_COST:
		return {"ok": false, "message": "Not enough stamina to inscribe. Sleep or eat to recover."}

	if blank_cards.quantity(BlankCardInventory.basic()) == 0:
		return {"ok": false, "reason": "missing_blank"}

	var card := card_for_item(item_id)

	if card.is_empty():
		return {"ok": false, "message": "This object has no matching card yet."}

	if not (
		blank_cards.spend(BlankCardInventory.basic())
		and Stamina.new(PlayerManager.player).spend_inscription()
		and grant_cards_for_object(item_id, 1)
	):
		return {"ok": false, "message": "Unable to inscribe this item."}

	world_objects.mark_inscribed(instance_id, item_id)
	inscribed_item_types[item_id] = true

	return {"ok": true, "card": card, "object": instance_id}


## Used by actions already running in a transaction.

func grant_cards_for_object(item_id: String, amount: int) -> bool:
	var card := card_for_item(item_id)

	if card.is_empty() or amount < 0:
		return false

	for index in range(amount):
		_card_serial += 1
		var id := "card/grant/%d" % int(_card_serial)

		card_collection.add_copy(
			{
				"id": id,
				"item": item_id,
				"state": "card",
				"card": card.id,
				"position": [],
				"scene": ""
			}
		)

	discoveries[item_id] = [card.id]
	seen_items[item_id] = true

	return true


## Used by actions already running in a transaction.

func spend_cards(card_id: String, amount := 1) -> bool:
	var spent := card_collection.take_copies(card_id, amount)

	if spent.is_empty():
		return false

	world_objects.remember_spent_objects(spent)

	return true


## Transfers an owned copy into the zone during a world action transaction.

func evoke_card(id: String, point: Vector2, scene: String) -> Dictionary:
	var copy := card_collection.take_copy(id)

	if copy.is_empty():
		return {"ok": false, "message": "This object is not in your collection."}

	world_objects.evoke_object(copy, point, scene)
	consumed.erase(id)

	return {"ok": true, "object": id}

func grant_resource(item: CardResource, amount := 1) -> bool:
	if item == null or amount < 1 or not cards.has(item.id):
		return false

	var card: Dictionary = cards[item.id]

	return apply_and_save(func(): return {"ok": grant_cards_for_object(card.item_id, amount)}).ok

func has_card(id: String) -> bool:
	return cards.has(id)

func quantity(card_id: String) -> int:
	return card_collection.quantity(card_id)

func card_known(card_id: String) -> bool:
	return quantity(card_id) > 0 or discoveries.values().any(func(ids): return card_id in ids)

func save_collection() -> Dictionary:
	return collection_snapshot().merged({"story": Story.capture()})

func _starting_collection_snapshot() -> Dictionary:
	return {
		"version": 8,
		"decks": Decks.new().save(),
		"quick_slots": ["", "", "", "", "", "", "", "", "", ""],
		"progress":
		{"day": 1, "serial": 0, "stamina": PlayerManager.player.max_stamina, "food_restored": 0},
		"sprite_spawn_history": {"rolls": {}},
		"collection": {},
		"blank_cards": {},
		"inscribed_item_types": {},
		"consumed": {},
		"discoveries": {},
		"seen_items": {},
		"objects": {}
	}

func collection_snapshot(fresh := false) -> Dictionary:
	if fresh:
		return _starting_collection_snapshot()

	return {
		"version": 8,
		"decks": deck.save(),
		"quick_slots": quick_slots.duplicate(),
		"sprite_spawn_history": sprite_spawn_history.duplicate(true),
		"collection": card_collection.counts_snapshot(),
		"blank_cards": blank_cards.snapshot(),
		"inscribed_item_types": inscribed_item_types.duplicate(),
		"consumed": consumed.duplicate(true),
		"discoveries": discoveries.duplicate(true),
		"seen_items": seen_items.duplicate(true),
		"objects": _saved_object_records(),
		"progress": PlayerManager.stamina_snapshot().merged({"serial": _card_serial})
	}


## The save format stores world objects and card copies in the same table.

func _saved_object_records() -> Dictionary:
	var records := world_objects.records.duplicate(true)

	records.merge(card_collection.copies_snapshot())

	return records

func _restore_object_records(saved_records: Dictionary) -> void:
	var objects := {}
	var copies := {}

	for id in saved_records:
		var record: Dictionary = saved_records[id].duplicate(true)

		# Version 8 saves used this name for the same grid dimensions.

		if record.has("footprint"):
			if not record.has("size_in_cells"):
				record.size_in_cells = record["footprint"]

			record.erase("footprint")

		if record.has("studied"):
			if not record.has("inscribed"):
				record.inscribed = record.studied

			record.erase("studied")

		if record.state == "card":
			copies[id] = record
		else:
			objects[id] = record

	world_objects.records = objects
	card_collection.restore(copies)

func load_collection(data: Dictionary, persist := true) -> bool:
	if data.is_empty():
		data = _starting_collection_snapshot()

	if not _valid_data(data):
		return false

	var previous := save_collection()

	restore_snapshot(data, false)

	if persist and not _persist():
		restore_snapshot(previous, false)

		return false

	changed.emit()
	state_restored.emit()

	return true

func valid_collection(data: Variant) -> bool:
	return data is Dictionary and _valid_data(data)

func restore_snapshot(data: Dictionary, notify := false) -> bool:
	if not _valid_data(data):
		return false

	sprite_spawn_history = data.sprite_spawn_history.duplicate(true)
	quick_slots.assign(data.quick_slots)
	blank_cards.restore(data.get("blank_cards", {}))
	inscribed_item_types = data.get("inscribed_item_types", {}).duplicate()
	consumed = data.consumed.duplicate(true)
	discoveries = data.discoveries.duplicate(true)
	seen_items = data.seen_items.duplicate(true)
	_restore_object_records(data.objects)
	PlayerManager.restore_stamina(data.progress)
	_card_serial = int(data.progress.serial)
	deck.restore(data.decks)

	if data.has("story"):
		Story.restore(data.story)

	_record_encounters()

	if notify:
		changed.emit()
		state_restored.emit()

	return true

func _persist() -> bool:
	if not GameStateManager.uses_legacy_collection_save():
		return true

	return SaveFile.write_text(save_path, JSON.stringify(save_collection()))

func sprite(item_id: String) -> AtlasTexture:
	return catalog.sprite(item_id)

func mark_seen(item_id: String) -> void:
	if seen_items.has(item_id):
		return

	apply_and_save(
		func():
			seen_items[item_id] = true

			return {"ok": true},
		false
	)

func apply_and_save(action: Callable, refresh_world := true) -> Dictionary:
	var previous := save_collection()
	var result: Dictionary = action.call()

	if result.ok:
		_record_encounters()

	if not result.ok or not _persist():
		restore_snapshot(previous, false)

		return (
			result
			if not result.ok
			else {"ok": false, "message": "Could not save. Your items were kept."}
		)

	changed.emit()

	if refresh_world:
		world_changed.emit()

	return result

func pin_quick_slot(index: int, card_id: String) -> bool:
	if index < 0 or index >= 10 or (not card_id.is_empty() and not cards.has(card_id)):
		return false

	return (
		apply_and_save(
			func():
				quick_slots[index] = card_id

				return {"ok": true},
			false
		)
		. ok
	)

func expire_zone_sources(day: int) -> void:
	world_objects.expire_daily_objects()
	world_objects.discard_expired_records(day)
	WorldSpriteSpawner.discard_expired_rolls(sprite_spawn_history.rolls, day)

func item_seen(item_id: String) -> bool:
	return seen_items.has(item_id) or card_known(card_for_item(item_id).get("id", ""))

func _record_encounters() -> void:
	for object in world_objects.records.values():
		if object.get("placed", false):
			seen_items[object.item] = true

	for item_id in card_collection.owned_object_keys():
		seen_items[item_id] = true

	for item_id in consumed.values():
		seen_items[item_id] = true

	for item_id in discoveries:
		seen_items[item_id] = true

func _valid_data(data: Dictionary) -> bool:
	return (
		Validation
		. new(cards, items, deck, PlayerManager.player, SpriteFactory.sprite_resources())
		. valid(data)
	)
