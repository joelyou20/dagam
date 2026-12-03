extends RefCounted
const DEPENDENCIES := ["match", "catalog", "resolution", "draw"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _resolution: HexBattleResolution
var _draw: HexBattleDrawService

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	resolution_service: HexBattleResolution,
	draw_service: HexBattleDrawService
) -> void:
	_match = match_service
	_catalog = catalog_service
	_resolution = resolution_service
	_draw = draw_service

func install() -> bool:
	return _resolution.register_trigger("death_trigger", "draw-on-death", 10, self, "_death")

func _death(event: Dictionary) -> void:
	var card: Dictionary = event.unit

	if _catalog.has_effect(card, "draw-on-death") and _match.data.winner == null:
		_draw.draw(card.owner, _catalog.amount(card, "draw-on-death"))
