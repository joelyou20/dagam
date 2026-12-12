extends RefCounted
const DEPENDENCIES := ["match", "queries", "resolution", "events"]
var _match: BattleMatchState
var _queries: BattleQueries
var _resolution: BattleResolution
var _events: BattleEvents

func _init(
	match_service: BattleMatchState,
	queries_service: BattleQueries,
	resolution_service: BattleResolution,
	events_service: BattleEvents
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
