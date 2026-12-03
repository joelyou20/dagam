extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "attack-back-entry", 30, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if not _catalog.has_effect(card, "attack-back-entry"):
		return

	for ally in _queries.other_allies(card):
		if ally.slot >= _match.data.rules.columns:
			ally.attackBonus = (
				int(ally.get("attackBonus", 0)) + _catalog.amount(card, "attack-back-entry")
			)
