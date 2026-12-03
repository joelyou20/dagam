extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution", "draw"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _draw: HexBattleDrawService

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	draw_service: HexBattleDrawService
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_draw = draw_service

func install() -> bool:
	return _resolution.register_trigger("card_played", "draw-on-type-geared", 40, self, "_played")

func _played(job: Dictionary) -> void:
	if _catalog.definition(job.card).display_type != "Gear":
		return

	var target = _queries.unit(job.option.target)

	if target == null or not _queries.gear(target).any(func(card): return card.uid == job.card.uid):
		return

	for source in _queries.effect_sources(job.owner, "draw-on-type-geared"):
		for effect in _catalog.matching_effects(source, "draw-on-type-geared"):
			if _catalog.has_type(target, effect.unit_type):
				_draw.draw(job.owner, effect.amount)
