extends RefCounted
const DEPENDENCIES := ["queries", "resolution"]
var _queries: HexBattleQueries
var _resolution: HexBattleResolution

func _init(queries_service: HexBattleQueries, resolution_service: HexBattleResolution) -> void:
	_queries = queries_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("refresh", "sleep-maintenance", 20, self, "_refresh")

func _refresh(_event: Dictionary) -> void:
	for card in _queries.units():
		if card.has("itemSleep") and _queries.sleep_remaining(card) == 0:
			card.erase("itemSleep")
