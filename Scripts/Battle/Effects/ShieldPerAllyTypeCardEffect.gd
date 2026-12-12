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
	return _resolution.register_trigger("refresh", "shield-per-ally-type", 20, self, "_refresh")

func _refresh(_event: Dictionary) -> void:
	for card in _queries.units():
		if not _catalog.has_effect(card, "shield-per-ally-type"):
			continue

		var amount := 0

		for effect in _catalog.matching_effects(card, "shield-per-ally-type"):
			amount += _queries.other_allies(card, effect.unit_type).size() * effect.amount

		var delta := amount - int(card.get("itemFlowerCount", 0))

		card.itemFlowerCount = amount

		if delta > 0:
			_status.shield(card, delta)
		elif delta < 0:
			card.shield = maxi(0, int(card.get("shield", 0)) + delta)
