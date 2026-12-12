extends RefCounted
const DEPENDENCIES := ["stats", "catalog", "queries"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries

var _stats: BattleStatService

func _init(
	stats_service: BattleStatService,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries
) -> void:
	_stats = stats_service
	_catalog = catalog_service
	_queries = queries_service

func _modify(card: Dictionary, result: Dictionary) -> void:
	for effect in _catalog.matching_effects(card, "attack-per-ally-type"):
		result.attack += _queries.other_allies(card, effect.unit_type).size() * effect.amount

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("attack-per-ally-type", 10, _modify)
