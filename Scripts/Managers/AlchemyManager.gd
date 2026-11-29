extends Node
## Active collection and once-only world conversions share one atomic save.
signal changed
signal state_restored
signal transformed(card: Dictionary, form: Dictionary)

const DATA := "res://Resources/Alchemy/catalog.json"
const WEIGHTS := {"Common": 100, "Uncommon": 45, "Rare": 18, "Epic": 7, "Legendary": 2}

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

	var card := roll_card(form_id)

	if card.is_empty():
		return {"ok": false, "message": "This item cannot be collected yet."}

	var previous := save_collection()

	collection[card.id] = quantity(card.id) + 1
	consumed[instance_id] = form_id

	if not discoveries.has(form_id):
		discoveries[form_id] = []

	if not card.id in discoveries[form_id]:
		discoveries[form_id].append(card.id)

	if not _persist():
		load_collection(previous, false)

		return {"ok": false, "message": "Could not save. Your item has been kept."}

	changed.emit()
	transformed.emit(card, forms[form_id])

	return {"ok": true, "card": card}

func quantity(card_id: String) -> int:
	return int(collection.get(card_id, 0))

func card_known(card_id: String) -> bool:
	return quantity(card_id) > 0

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
		"discoveries": discoveries.duplicate(true)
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

	if persist and not _persist():
		collection = previous.collection
		consumed = previous.consumed
		discoveries = previous.discoveries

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

	return _valid_discoveries(data)

func _valid_discoveries(data: Dictionary) -> bool:
	for form_id in data.discoveries:
		if not forms.has(form_id) or not data.discoveries[form_id] is Array:
			return false

		var eligible := eligible_cards(form_id).map(func(card): return card.id)

		for id in data.discoveries[form_id]:
			if not id in eligible or not data.collection.has(id):
				return false

	return true
