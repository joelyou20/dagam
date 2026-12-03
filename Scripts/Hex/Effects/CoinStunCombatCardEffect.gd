extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution", "events"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution
var _events: HexBattleEvents

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents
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
	var heads := HexBattleRandom.next_value(_match.data) < 0.5

	_events.log_message(_queries.name_of(card) + " · " + ("Heads" if heads else "Tails"))

	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": "Heads" if heads else "Tails", "positive": heads})
	_events.append("status", visual)

	return heads
