extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status", "resolution"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution

func _init(
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	resolution_service: BattleResolution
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
