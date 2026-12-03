extends RefCounted
const DEPENDENCIES := ["match", "queries", "legality"]
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _legality: HexBattleLegality

func _init(
	match_service: HexBattleMatchState,
	queries_service: HexBattleQueries,
	legality_service: HexBattleLegality
) -> void:
	_match = match_service
	_queries = queries_service
	_legality = legality_service

func options(card: Dictionary, side: int, frame: Dictionary) -> Array:
	var game := _match.data

	if (
		game.winner != null
		or card.get("blockedUntil", -1) >= game.turn
		or _queries.keyword(card, "ambush") == 0
		or frame.event.kind != "combatStart"
		or frame.event.actor == side
	):
		return []

	var result := []
	var board: Array = game.players[side].board

	for slot in range(board.size()):
		if board[slot] == null and _legality.fits(card, side, slot):
			result.append({"label": "Ambush · slot %d" % (slot + 1), "slot": slot})

	return result

func install() -> bool:
	_legality.set_ambush_handler(self)

	return true
