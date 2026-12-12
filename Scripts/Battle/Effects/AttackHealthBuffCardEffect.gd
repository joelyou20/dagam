extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution", "events", "lifecycle"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution
var _events: BattleEvents
var _lifecycle: BattleLifecycle

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	resolution_service: BattleResolution,
	events_service: BattleEvents,
	lifecycle_service: BattleLifecycle
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_events = events_service
	_lifecycle = lifecycle_service

func options(_side: int, _card: Dictionary, effect: CardEffect) -> Array:
	var result := []

	for target in _queries.units():
		if not _queries.spell_targetable(target):
			continue

		if not effect.unit_type.is_empty() and not _catalog.has_type(target, effect.unit_type):
			continue

		result.append({"target": target.uid, "label": _queries.name_of(target)})

	return result

func apply_spell(job: Dictionary, effect: CardEffect) -> void:
	var target = _queries.unit(job.option.target)

	if target == null or not _status.can_affect(job.owner, target, job.card, true, true):
		return

	target.mods.append({"attack": effect.amount, "maxHp": -1, "until": _match.data.turn})
	target.hp = maxi(0, int(target.hp) - 1)

	var visual: Dictionary = _queries.visual_card(target)

	visual.merge({"text": "+2 ATK · −1 HP", "positive": true})
	_events.append("status", visual)
	_resolution.notify("refresh")
	_lifecycle.trigger_deaths(_lifecycle.deaths())
