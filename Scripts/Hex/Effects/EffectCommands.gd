extends RefCounted
const DEPENDENCIES := ["match", "queries", "status", "resolution", "events", "lifecycle"]
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _lifecycle: HexBattleLifecycle

func _init(
	match_service: HexBattleMatchState,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_match = match_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_events = events_service
	_lifecycle = lifecycle_service

func install() -> bool:
	return (
		_resolution.register_task(
			"effect/heal", self, "_heal", {"target": "string", "amount": "int"}
		)
		and _resolution.register_task(
			"effect/buff-attack", self, "_buff", {"target": "string", "amount": "int"}
		)
		and _resolution.register_task("effect/restore-unit", self, "_clean", {"target": "string"})
		and _resolution.register_task(
			"effect/destroy-unit", self, "_destroy_one", {"target": "string"}
		)
		and _resolution.register_task(
			"effect/destroy-trinket", self, "_destroy_trinket", {"target": "string"}
		)
	)

func _heal(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null:
		_status.heal(target, job.amount)

func _buff(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null:
		_status.buff(target, job.amount)

func _clean(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null:
		_status.clean(target)

func _destroy_one(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if (
		target != null
		and _status.can_affect(job.owner, target, job.get("visualSource"), true, true)
	):
		_lifecycle.destroy(target, true)

func _destroy_trinket(job: Dictionary) -> void:
	var card = _queries.artifact(job.target)

	if card == null:
		return

	var player: Dictionary = _match.data.players[card.owner]
	var slot: int = player.artifacts.find(card)

	player.artifacts[slot] = null
	_lifecycle.discard(card)
	_events.append("destroy", _queries.visual_card(card))
