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

func options(side: int, _card: Dictionary, effect: CardEffect) -> Array:
	var result := []

	for target in _queries.units():
		if not _queries.spell_targetable(target):
			continue

		if not effect.unit_type.is_empty() and not _catalog.has_type(target, effect.unit_type):
			continue

		if not (target.owner == side):
			continue

		result.append({"target": target.uid, "label": _queries.name_of(target)})

	return result

func apply_spell(job: Dictionary, effect: CardEffect) -> void:
	var target = _queries.unit(job.option.target)

	if target == null or target.owner != job.owner:
		return

	var heads := _coin(job.card)

	if _status.can_affect(job.owner, target, job.card, true, not heads):
		if heads:
			_status.heal(target, effect.amount)
		else:
			target.attackBonus = int(target.get("attackBonus", 0)) - effect.amount

func _coin(card: Dictionary) -> bool:
	var heads := HexBattleRandom.next_value(_match.data) < 0.5

	_events.log_message(_queries.name_of(card) + " · " + ("Heads" if heads else "Tails"))

	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": "Heads" if heads else "Tails", "positive": heads})
	_events.append("status", visual)

	return heads
