class_name HexBattleCardCatalog
extends RefCounted
## Read-only rules identity, adapted once from the authoritative authored Resources.
const CardCatalog = preload("res://Scripts/Content/CardCatalog.gd")
var errors: Array[String] = []
var _cards_by_id: Dictionary = {}
var _effects: Dictionary = {}
var _by_world_key: Dictionary = {}

func load_catalog() -> bool:
	var source := CardCatalog.new()

	if not source.load_catalog():
		errors.assign(source.errors)

		return false

	return install(source.card_snapshots().values())

func install(cards: Array) -> bool:
	var cards_by_id := {}
	var effects := {}
	var sources := {}

	errors.clear()

	for card in cards:
		if not card is Dictionary or not card.get("id") is String or cards_by_id.has(card.id):
			errors.append("Missing or duplicate battle card ID")

			continue

		if not card.get("effects") is Array or not card.effects.all(CardEffect.valid_data):
			errors.append("Invalid card effects for " + card.id)
			continue

		var card_data: Dictionary = card.duplicate(true)

		card_data.keywords = []

		for data in card.effects:
			var configured := CardEffect.from_data(data)
			var keyword := configured.keyword_id()

			if not keyword.is_empty():
				card_data.keywords.append({"id": keyword, "value": configured.amount})

		var display_type: String = card_data.card_type

		card_data.display_type = display_type
		card_data.number = 1000 + int(card_data.get("number", 0))
		card_data.types = card_data.unit_types.duplicate()
		card_data.card_type = {"Unit": "Creature", "Gear": "Item", "Trinket": "Item"}.get(
			display_type, display_type
		)
		card_data.subtype = {"Gear": "Equipment", "Trinket": "Artifact"}.get(
			display_type, card_data.subtype
		)
		cards_by_id[card_data.id] = card_data

		effects[card.id] = card.effects.map(func(data): return CardEffect.from_data(data))
		sources[card.get("item_id", card.id)] = card.id

	if not errors.is_empty():
		return false

	_cards_by_id = cards_by_id
	_effects = effects
	_by_world_key = sources

	return true

func contains(id: String) -> bool:
	return _cards_by_id.has(id)

func card_data(card: Variant) -> Dictionary:
	var id: String = card if card is String else card.get("id", "")

	return _cards_by_id.get(id, {}).duplicate(true)

func effects(card: Variant) -> Array:
	if card == null:
		return []

	var id: String = card if card is String else card.get("id", "")

	return _effects.get(id, [])

func matching_effects(card: Variant, key: String) -> Array:
	return effects(card).filter(func(value): return value.key() == key)

func effect(card: Variant, key: String) -> CardEffect:
	var matches := matching_effects(card, key)

	return matches[0] if not matches.is_empty() else null

func has_effect(card: Variant, key: String) -> bool:
	return effect(card, key) != null

func amount(card: Variant, key: String) -> int:
	var total := 0

	for value in matching_effects(card, key):
		total += value.amount

	return total

func id_for_world_key(key: String) -> String:
	return _by_world_key.get(key, "")

func is_type(card: Variant, type: String) -> bool:
	return card != null and card_data(card).get("card_type") == type

func types(card: Dictionary) -> Array:
	var result: Array = card_data(card).get("types", []).duplicate()

	if card.get("summoned", false) and not result.has("Summon"):
		result.append("Summon")

	return result

func has_type(card: Dictionary, type: String) -> bool:
	return types(card).has(type)

func printed_keyword(card: Dictionary, key: String) -> int:
	for keyword in card_data(card).get("keywords", []):
		if keyword.id == key:
			return int(keyword.get("value", 1))

	return 0

func cards() -> Array:
	return _cards_by_id.values().duplicate(true)

func check_deck(cards: Variant, draft := false) -> Dictionary:
	var failures: Array[String] = []
	var counts := {}

	if not cards is Array:
		return {"valid": false, "errors": ["Deck must be a list of cards."]}

	if cards.size() > 20 if draft else cards.size() != 20:
		failures.append("A Standard deck requires exactly 20 cards.")

	for id in cards:
		if not id is String or not contains(id):
			failures.append("Unknown card: " + str(id))

			continue

		var card := card_data(id)
		var base: String = card.get("baseId", id)

		counts[base] = counts.get(base, 0) + 1

		if counts[base] > int(card.get("deckLimit", 2)):
			var message := "%s: maximum %d copies." % [card.name, card.get("deckLimit", 2)]

			if not failures.has(message):
				failures.append(message)

	return {"valid": failures.is_empty(), "errors": failures}
