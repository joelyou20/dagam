extends RefCounted
const LIBRARY := "res://Resources/Cards/library.tres"
var errors: Array[String] = []
var _cards: Dictionary = {}
var _sources: Dictionary = {}

func load_catalog(path := LIBRARY) -> bool:
	var library = load(path)

	if not library is CardLibrary:
		errors.assign(["Expected CardLibrary at " + path])

		return false

	return install(library)

func install(library: CardLibrary) -> bool:
	var cards := {}
	var sources := {}

	errors.clear()

	for card in library.cards:
		var problems := CardValidation.errors_for(card)

		if not problems.is_empty():
			errors.append_array(problems)
			continue

		if cards.has(card.id) or sources.has(card.world_key):
			errors.append("Duplicate card ID or world key: " + card.id)
			continue

		cards[card.id] = card
		sources[card.world_key] = card

	if not errors.is_empty():
		return false

	_cards = cards
	_sources = sources

	return true

func card_resource(id: String) -> CardResource:
	return _cards.get(id)

func source_card(world_key: String) -> CardResource:
	return _sources.get(world_key)

func card_snapshots() -> Dictionary:
	var result := {}

	for id in _cards:
		result[id] = CardData.rules(_cards[id])

	return result

func source_snapshots() -> Dictionary:
	var result := {}

	for key in _sources:
		result[key] = CardData.world(_sources[key])

	return result

func card_for_item(key: String) -> Dictionary:
	var card := source_card(key)

	return CardData.rules(card) if card != null else {}

func sprite_definition(key: String) -> CardSpriteResource:
	var card := source_card(key)

	return card.visual if card != null else null

func sprite(key: String) -> AtlasTexture:
	var appearance := sprite_definition(key)

	return appearance.texture() if appearance != null else null
