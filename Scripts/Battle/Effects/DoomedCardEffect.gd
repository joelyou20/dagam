extends RefCounted
const DEPENDENCIES := ["match", "catalog", "resolution"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _resolution: BattleResolution

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	resolution_service: BattleResolution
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
