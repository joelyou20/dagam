extends RefCounted
const DEPENDENCIES := ["stats", "match", "catalog"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog

var _stats: BattleStatService

func _init(
	stats_service: BattleStatService,
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog
) -> void:
	_stats = stats_service
	_match = match_service
	_catalog = catalog_service

func _modify(card: Dictionary, result: Dictionary) -> void:
	var amount := _catalog.amount(card, "attack-per-discard-unit")

	if amount > 0:
		result.attack += (
			(
				_match
				. data
				. players[card.owner]
				. discard
				. filter(func(unit): return _catalog.is_type(unit, "Creature"))
				. size()
			)
			* amount
		)

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("attack-per-discard-unit", 10, _modify)
