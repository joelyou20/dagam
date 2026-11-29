extends Node
## Active collection and once-only world conversions share one atomic save.
signal changed
signal state_restored
signal transformed(card: Dictionary, form: Dictionary)

const DATA := "res://Resources/Alchemy/catalog.json"
const WEIGHTS := {"Common": 100, "Uncommon": 45, "Rare": 18, "Epic": 7, "Legendary": 2}

const Ledger = preload("res://Scripts/Alchemy/WorldLedger.gd")
const Homestead = preload("res://Scripts/Alchemy/HomesteadState.gd")
var ledger = Ledger.new()
var homestead = Homestead.new()

var legacy_catalog_enabled := false
var save_path := "user://dagam-alchemy-v1.json"
var cards: Dictionary = {}
var forms: Dictionary = {}
var collection: Dictionary = {}
var consumed: Dictionary = {}
var discoveries: Dictionary = {}
var random := RandomNumberGenerator.new()

func _ready() -> void:
	random.randomize()
	call_deferred("_create_toast")
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA))

	for card in data.cards:
		cards[card.id] = card

	for form in data.forms:
		forms[form.id] = form

	if FileAccess.file_exists(save_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(save_path))

		if saved is Dictionary:
			load_collection(saved, false)

func eligible_cards(form_id: String) -> Array:
	if not forms.has(form_id):
		return []

	var types: Array = forms[form_id].types

	return cards.values().filter(
		func(card): return card.forms.any(func(type): return type in types)
	)

func roll_card(form_id: String) -> Dictionary:
	var pool := eligible_cards(form_id)
	var total := 0

	for card in pool:
		total += WEIGHTS[card.rarity]

	if total == 0:
		return {}

	var roll := random.randi_range(1, total)

	for card in pool:
		roll -= WEIGHTS[card.rarity]

		if roll <= 0:
			return card

	return {}

func transform(instance_id: String, form_id: String) -> Dictionary:
	if instance_id.is_empty() or consumed.has(instance_id) or not forms.has(form_id):
		return {"ok": false, "message": "This item is no longer available."}

	if InteractionHandler.is_blocked():
		return {"ok": false, "message": "Finish your current interaction first."}

	var result := transact(func(): return ledger.capture(instance_id, form_id, self), false)

	if result.ok:
		transformed.emit(result.card, forms[form_id])

	return result

func quantity(card_id: String) -> int:
	return int(collection.get(card_id, 0))

func card_known(card_id: String) -> bool:
	return quantity(card_id) > 0 or discoveries.values().any(func(ids): return card_id in ids)

func form_entries(form_id: String) -> Array:
	# Global knowledge reveals a crossover card in every discovered matching form.
	return eligible_cards(form_id).map(
		func(card): return {"id": card.id, "known": card_known(card.id), "card": card}
	)

func save_collection() -> Dictionary:
	return {
		"version": 1,
		"collection": collection.duplicate(true),
		"consumed": consumed.duplicate(true),
		"discoveries": discoveries.duplicate(true),
		"objects": ledger.objects.duplicate(true),
		"homestead": homestead.state.duplicate(true)
	}

func load_collection(data: Dictionary, persist := true) -> bool:
	if data.is_empty():
		data = {"version": 1, "collection": {}, "consumed": {}, "discoveries": {}}

	if not _valid_data(data):
		return false

	var previous := save_collection()

	collection = data.collection.duplicate(true)
	consumed = data.consumed.duplicate(true)
	discoveries = data.discoveries.duplicate(true)
	ledger.restore(data, self)
	homestead.state = data.get("homestead", Homestead.fresh()).duplicate(true)

	for key in ["day", "serial", "seeds"]:
		homestead.state[key] = int(homestead.state[key])

	if persist and not _persist():
		collection = previous.collection
		consumed = previous.consumed
		discoveries = previous.discoveries
		ledger.restore(previous, self)
		homestead.state = previous.homestead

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

