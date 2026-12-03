extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "events"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _events: HexBattleEvents

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	events_service: HexBattleEvents
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_events = events_service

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
	var game := _match.data
	var target = _queries.unit(job.option.target)

	if target == null or not _status.can_affect(job.owner, target, job.card, true, true):
		return

	target.itemSleep = {
		"until":
		(
			game.players[target.owner].turns
			+ (
				maxi(0, effect.amount - 1)
				if game.active == target.owner and game.phase == "pre"
				else effect.amount
			)
		)
	}

	var visual: Dictionary = _queries.visual_card(target)

	visual.merge({"text": "Sleep " + str(effect.amount), "positive": false})
	_events.append("status", visual)
