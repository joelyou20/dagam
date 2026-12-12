class_name BattleDeckCatalog
extends RefCounted
var errors: Array[String] = []
var _enemy: BattleDeckResource

func load_catalog(catalog: BattleCardCatalog) -> bool:
	errors.clear()

	var enemy = load("res://Resources/Battle/Rules/meadow_rival.tres")

	if not enemy is BattleDeckResource:
		errors.append("Expected an enemy deck Resource")

		return false

	var checked := catalog.check_deck(enemy.cards)

	if not checked.valid:
		errors.assign(checked.errors)

		return false

	_enemy = enemy.duplicate(true)

	return true

func enemy() -> Array:
	return _enemy.cards.duplicate()

func opponents() -> Array:
	return [{"id": _enemy.id, "name": _enemy.display_name, "rank": _enemy.rank}]
