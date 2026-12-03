extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution", "stats"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution
var _stats: HexBattleStatService

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution,
	stats_service: HexBattleStatService
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_stats = stats_service

func install() -> bool:
	return _resolution.register_trigger(
		"before_end_turn", "double-attack-then-stun", 30, self, "_end"
	)

func options(_side: int, _card: Dictionary, effect: CardEffect) -> Array:
	var result := []

	for target in _queries.units():
		if not _queries.spell_targetable(target):
			continue

		if not effect.unit_type.is_empty() and not _catalog.has_type(target, effect.unit_type):
			continue

		result.append({"target": target.uid, "label": _queries.name_of(target)})

	return result

func apply_spell(job: Dictionary, _effect: CardEffect) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		_status.buff(target, _stats.stats(target).attack)
		target.townCatnipDue = _match.data.turn

func _end(_event: Dictionary) -> void:
	var game := _match.data

	for card in _queries.units():
		if card.get("townCatnipDue", -1) == game.turn:
			_status.stun(card)
			card.stunUntil = maxi(int(card.get("stunUntil", 0)), _status.next_owner_end(card.owner))
			card.erase("townCatnipDue")
