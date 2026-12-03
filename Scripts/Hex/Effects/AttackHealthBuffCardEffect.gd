extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution", "events", "lifecycle"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _lifecycle: HexBattleLifecycle

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents,
	lifecycle_service: HexBattleLifecycle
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
