extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution", "events"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution
var _events: BattleEvents

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	resolution_service: BattleResolution,
	events_service: BattleEvents
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_events = events_service

func install() -> bool:
	return _resolution.register_trigger("combat_phase", "coin-stun-combat", 40, self, "_combat")

func _combat(event: Dictionary) -> void:
	for card in _queries.units(event.owner):
		if _catalog.has_effect(card, "coin-stun-combat") and _coin(card):
			_status.stun(card)

func _coin(card: Dictionary) -> bool:
	var heads := BattleRandom.next_value(_match.data) < 0.5

	_events.log_message(_queries.name_of(card) + " · " + ("Heads" if heads else "Tails"))

	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": "Heads" if heads else "Tails", "positive": heads})
	_events.append("status", visual)

	return heads
