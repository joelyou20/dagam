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
	return _resolution.register_trigger(
		"unit_entered", "shield-ally-type-entry", 20, self, "_entry"
	)

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	var amount := 0

	for source in _queries.effect_sources(card.owner, "shield-ally-type-entry"):
		for effect in _catalog.matching_effects(source, "shield-ally-type-entry"):
			if effect.unit_type.is_empty() or _catalog.has_type(card, effect.unit_type):
				amount += effect.amount

	if amount > 0:
		_status.shield(card, amount)
