extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status", "resolution"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("stack_added", "heal-on-stack", 10, self, "_stack_added")

func _stack_added(event: Dictionary) -> void:
	for source in _queries.effect_sources(event.unit.owner, "heal-on-stack"):
		for effect in _catalog.matching_effects(source, "heal-on-stack"):
			if effect.stack_name == event.name:
				_status.heal(event.unit, int(event.unit.itemStacks[event.name]) * effect.amount)
