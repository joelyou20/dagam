extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution", "draw"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _draw: HexBattleDrawService

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	draw_service: HexBattleDrawService
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_draw = draw_service

func install() -> bool:
	return (
		_resolution.register_trigger("deaths", "death-stack-draw", 30, self, "_deaths")
		and _resolution.register_trigger("active_options", "death-stack-draw", 30, self, "_active")
		and _resolution.register_task(
			"effect/death-stack-draw", self, "_activate", {"source": "string"}
		)
	)

func _deaths(event: Dictionary) -> void:
	for dead in event.units:
		for source in _queries.effect_sources(dead.owner, "death-stack-draw"):
			var effect := _catalog.effect(source, "death-stack-draw")

			_resolution.notify(
				"add_stack", {"unit": source, "name": effect.stack_name, "amount": 1}
			)

func _active(event: Dictionary) -> void:
	if _match.data.phase not in ["pre", "post"]:
		return

	for source in _queries.effect_sources(event.owner, "death-stack-draw"):
		var effect := _catalog.effect(source, "death-stack-draw")

		if source.get("itemStacks", {}).get(effect.stack_name, 0) >= effect.amount:
			event.options.append(
				{
					"label": _queries.name_of(source) + " · draw a card",
					"preview": source.id,
					"task":
					{
						"kind": "effect",
						"owner": event.owner,
						"op": "death-stack-draw",
						"source": source.uid
					}
				}
			)

func _activate(job: Dictionary) -> void:
	var source = _queries.card(job.source)
	var effect := _catalog.effect(source, "death-stack-draw")

	if (
		source != null
		and effect != null
		and source.owner == job.owner
		and source.get("itemStacks", {}).get(effect.stack_name, 0) >= effect.amount
	):
		source.itemStacks[effect.stack_name] -= effect.amount
		_draw.draw(job.owner)
