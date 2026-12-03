extends RefCounted
const DEPENDENCIES := ["match", "catalog", "resolution"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _resolution: HexBattleResolution

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	resolution_service: HexBattleResolution
) -> void:
	_match = match_service
	_catalog = catalog_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger(
		"before_hit", "ignore-small-combat-damage", 40, self, "_before_hit"
	)

func _before_hit(event: Dictionary) -> void:
	var threshold := _catalog.amount(_match.data.field, "ignore-small-combat-damage")

	if threshold > 0 and event.hit.get("combat", false) and event.hit.amount < threshold:
		event.prevented = true