func sprite(form_id: String) -> AtlasTexture:
	var texture := AtlasTexture.new()

	texture.atlas = load("res://Assets/Sprites/Alchemy/forms.png")
	var size := texture.atlas.get_width() / 4.0
	var index: int = forms[form_id].sprite

	texture.region = Rect2((index % 4) * size, floori(index / 4.0) * size, size, size)

	return texture

func _create_toast() -> void:
	add_child(load("res://Scripts/Alchemy/AlchemyToast.gd").new())
	reconcile_farm_quest()

func _valid_data(data: Dictionary) -> bool:
	if data.get("version") != 1:
		return false

	for key in ["collection", "consumed", "discoveries"]:
		if not data.get(key) is Dictionary:
			return false

	for id in data.collection:
		var count = data.collection[id]

		if not cards.has(id) or not (count is int or count is float):
			return false

		if count <= 0 or float(count) != float(int(count)):
			return false

	for id in data.consumed:
		if not id is String or id.is_empty() or not forms.has(data.consumed[id]):
			return false

	return (
		_valid_discoveries(data)
		and ledger.valid(data, self)
		and homestead.valid(data.get("homestead", Homestead.fresh()))
	)

func _valid_discoveries(data: Dictionary) -> bool:
	for form_id in data.discoveries:
		if not forms.has(form_id) or not data.discoveries[form_id] is Array:
			return false

		var eligible := eligible_cards(form_id).map(func(card): return card.id)

		for id in data.discoveries[form_id]:
			if not id in eligible:
				return false

	return true

func transact(action: Callable, refresh_world := true) -> Dictionary:
	if HexManager.is_battle_open():
		return {"ok": false, "message": "Finish your battle first."}

	var previous := save_collection()
	var result: Dictionary = action.call()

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
	var player = PlayerManager.get_player_node()

	if not ledger.objects.has(id) or not ledger.objects[id].state in ["card", "bag"]:
		return false

	if scene != "res://Scenes/Environments/MeadowTest.tscn" or not is_instance_valid(player):
		return false

	if not point.is_finite() or absf(point.x) > 5.5 or absf(point.z) > 4.5:
		return false

	if player.global_position.distance_to(point) > 2.5 or not _placement_ground(point, player):
		return false

	return not ledger.objects.values().any(
		func(object):
			return (
				object.state == "physical"
				and object.position.size() == 3
				and (
					Vector3(object.position[0], object.position[1], object.position[2]).distance_to(
						point
					)
					< 0.23
				)
			)
	)

func _placement_ground(point: Vector3, player: CharacterBody3D) -> bool:
	if (
		Vector2(point.x - player.global_position.x, point.z - player.global_position.z).length()
		< 0.25
	):
		return false

	var ray := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 0.15, point - Vector3.UP * 0.15, 1
	)

	ray.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)

	return not hit.is_empty() and hit.normal.y > 0.8

func take_physical(id: String, form: String) -> Dictionary:
	return transact(func(): return ledger.take(id, form, self))

func farm_action(action: String, index := 0) -> Dictionary:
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

	var result := transact(actions[action])

	if result.ok:
		reconcile_farm_quest()

		if result.has("card"):
			transformed.emit(result.card, forms.carrot)

	return result

func _accept_request() -> Dictionary:
	homestead.state.request_accepted = true

	return {"ok": true}

func _advance_day() -> Dictionary:
	for object in ledger.objects.values():
		if (
			object.state == "physical"
			and object.form in Homestead.RENEWABLE
			and not object.get("placed", false)
		):
			object.state = "spent"

	return homestead.advance()

func reconcile_farm_quest() -> void:
	if not legacy_catalog_enabled and homestead.state.request_accepted:
		QuestManager.accept_quest(QuestData.QuestName.FARM_CARROTS)
		QuestManager.validate_active_quest_objectives()
