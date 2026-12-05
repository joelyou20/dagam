extends Node
## Card impressions and their physical sources share one atomic save.
signal changed
signal world_changed
signal state_restored
signal transformed(card: Dictionary, source_metadata: Dictionary)

const Activities = preload("res://Scripts/Progression/ZoneActivities.gd")
const Catalog = preload("res://Scripts/Content/CardCatalog.gd")
const Validation = preload("res://Scripts/Alchemy/CollectionValidation.gd")
const Story = preload("res://Scripts/Progression/StorySnapshot.gd")
const SpriteFactory = preload("res://Scripts/World/Sprites/WorldSpriteFactory.gd")
const ObjectState = preload("res://Scripts/Alchemy/WorldObjectState.gd")
const CollectionState = preload("res://Scripts/Alchemy/CardCollectionState.gd")
const Decks = preload("res://Scripts/Hex/CollectionDeck.gd")
const Progress = preload("res://Scripts/World/WorldProgress.gd")
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
var catalog = Catalog.new()
var world_objects := ObjectState.new()
var card_collection := CollectionState.new()
var progress = Progress.new()
var item_delivery: ItemDelivery = preload("res://Resources/Quests/Deliveries/meadow_delivery.tres")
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

func _ready() -> void:
	random.randomize()
	QuestManager.configure_transactions(transact, func(reward): return reward.grant(self))
	call_deferred("_create_toast")

	if not catalog.load_catalog():
		push_error("Invalid content catalog: " + str(catalog.errors))

		return

	cards = catalog.card_snapshots()
	items = catalog.source_snapshots()

	load_collection({}, false)

	if FileAccess.file_exists(save_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(save_path))

		if saved is Dictionary:
			load_collection(saved, false)

	_record_encounters()

func card_for_item(item_id: String) -> Dictionary:
	return catalog.card_for_item(item_id)

func transform(instance_id: String, item_id: String) -> Dictionary:
	if instance_id.is_empty() or consumed.has(instance_id) or not items.has(item_id):
		return {"ok": false, "message": "This item is no longer available."}

	if InteractionHandler.is_blocked():
		return {"ok": false, "message": "Finish your current interaction first."}

	var result := transact(_study_source.bind(instance_id, item_id), false)

	if result.ok:
		transformed.emit(result.card, items[item_id])

	return result

func _study_source(instance_id: String, item_id: String) -> Dictionary:
	var error := world_objects.study_error(instance_id, item_id)

	if not error.is_empty():
		return {"ok": false, "message": error}

	if progress.state.stamina < Stamina.TRANSFORM_COST:
		return {"ok": false, "message": "Not enough stamina to transform. Sleep or eat to recover."}

	var card := card_for_item(item_id)

	if card.is_empty():
		return {"ok": false, "message": "This object has no matching card yet."}

	Stamina.new(progress.state).spend_transform()
	world_objects.mark_studied(instance_id, item_id)
	grant_cards_for_object(item_id, 1)

	return {"ok": true, "card": card, "object": instance_id}


## Used by actions already running in a transaction.

func grant_cards_for_object(item_id: String, amount: int) -> bool:
	var card := card_for_item(item_id)

	if card.is_empty() or amount < 0:
		return false

	for index in range(amount):
		progress.state.serial += 1
		var id := "card/grant/%d" % int(progress.state.serial)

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

func materialize_card(id: String, point: Vector2, scene: String) -> Dictionary:
	var copy := card_collection.take_copy(id)

	if copy.is_empty():
		return {"ok": false, "message": "This object is not in your collection."}

	world_objects.place_object(copy, point, scene)
	consumed.erase(id)

	return {"ok": true, "object": id}

func grant_resource(item: CardResource, amount := 1) -> bool:
	if item == null or amount < 1 or not cards.has(item.id):
		return false

	var card: Dictionary = cards[item.id]

	return transact(func(): return {"ok": grant_cards_for_object(card.item_id, amount)}).ok

func quantity(card_id: String) -> int:
	return card_collection.quantity(card_id)

func card_known(card_id: String) -> bool:
	return quantity(card_id) > 0 or discoveries.values().any(func(ids): return card_id in ids)

