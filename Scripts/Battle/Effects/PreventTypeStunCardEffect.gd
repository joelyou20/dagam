extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _resolution: BattleResolution

func _init(
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	resolution_service: BattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger(
		"before_stun", "prevent-type-stun", 40, self, "_before_stun"
	)

func _before_stun(event: Dictionary) -> void:
	for source in _queries.effect_sources(event.target.owner, "prevent-type-stun"):
		for effect in _catalog.matching_effects(source, "prevent-type-stun"):
			if (
				(not effect.card_id.is_empty() and event.target.id == effect.card_id)
				or (effect.card_id.is_empty() and _catalog.has_type(event.target, effect.unit_type))
			):
				event.prevented = true
