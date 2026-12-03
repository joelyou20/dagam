extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "attack-if-ally-type", 30, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	for effect in _catalog.matching_effects(card, "attack-if-ally-type"):
		if _queries.other_allies(card).any(
			func(ally): return _catalog.has_type(ally, effect.unit_type)
		):
			card.attackBonus = int(card.get("attackBonus", 0)) + effect.amount
