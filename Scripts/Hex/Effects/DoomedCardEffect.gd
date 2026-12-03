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
	return _resolution.register_trigger("unit_entered", "doomed", 30, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if not _catalog.has_effect(card, "doomed"):
		return

	card.sacrificeAtEnd = _match.data.turn
