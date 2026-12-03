class_name HexBattleCardCatalog
extends RefCounted
## Read-only rules identity, adapted once from the authoritative authored Resources.
const ContentCatalog = preload("res://Scripts/Content/ContentCatalog.gd")
var errors: Array[String] = []
var _definitions: Dictionary = {}
var _by_behavior: Dictionary = {}

func load_catalog() -> bool:
	var source := ContentCatalog.new()

	if not source.load_catalog():
		errors.assign(source.errors)

		return false

	return install(source.card_snapshots().values())

func install(cards: Array) -> bool:
	var definitions := {}
	var behaviors := {}

	errors.clear()

	for card in cards:
		if not card is Dictionary or not card.get("id") is String or definitions.has(card.id):
			errors.append("Missing or duplicate battle card ID")

			continue

		if not card.get("battle_behavior") is String or card.battle_behavior.is_empty():
			errors.append("Missing battle behavior for " + card.id)

			continue

		var definition: Dictionary = card.duplicate(true)
		var display_type: String = definition.card_type

		definition.display_type = display_type
		definition.number = 1000 + int(definition.get("number", 0))
		definition.types = definition.unit_types.duplicate()
		definition.card_type = {"Unit": "Creature", "Gear": "Item", "Trinket": "Item"}.get(
			display_type, display_type
		)
		definition.subtype = {"Gear": "Equipment", "Trinket": "Artifact"}.get(
			display_type, definition.subtype
		)
		definitions[definition.id] = definition

		if not behaviors.has(definition.battle_behavior):
			behaviors[definition.battle_behavior] = definition.id

	if not errors.is_empty():
		return false

	_definitions = definitions
	_by_behavior = behaviors

	return true

func contains(id: String) -> bool:
	return _definitions.has(id)

func definition(card: Variant) -> Dictionary:
	var id: String = card if card is String else card.get("id", "")

	return _definitions.get(id, {}).duplicate(true)

func behavior(card: Variant) -> String:
	return definition(card).get("battle_behavior", "") if card != null else ""

func has_behavior(card: Variant, key: String) -> bool:
	return card != null and behavior(card) == key

func id_for_behavior(key: String) -> String:
	return _by_behavior.get(key, "")

func is_type(card: Variant, type: String) -> bool:
	return card != null and definition(card).get("card_type") == type

func types(card: Dictionary) -> Array:
	var result: Array = definition(card).get("types", []).duplicate()

	if card.get("summoned", false) and not result.has("Summon"):
		result.append("Summon")

	return result

func has_type(card: Dictionary, type: String) -> bool:
	return types(card).has(type)

func printed_keyword(card: Dictionary, key: String) -> int:
	for keyword in definition(card).get("keywords", []):
		if keyword.id == key:
			return int(keyword.get("value", 1))

	return 0

func cards() -> Array:
	return _definitions.values().duplicate(true)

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

		var card := definition(id)
		var base: String = card.get("baseId", id)

		counts[base] = counts.get(base, 0) + 1

		if counts[base] > int(card.get("deckLimit", 2)):
			var message := "%s: maximum %d copies." % [card.name, card.get("deckLimit", 2)]

			if not failures.has(message):
				failures.append(message)

	return {"valid": failures.is_empty(), "errors": failures}
