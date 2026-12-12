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
	if card.slot >= _match.data.rules.columns:
		var front = _match.data.players[card.owner].board[card.slot - _match.data.rules.columns]

		result.attack += _catalog.amount(front, "attack-behind")

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("attack-behind", 10, _modify)
