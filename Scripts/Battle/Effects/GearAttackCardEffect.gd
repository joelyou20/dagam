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
	for gear in _queries.gear(card):
		result.attack += _catalog.amount(gear, "gear-attack")

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("gear-attack", 10, _modify)
