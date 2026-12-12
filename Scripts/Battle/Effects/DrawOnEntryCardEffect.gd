extends RefCounted
const DEPENDENCIES := ["catalog", "resolution", "draw"]
var _catalog: BattleCardCatalog
var _resolution: BattleResolution
var _draw: BattleDrawService

func _init(
	catalog_service: BattleCardCatalog,
	resolution_service: BattleResolution,
	draw_service: BattleDrawService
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
