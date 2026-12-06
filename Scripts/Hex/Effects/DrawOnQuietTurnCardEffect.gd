extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution", "draw"]
const EFFECT := "draw-on-quiet-turn"
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _draw: HexBattleDrawService

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	resolution: HexBattleResolution,
	draw: HexBattleDrawService
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_resolution = resolution
	_draw = draw

func install() -> bool:
	return _resolution.register_trigger("end_turn", EFFECT, 20, self, "_end_turn")

func _end_turn(_event: Dictionary) -> void:
	var game := _match.data

	if game.get("combatDamageTurn", -1) == game.turn:
		return

	for source in _queries.effect_sources(game.active, EFFECT):
		_draw.draw(game.active, _catalog.amount(source, EFFECT))
