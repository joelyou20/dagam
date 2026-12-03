extends RefCounted
const DEPENDENCIES := ["match", "queries", "resolution", "lifecycle"]
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _lifecycle: HexBattleLifecycle

func _init(
	match_service: HexBattleMatchState,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_match = match_service
	_queries = queries_service
	_resolution = resolution_service
	_lifecycle = lifecycle_service

func install() -> bool:
	return (
		_resolution.register_trigger("refresh", "exile-discards-field", -10, self, "_empty_grave")
		and _resolution.register_trigger("deaths", "exile-discards-field", 29, self, "_empty_grave")
	)

func _empty_grave(_event: Dictionary) -> void:
	if _queries.field_has_effect("exile-discards-field"):
		for player in _match.data.players:
			for card in player.discard.duplicate():
				_lifecycle.exile(card)
