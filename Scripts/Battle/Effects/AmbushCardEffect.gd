extends RefCounted
const DEPENDENCIES := ["match", "queries", "legality"]
var _match: BattleMatchState
var _queries: BattleQueries
var _legality: BattleLegality

func _init(
	match_service: BattleMatchState,
	queries_service: BattleQueries,
	legality_service: BattleLegality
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
