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
		_resolution.register_trigger("drawn", "draw-on-enemy-second-draw", 40, self, "_drawn")
		and _resolution.register_task("effect/draw-on-enemy-second-draw", self, "_resolve", {})
	)

func _drawn(event: Dictionary) -> void:
	var game := _match.data
	var side: int = event.owner

	if game.get("shoreDrawTurn", -1) != game.turn:
		game.shoreDrawTurn = game.turn
		game.shoreDrawCounts = [0, 0]

	var previous: int = game.shoreDrawCounts[side]

	game.shoreDrawCounts[side] += event.cards.size()

	if side == game.active and previous < 2 and game.shoreDrawCounts[side] >= 2:
		for well in _queries.effect_sources(1 - side, "draw-on-enemy-second-draw"):
			_resolution.enqueue(
				{
					"kind": "effect",
					"owner": 1 - side,
					"op": "draw-on-enemy-second-draw",
					"source": well.uid,
					"visualSource": _queries.visual_card(well)
				}
			)

func _resolve(job: Dictionary) -> void:
	_draw.draw(job.owner, _catalog.amount(job.get("visualSource"), "draw-on-enemy-second-draw"))
