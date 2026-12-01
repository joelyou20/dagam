extends Node
## Active collection and once-only world conversions share one atomic save.
signal changed
signal state_restored
signal transformed(card: Dictionary, definition: Dictionary)

const DATA := "res://Resources/Alchemy/catalog.json"

const Wildlife = preload("res://Scripts/Alchemy/ItemWildlife.gd")
const Ledger = preload("res://Scripts/Alchemy/WorldLedger.gd")
const Decks = preload("res://Scripts/Hex/CollectionDeck.gd")
const Progress = preload("res://Scripts/World/WorldProgress.gd")
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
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
	call_deferred("_create_toast")
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA))

	for card in data.cards:
		cards[card.id] = card

	for definition in data.items:
		items[definition.id] = definition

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
	return cards.get(items.get(item_id, {}).get("card_id", ""), {})

func transform(instance_id: String, item_id: String) -> Dictionary:
	if instance_id.is_empty() or consumed.has(instance_id) or not items.has(item_id):
		return {"ok": false, "message": "This item is no longer available."}

	if InteractionHandler.is_blocked():
		return {"ok": false, "message": "Finish your current interaction first."}

	var result := transact(_capture_and_spawn.bind(instance_id, item_id), false)

	if result.ok:
		transformed.emit(result.card, items[item_id])

	return result

func _capture_and_spawn(instance_id: String, item_id: String) -> Dictionary:
	var captured: Dictionary = ledger.capture(instance_id, item_id, self)

	if captured.ok:
		Wildlife.pickup(self, ledger.objects[instance_id])

	return captured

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
		"version": 4,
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
			"version": 4,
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

	_record_encounters()

	if persist and not _persist():
		wildlife = previous.wildlife
		collection = previous.collection
		quick_slots.assign(previous.quick_slots)
		consumed = previous.consumed
		discoveries = previous.discoveries
		seen_items = previous.seen_items
		ledger.restore(previous, self)
		progress.state = previous.progress
		farming.plots = previous.farm
		deck.restore(previous.decks)

		return false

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
	var texture := AtlasTexture.new()

	texture.atlas = load("res://Assets/Sprites/MeadowPixel/items.png")
	var size := texture.atlas.get_width() / 4.0
	var index: int = items[item_id].sprite

	texture.region = Rect2((index % 4) * size, floori(index / 4.0) * size, size, size)

	return texture

func _create_toast() -> void:
	add_child(load("res://Scripts/Alchemy/AlchemyToast.gd").new())
	reconcile_farm_quest()

func _valid_data(data: Dictionary) -> bool:
	if data.get("version") != 4 or not _valid_quick_slots(data.get("quick_slots")):
		return false

	for key in ["collection", "consumed", "discoveries", "seen_items", "wildlife"]:
		if not data.get(key) is Dictionary:
			return false

	for id in data.collection:
		var count = data.collection[id]

		if not cards.has(id) or not (count is int or count is float):
			return false

		if count <= 0 or float(count) != float(int(count)):
			return false

	for id in data.consumed:
		if not id is String or id.is_empty() or not items.has(data.consumed[id]):
			return false

	return (
		_valid_seen(data.get("seen_items", {}))
		and _valid_wildlife(data.wildlife)
		and _valid_discoveries(data)
		and deck.valid_library(data.get("decks"), self)
		and ledger.valid(data, self)
		and progress.valid(data.get("progress"))
		and farming.valid(data.get("farm"), int(data.progress.day))
	)

func _valid_quick_slots(data: Variant) -> bool:
	return (
		data is Array
		and data.size() == 10
		and data.all(func(id): return id is String and (id.is_empty() or cards.has(id)))
	)

func mark_seen(item_id: String) -> void:
	if seen_items.has(item_id):
		return

	transact(
		func():
			seen_items[item_id] = true

			return {"ok": true},
		false
	)

func _valid_wildlife(data: Dictionary) -> bool:
	if not data.get("rolls") is Dictionary:
		return false

	for roll in data.rolls.values():
		if not (roll is int or roll is float):
			return false

		if not is_finite(float(roll)) or roll < 0 or roll >= 1:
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

func transact(action: Callable, refresh_world := true) -> Dictionary:
	if HexManager.is_battle_open():
		return {"ok": false, "message": "Finish your battle first."}

	var previous := save_collection()
	var result: Dictionary = action.call()

	if result.ok:
		_record_encounters()

	if not result.ok or not _persist():
		load_collection(previous, false)

		return (
			result
			if not result.ok
			else {"ok": false, "message": "Could not save. Your items were kept."}
		)

	changed.emit()

	if refresh_world:
		state_restored.emit()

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

	if not spawner.needs_seed(self):
		return

	var result := transact(func(): return spawner.seed(self, scene), false)

	if result.ok and result.spawned > 0:
		state_restored.emit()

func farm_action(action: String) -> Dictionary:
	var actions := {
		"sleep": _advance_day,
		"accept": _accept_request,
		"deliver": func(): return region.delivery.complete(self, progress.state),
		"puzzle": func(): return region.puzzle.claim(self, progress.state)
	}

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

func _accept_request() -> Dictionary:
	progress.state.request_accepted = true

	return {"ok": true}

func _advance_day() -> Dictionary:
	for object in ledger.objects.values():
		if (
			object.state == "physical"
			and (object.item in region.renewable_items or object.get("wildlife", false))
			and not object.get("placed", false)
		):
			object.state = "spent"

	progress.state.day += 1
	Stamina.new(progress.state).reset_day()

	return {"ok": true}

func reconcile_farm_quest() -> void:
	if not legacy_catalog_enabled and progress.state.request_accepted:
		QuestManager.accept_quest(QuestData.QuestName.FARM_CARROTS)
		QuestManager.validate_active_quest_objectives()

func eat(definition: String) -> Dictionary:
	return transact(func(): return Stamina.new(progress.state).eat(definition, self))

func item_seen(item_id: String) -> bool:
	return seen_items.has(item_id) or card_known(card_for_item(item_id).get("id", ""))

func _valid_seen(data: Variant) -> bool:
	if not data is Dictionary:
		return false

	return data.keys().all(func(id): return items.has(id) and data[id] is bool and data[id])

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
