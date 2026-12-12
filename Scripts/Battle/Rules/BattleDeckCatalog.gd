class_name BattleDeckCatalog
extends RefCounted
## The starter has one JSON authoring source; enemy decks are authored Resources.
var errors: Array[String] = []
var _starter: BattleDeckResource
var _enemy: BattleDeckResource

func load_catalog(catalog: BattleCardCatalog) -> bool:
	var ids = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Battle/item_starter_deck.json")
	)
	var checked := catalog.check_deck(ids)

	errors.clear()

	if not checked.valid:
		errors.assign(checked.errors)

		return false

	var enemy = load("res://Resources/Battle/Rules/meadow_rival.tres")

	if not enemy is BattleDeckResource:
		errors.append("Expected an enemy deck Resource")

		return false

	checked = catalog.check_deck(enemy.cards)

	if not checked.valid:
		errors.assign(checked.errors)

		return false

	var starter := BattleDeckResource.new()

	starter.id = "starter"
	starter.display_name = "Starter deck"
	starter.cards.assign(ids)
	_starter = starter
	_enemy = enemy.duplicate(true)

	return true

func starter() -> Array:
	return _starter.cards.duplicate()

func enemy() -> Array:
	return _enemy.cards.duplicate()

func opponents() -> Array:
	return [{"id": _enemy.id, "name": _enemy.display_name, "rank": _enemy.rank}]
