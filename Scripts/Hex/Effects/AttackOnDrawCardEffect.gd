extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("drawn", "attack-on-draw", 11, self, "_drawn")

func _drawn(event: Dictionary) -> void:
	for drawn in event.cards:
		for source in _queries.effect_sources(event.owner, "attack-on-draw"):
			var amount := _catalog.amount(source, "attack-on-draw")
			var options := []

			for target in _queries.units():
				if _queries.spell_targetable(target):
					options.append(
						{
							"label": _queries.name_of(target),
							"task":
							{
								"kind": "effect",
								"owner": event.owner,
								"op": "buff-attack",
								"target": target.uid,
								"amount": amount,
								"visualSource": _queries.visual_card(source)
							}
						}
					)

			_resolution.ask(event.owner, _queries.name_of(source), options)
