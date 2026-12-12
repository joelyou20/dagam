extends RefCounted
const DEPENDENCIES := ["stats", "queries"]
var _queries: BattleQueries

var _stats: BattleStatService

func _init(stats_service: BattleStatService, queries_service: BattleQueries) -> void:
	_stats = stats_service
	_queries = queries_service

func _modify(card: Dictionary, result: Dictionary) -> void:
	if _queries.alone_in_lane(card):
		result.attack += _queries.keyword(card, "stalwart")

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("stalwart", 30, _modify)
