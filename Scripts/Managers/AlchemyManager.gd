extends Node
## Active collection and once-only world conversions share one atomic save.
signal changed
signal state_restored
signal transformed(card: Dictionary, definition: Dictionary)

const DATA := "res://Resources/Alchemy/catalog.json"

const Wildlife = preload("res://Scripts/Alchemy/ItemWildlife.gd")
const Ledger = preload("res://Scripts/Alchemy/WorldLedger.gd")
const Homestead = preload("res://Scripts/Alchemy/HomesteadState.gd")
var ledger = Ledger.new()
var homestead = Homestead.new()
var deck = preload("res://Scripts/Hex/CollectionDeck.gd").new()

var legacy_catalog_enabled := false
var save_path := "user://dagam-alchemy-v1.json"
var cards: Dictionary = {}
var items: Dictionary = {}
var archive: Dictionary = {}
var wildlife: Dictionary = {"rolls": {}}
var collection: Dictionary = {}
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

	var result := transact(func(): return ledger.capture(instance_id, item_id, self), false)

	if result.ok:
		transformed.emit(result.card, items[item_id])

	return result

func quantity(card_id: String) -> int:
	return int(collection.get(card_id, 0))

func card_known(card_id: String) -> bool:
	return quantity(card_id) > 0 or discoveries.values().any(func(ids): return card_id in ids)

func save_collection() -> Dictionary:
	return {
		"version": 2,
		"deck": deck.cards.duplicate(),
		"archive": archive.duplicate(true),
		"wildlife": wildlife.duplicate(true),
		"world_grid_version": 2,
		"collection": collection.duplicate(true),
		"consumed": consumed.duplicate(true),
		"discoveries": discoveries.duplicate(true),
		"seen_items": seen_items.duplicate(true),
		"objects": ledger.objects.duplicate(true),
		"homestead": homestead.state.duplicate(true)
	}

func load_collection(data: Dictionary, persist := true) -> bool:
	data = load("res://Scripts/Alchemy/ItemSaveMigration.gd").upgrade(data, self)

	if not _valid_data(data):
		return false

	var previous := save_collection()

	archive = data.get("archive", {}).duplicate(true)
	wildlife = data.get("wildlife", {"rolls": {}}).duplicate(true)
	collection = data.collection.duplicate(true)
	consumed = data.consumed.duplicate(true)
	discoveries = data.discoveries.duplicate(true)
	seen_items = data.get("seen_items", {}).duplicate(true)
	ledger.restore(data, self)

	if int(data.get("world_grid_version", 1)) < 2:
		for object in ledger.objects.values():
			if object.position.size() == 3:
				object.position = [
					object.position[0] * 0.5,
					(object.position[1] - 0.02) * 0.5 + 0.02,
					object.position[2] * 0.5
				]

	homestead.state = Homestead.fresh().merged(data.get("homestead", {}), true).duplicate(true)

	for key in ["day", "serial", "seeds", "stamina", "food_restored"]:
		homestead.state[key] = int(homestead.state[key])

	deck.cards = data.get("deck", deck.starter).duplicate()

	_record_encounters()

	if persist and not _persist():
		archive = previous.archive
		wildlife = previous.wildlife
		collection = previous.collection
		consumed = previous.consumed
		discoveries = previous.discoveries
		seen_items = previous.seen_items
		ledger.restore(previous, self)
		homestead.state = previous.homestead
		deck.cards = previous.deck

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
	if data.get("version") != 2:
		return false

	for key in ["collection", "consumed", "discoveries", "archive", "wildlife"]:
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
		and deck.valid(data.get("deck", []), self)
		and ledger.valid(data, self)
		and homestead.valid(data.get("homestead", Homestead.fresh()))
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

func owned_instances(id: String) -> Array:
	return ledger.owned(id)

func materialize(id: String, point: Vector3, scene: String) -> Dictionary:
	if not valid_placement(id, point, scene):
		return {"ok": false, "message": "Choose clear nearby ground in the meadow."}

	return transact(func(): return ledger.materialize(id, point, scene, self))

