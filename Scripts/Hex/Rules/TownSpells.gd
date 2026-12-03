class_name HexTownSpells
extends RefCounted
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _stats: HexBattleStatService
var _draw: HexBattleDrawService
var _lifecycle: HexBattleLifecycle
var _actions: HexBattleActions
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	status: HexBattleStatusService,
	stats: HexBattleStatService,
	draw_service: HexBattleDrawService,
	lifecycle: HexBattleLifecycle,
	actions: HexBattleActions,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_status = status
	_stats = stats
	_draw = draw_service
	_lifecycle = lifecycle
	_actions = actions
	_resolution = resolution

func install() -> bool:
	for key in ["catnip", "brick", "turnip", "melon", "wagon-wheel"]:
		if not _actions.register_spell_options(
			key, self, "_wheel_options" if key == "wagon-wheel" else "_unit_options"
		):
			return false

		var fields := {} if key == "wagon-wheel" else {"option.target": "string"}

		if not _resolution.register_task("spell/" + key, self, "_" + key.replace("-", "_"), fields):
			return false

	return true

func _unit_options(_side: int, card: Dictionary) -> Array:
	var result := []

	for target in _queries.units():
		if (
			_queries.spell_targetable(target)
			and (not _catalog.has_behavior(card, "catnip") or _catalog.has_type(target, "Cat"))
		):
			result.append({"target": target.uid, "label": _queries.name_of(target)})

	return result

func _wheel_options(_side: int, _card: Dictionary) -> Array:
	return [{"label": "Both players draw a new hand"}]

func _catnip(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		_status.buff(target, _stats.stats(target).attack)
		target.townCatnipDue = _match.data.turn

func _brick(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		_status.shield(target, 1)

func _turnip(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target == null or not _status.can_affect(job.owner, target, job.card, true, false):
		return

	_resolution.notify("add_stack", {"unit": target, "name": "hearty", "amount": 1})
	_status.shield(target, target.itemStacks.hearty)

func _melon(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		var count: int = _match.data.get("townSpells", {}).get("count", 1)

		_status.grant(target, "stalwart", maxi(1, count))

func _wagon_wheel(_job: Dictionary) -> void:
	for player in _match.data.players:
		for card in player.hand:
			_lifecycle.discard(card)

		player.hand = []

	_draw.draw(0, 5)
	_draw.draw(1, 5)
