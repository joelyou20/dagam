extends Node
## Card impressions and their physical sources share one atomic save.
signal changed
signal world_changed
signal state_restored
signal transformed(card: Dictionary, definition: Dictionary)

const Activities = preload("res://Scripts/Progression/WorldActivities.gd")
const Catalog = preload("res://Scripts/Content/ContentCatalog.gd")
const Validation = preload("res://Scripts/Alchemy/CollectionValidation.gd")
const Story = preload("res://Scripts/Progression/StorySnapshot.gd")
const Wildlife = preload("res://Scripts/Alchemy/ItemWildlife.gd")
const Ledger = preload("res://Scripts/Alchemy/WorldLedger.gd")
const Decks = preload("res://Scripts/Hex/CollectionDeck.gd")
const Progress = preload("res://Scripts/World/WorldProgress.gd")
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
var catalog = Catalog.new()
var ledger = Ledger.new()
var progress = Progress.new()
var farming = preload("res://Scripts/Farming/FarmingSystem.gd").new()
var region: Resource = preload("res://Resources/Alchemy/meadow_region.tres")
var deck = Decks.new()

var legacy_catalog_enabled := false
var save_path := "user://dagam-cards-v4.json"
var cards: Dictionary = {}
var items: Dictionary = {}
var wildlife: Dictionary = {"rolls": {}}
var collection: Dictionary = {}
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
	items = catalog.item_snapshots()

	load_collection({}, false)

	if FileAccess.file_exists(save_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(save_path))

		if saved is Dictionary:
			load_collection(saved, false)

	_record_encounters()

func eligible_cards(item_id: String) -> Array:
	var card := card_for_item(item_id)

	return [] if card.is_empty() else [card]

func card_for_item(item_id: String) -> Dictionary:
	return catalog.card_for_item(item_id)

func transform(instance_id: String, item_id: String) -> Dictionary:
	if instance_id.is_empty() or consumed.has(instance_id) or not items.has(item_id):
		return {"ok": false, "message": "This item is no longer available."}

	if InteractionHandler.is_blocked():
		return {"ok": false, "message": "Finish your current interaction first."}

	var result := transact(ledger.capture.bind(instance_id, item_id, self), false)

	if result.ok:
		transformed.emit(result.card, items[item_id])

	return result

func grant_resource(item: ItemResource, amount := 1) -> bool:
	if item == null or amount < 1 or not cards.has(item.collection_card_id):
		return false

	var card: Dictionary = cards[item.collection_card_id]

	return transact(func(): return {"ok": ledger.grant(card.item_id, amount, self)}).ok

func quantity(card_id: String) -> int:
	return int(collection.get(card_id, 0))

func card_known(card_id: String) -> bool:
	return quantity(card_id) > 0 or discoveries.values().any(func(ids): return card_id in ids)

func save_collection() -> Dictionary:
	return {
		"version": 5,
		"story": Story.capture(),
		"decks": deck.save(),
		"quick_slots": quick_slots.duplicate(),
		"farm": farming.plots.duplicate(true),
		"wildlife": wildlife.duplicate(true),
		"collection": collection.duplicate(true),
		"consumed": consumed.duplicate(true),
		"discoveries": discoveries.duplicate(true),
		"seen_items": seen_items.duplicate(true),
		"objects": ledger.objects.duplicate(true),
		"progress": progress.state.duplicate(true)
	}

func load_collection(data: Dictionary, persist := true) -> bool:
	if data.is_empty():
		var defaults = Decks.new()

		data = {
			"version": 5,
			"decks": defaults.save(),
			"quick_slots": ["", "IT-010", "", "", "", "", "", "", "", ""],
			"farm": {},
			"progress": Progress.fresh(),
			"wildlife": {"rolls": {}},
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

	wildlife = data.wildlife.duplicate(true)
	collection = data.collection.duplicate(true)
	quick_slots.assign(data.quick_slots)
	consumed = data.consumed.duplicate(true)
	discoveries = data.discoveries.duplicate(true)
	seen_items = data.seen_items.duplicate(true)
	ledger.restore(data, self)
	progress.state = data.progress.duplicate(true)
	farming.plots = data.farm.duplicate(true)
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
	reconcile_farm_quest()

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
	if HexManager.is_battle_open():
		return {"ok": false, "message": "Finish your battle first."}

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

func seed_wildlife(scene: String) -> void:
	var spawner = Wildlife

	if not spawner.needs_seed(self, scene):
		return

	var result := transact(func(): return spawner.seed(self, scene), false)

	if result.ok and result.spawned > 0:
		state_restored.emit()

func farm_action(action: String) -> Dictionary:
	var actions := Activities.commands(
		region,
		progress.state.flags,
		_advance_day,
		func(): return region.delivery.complete(self, progress.state.flags),
		func(): return region.puzzle.claim(self, progress.state.flags)
	)

	if not actions.has(action):
		return {"ok": false, "message": "Unknown interaction."}

	var result := transact(actions[action])

	if result.ok:
		reconcile_farm_quest()

	return result

func harvest_crop(id: String) -> Dictionary:
	var result := transact(func(): return farming.harvest(id, self), false)

	if result.ok and result.has("card"):
		transformed.emit(result.card, items[result.card.item_id])

	return result

func _advance_day() -> Dictionary:
	for object in ledger.objects.values():
		if (
			object.state == "physical"
			and (object.get("generation_day", 0) > 0 or object.get("wildlife", false))
			and not object.get("placed", false)
		):
			object.state = "spent"

	progress.state.day += 1
	load("res://Scripts/World/WorldHistory.gd").compact(
		ledger.objects, wildlife.rolls, progress.state.day
	)
	Stamina.new(progress.state).reset_day()

	return {"ok": true}

func reconcile_farm_quest() -> void:
	if not legacy_catalog_enabled:
		Activities.reconcile(
			region,
			progress.state.flags,
			QuestManager.accept_quest_id,
			QuestManager.validate_active_quest_objectives
		)

func eat(definition: String) -> Dictionary:
	return transact(func(): return Stamina.new(progress.state).eat(definition, self))

func item_seen(item_id: String) -> bool:
	return seen_items.has(item_id) or card_known(card_for_item(item_id).get("id", ""))

func _record_encounters() -> void:
	for object in ledger.objects.values():
		if (
			object.state == "card"
			or (object.get("placed", false) and not object.get("farm_obstacle", false))
		):
			seen_items[object.item] = true

	for item_id in consumed.values():
		seen_items[item_id] = true

	for item_id in discoveries:
		seen_items[item_id] = true

func _valid_data(data: Dictionary) -> bool:
	return Validation.new(cards, items, deck, ledger, progress, farming).valid(data)
