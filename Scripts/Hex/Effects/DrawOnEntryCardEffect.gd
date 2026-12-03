extends RefCounted
const DEPENDENCIES := ["catalog", "resolution", "draw"]
var _catalog: HexBattleCardCatalog
var _resolution: HexBattleResolution
var _draw: HexBattleDrawService

func _init(
	catalog_service: HexBattleCardCatalog,
	resolution_service: HexBattleResolution,
	draw_service: HexBattleDrawService
) -> void:
	_catalog = catalog_service
	_resolution = resolution_service
	_draw = draw_service

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "draw-on-entry", 10, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if not _catalog.has_effect(card, "draw-on-entry"):
		return

	_draw.draw(card.owner, _catalog.amount(card, "draw-on-entry"))
