extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution", "events", "lifecycle"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _lifecycle: HexBattleLifecycle

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_events = events_service
	_lifecycle = lifecycle_service

func install() -> bool:
	return (
		_resolution.register_trigger(
			"active_options", "sacrifice-recover-type", 10, self, "_active"
		)
		and _resolution.register_task(
			"effect/sacrifice-recover-type",
			self,
			"_sacrifice_and_recover",
			{"source": "string", "targetCard": "string"}
		)
	)

func _active(event: Dictionary) -> void:
	for worm in _queries.units(event.owner):
		if not _catalog.has_effect(worm, "sacrifice-recover-type"):
			continue

		for fish in _match.data.players[event.owner].discard:
			if _catalog.has_type(fish, _catalog.effect(worm, "sacrifice-recover-type").unit_type):
				event.options.append(
					{
						"label": "Sacrifice Worm · return " + _queries.name_of(fish),
						"task":
						{
							"kind": "effect",
							"owner": event.owner,
							"op": "sacrifice-recover-type",
							"source": worm.uid,
							"targetCard": fish.uid
						}
					}
				)

func _sacrifice_and_recover(job: Dictionary) -> void:
	var worm = _queries.unit(job.source)
	var player: Dictionary = _match.data.players[job.owner]
	var fish = null

	for card in player.discard:
		if (
			card.uid == job.targetCard
			and _catalog.has_type(card, _catalog.effect(worm, "sacrifice-recover-type").unit_type)
		):
			fish = card

	if worm == null or not _catalog.has_effect(worm, "sacrifice-recover-type") or fish == null:
		return

	_events.append("sacrifice", _queries.visual_card(worm))
	_lifecycle.destroy(worm)

	if _match.data.winner == null:
		player.discard.erase(fish)
		_lifecycle.reset(fish)
		player.hand.append(fish)