func valid_placement(id: String, point: Vector3, scene: String) -> bool:
	if not ledger.objects.has(id) or not ledger.objects[id].state in ["card", "bag"]:
		return false

	if scene != "res://Scenes/Environments/MeadowTest.tscn":
		return false

	return WorldGrid.can_place(point, WorldGrid.footprint(ledger.objects[id].item), id)

func take_physical(id: String, definition: String) -> Dictionary:
	if id.is_empty() or not items.has(definition):
		return {"ok": false, "message": "Unknown item."}

	return transact(
		func():
			var result: Dictionary = ledger.take(id, definition, self)

			if result.ok:
				Wildlife.pickup(self, ledger.objects[id])

			return result
	)

func seed_wildlife(scene: String) -> void:
	var spawner = Wildlife

	if not spawner.needs_seed(self):
		return

	var result := transact(func(): return spawner.seed(self, scene), false)

	if result.ok and result.spawned > 0:
		state_restored.emit()

func farm_action(action: String, index := 0, refresh_world := true) -> Dictionary:
	var actions := {
		"sleep": _advance_day,
		"prepare": func(): return homestead.prepare(index, self),
		"plant": func(): return homestead.plant(index),
		"harvest": func(): return homestead.harvest(index, false, self),
		"harvest_card": func(): return homestead.harvest(index, true, self),
		"accept": _accept_request,
		"deliver": func(): return homestead.deliver(self),
		"puzzle": func(): return homestead.claim_puzzle(self)
	}

	if not actions.has(action):
		return {"ok": false, "message": "Unknown farm action."}

	var result := transact(actions[action], refresh_world)

	if result.ok:
		reconcile_farm_quest()

		if result.has("card"):
			transformed.emit(result.card, items[result.card.item_id])

	return result

func _accept_request() -> Dictionary:
	homestead.state.request_accepted = true

	return {"ok": true}

func _advance_day() -> Dictionary:
	for object in ledger.objects.values():
		if (
			object.state == "physical"
			and (object.item in homestead.region.renewable_items or object.get("wildlife", false))
			and not object.get("placed", false)
		):
			object.state = "spent"

	return homestead.advance()

func reconcile_farm_quest() -> void:
	if not legacy_catalog_enabled and homestead.state.request_accepted:
		QuestManager.accept_quest(QuestData.QuestName.FARM_CARROTS)
		QuestManager.validate_active_quest_objectives()

func eat(definition: String) -> Dictionary:
	return transact(func(): return homestead.eat(definition, self))

func place_seed(point: Vector3, scene: String) -> Dictionary:
	if not WorldGrid.can_place(point):
		return {"ok": false, "message": "Choose clear ground."}

	return transact(
		func():
			if homestead.state.seeds <= 0:
				return {"ok": false, "message": "No seeds left."}

			homestead.state.seeds -= 1
			homestead.state.serial += 1
			var id := "seed/carrot/" + str(int(homestead.state.serial))

			ledger.objects[id] = {
				"id": id,
				"item": "carrot-seeds",
				"state": "physical",
				"card": "",
				"position": [point.x, point.y, point.z],
				"scene": scene,
				"placed": true
			}

			return {"ok": true, "object": id}
	)

func item_seen(item_id: String) -> bool:
	return seen_items.has(item_id) or card_known(card_for_item(item_id).get("id", ""))

func _valid_seen(data: Variant) -> bool:
	if not data is Dictionary:
		return false

	return data.keys().all(func(id): return items.has(id) and data[id] is bool and data[id])

func _record_encounters() -> void:
	for object in ledger.objects.values():
		if (
			object.state in ["bag", "card"]
			or (object.get("placed", false) and not object.get("farm_obstacle", false))
		):
			seen_items[object.item] = true

	for item_id in consumed.values():
		seen_items[item_id] = true

	for item_id in discoveries:
		seen_items[item_id] = true

	if homestead.state.seeds > 0:
		seen_items["carrot-seeds"] = true

func return_card_to_inventory(card_id: String) -> Dictionary:
	var menu = MenuManager.menu_ui
	var collection_ui: Node = menu.content_uis.get("Collection") if menu != null else null

	if (
		InteractionHandler.is_blocked()
		and (collection_ui == null or UIManager.top() != collection_ui)
	):
		return {"ok": false, "message": "Finish your current interaction first."}

	return transact(func(): return ledger.return_to_bag(card_id, self))
