extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _resolution: BattleResolution

func _init(
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	resolution_service: BattleResolution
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
