extends RefCounted
const DEPENDENCIES := ["stats", "match", "catalog"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog

var _stats: HexBattleStatService

func _init(
	stats_service: HexBattleStatService,
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog
) -> void:
	_stats = stats_service
	_match = match_service
	_catalog = catalog_service

func _modify(card: Dictionary, result: Dictionary) -> void:
	for effect in _catalog.matching_effects(_match.data.field, "field-attack-type"):
		if _catalog.has_type(card, effect.unit_type):
			result.attack += effect.amount

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("field-attack-type", 10, _modify)
