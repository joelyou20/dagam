extends RefCounted
const DEPENDENCIES := ["stats", "match", "catalog"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog

var _stats: HexBattleStatService

func _init(
	stats_service: HexBattleStatService,
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog
) -> void:
	_stats = stats_service
	_match = match_service
	_catalog = catalog_service

func _modify(card: Dictionary, result: Dictionary) -> void:
	var effects: Array = _match.data.get("slotTypeEffects", [{}, {}])
	var data: Dictionary = effects[card.owner].get(str(int(card.slot)), {})

	if not data.is_empty() and _catalog.has_type(card, data.unit_type):
		result.attack += int(data.amount)

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("slot-attack-modifier", 40, _modify)
