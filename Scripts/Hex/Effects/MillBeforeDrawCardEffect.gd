extends RefCounted
const DEPENDENCIES := ["match", "queries", "resolution", "events"]
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _events: HexBattleEvents

func _init(
	match_service: HexBattleMatchState,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents
) -> void:
	_match = match_service
	_queries = queries_service
	_resolution = resolution_service
	_events = events_service

func install() -> bool:
	return _resolution.register_trigger("before_turn_draw", "mill-before-draw", 20, self, "_trash")

func _trash(event: Dictionary) -> void:
	var player: Dictionary = _match.data.players[event.owner]

	if (
		event.get("skip", false)
		or not _queries.field_has_effect("mill-before-draw")
		or player.deck.is_empty()
	):
		return

	var milled: Dictionary = player.deck.pop_front()

	player.discard.append(milled)
	_events.append("discard", _queries.visual_card(milled))
