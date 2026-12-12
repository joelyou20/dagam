extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution", "events"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _resolution: BattleResolution
var _events: BattleEvents

func _init(
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	resolution_service: BattleResolution,
	events_service: BattleEvents
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_events = events_service

func install() -> bool:
	return _resolution.register_trigger("card_recycled", "attack-on-recycle", 30, self, "_recycled")

func _recycled(event: Dictionary) -> void:
	for cat in _queries.units(event.owner):
		if _catalog.has_effect(cat, "attack-on-recycle"):
			cat.attackBonus = (
				int(cat.get("attackBonus", 0)) + _catalog.amount(cat, "attack-on-recycle")
			)

			var visual: Dictionary = _queries.visual_card(cat)

			visual.merge({"text": "+1 ATK", "positive": true})
			_events.append("status", visual)