func save_collection() -> Dictionary:
	return {
		"version": 8,
		"story": Story.capture(),
		"decks": deck.save(),
		"quick_slots": quick_slots.duplicate(),
		"sprite_spawn_history": sprite_spawn_history.duplicate(true),
		"collection": card_collection.counts_snapshot(),
		"consumed": consumed.duplicate(true),
		"discoveries": discoveries.duplicate(true),
		"seen_items": seen_items.duplicate(true),
		"objects": _saved_object_records(),
		"progress": progress.state.duplicate(true)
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
		var record: Dictionary = saved_records[id]

		if record.state == "card":
			copies[id] = record
		else:
			objects[id] = record.duplicate(true)

	world_objects.records = objects
	card_collection.restore(copies)

func load_collection(data: Dictionary, persist := true) -> bool:
	if data.is_empty():
		var defaults = Decks.new()

		data = {
			"version": 8,
			"decks": defaults.save(),
			"quick_slots": ["", "IT-010", "", "", "", "", "", "", "", ""],
			"progress": Progress.fresh(),
			"sprite_spawn_history": {"rolls": {}},
			"collection": {},
			"consumed": {},
			"discoveries": {},
			"seen_items": {},
			"objects": {}
		}

		var seed_card := card_for_item("carrot-seeds")

		for index in range(6):
			var id := "starter/seed/%d" % index

			data.objects[id] = {
				"id": id,
				"item": "carrot-seeds",
				"state": "card",
				"card": seed_card.id,
				"position": [],
				"scene": ""
			}

		data.collection[seed_card.id] = 6
		data.discoveries["carrot-seeds"] = [seed_card.id]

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
	consumed = data.consumed.duplicate(true)
	discoveries = data.discoveries.duplicate(true)
	seen_items = data.seen_items.duplicate(true)
	_restore_object_records(data.objects)
	progress.state = data.progress.duplicate(true)
	deck.restore(data.decks)

	if data.has("story"):
		Story.restore(data.story)

	_record_encounters()

	if notify:
		changed.emit()
		state_restored.emit()

	return true

func _persist() -> bool:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)

	if file == null:
		return false

	file.store_string(JSON.stringify(save_collection()))
	file.flush()
	var error := file.get_error()

	file.close()

	if error != OK:
		return false

	return (
		DirAccess.rename_absolute(
			ProjectSettings.globalize_path(save_path + ".tmp"),
			ProjectSettings.globalize_path(save_path)
		)
		== OK
	)

func sprite(item_id: String) -> AtlasTexture:
	return catalog.sprite(item_id)

func _create_toast() -> void:
	add_child(load("res://Scripts/Alchemy/AlchemyToast.gd").new())
	reconcile_world_quests()

func mark_seen(item_id: String) -> void:
	if seen_items.has(item_id):
		return

	transact(
		func():
			seen_items[item_id] = true

			return {"ok": true},
		false
	)

func transact(action: Callable, refresh_world := true) -> Dictionary:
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
		transact(
			func():
				quick_slots[index] = card_id

				return {"ok": true},
			false
		)
		. ok
	)

func world_action(action: String) -> Dictionary:
	var actions := Activities.commands(
		item_delivery,
		FlagManager,
		_advance_day,
		func(): return item_delivery.complete(self, FlagManager)
	)

	if not actions.has(action):
		return {"ok": false, "message": "Unknown interaction."}

	var result := transact(actions[action])

	if result.ok:
		reconcile_world_quests()

	return result

func _advance_day() -> Dictionary:
	world_objects.expire_daily_objects()

	progress.state.day += 1
	load("res://Scripts/World/WorldHistory.gd").compact(
		world_objects.records, sprite_spawn_history.rolls, progress.state.day
	)
	Stamina.new(progress.state).reset_day()

	return {"ok": true}

func reconcile_world_quests() -> void:
	Activities.reconcile(
		item_delivery,
		FlagManager,
		QuestManager.accept_quest_id,
		QuestManager.validate_active_quest_objectives
	)

func consume_food(card: CardResource) -> Dictionary:
	return Stamina.new(progress.state).eat(card, func(): return spend_cards(card.id))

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
	return Validation.new(cards, items, deck, progress, SpriteFactory.sprite_resources()).valid(
		data
	)
