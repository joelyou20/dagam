extends RefCounted
const DEPENDENCIES := [
	"match", "catalog", "queries", "status", "actions", "resolution", "events", "lifecycle"
]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _actions: BattleActions
var _resolution: BattleResolution
var _events: BattleEvents
var _lifecycle: BattleLifecycle
var _choices: BattleAbilityChoices

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	actions_service: BattleActions,
	resolution_service: BattleResolution,
	events_service: BattleEvents,
	lifecycle_service: BattleLifecycle
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_actions = actions_service
	_resolution = resolution_service
	_events = events_service
	_lifecycle = lifecycle_service
	_choices = BattleAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("active_options", "discard-for-shield", 40, self, "_active")
		and _resolution.register_task(
			"effect/discard-for-shield-start",
			self,
			"_choose_discard",
			{"source": "string", "target": "string"}
		)
		and _resolution.register_task(
			"effect/discard-for-shield-pay",
			self,
			"_discard",
			{"source": "string", "target": "string", "unit": "string"}
		)
	)

func _active(event: Dictionary) -> void:
	var game := _match.data
	var side: int = event.owner
	var main: bool = game.phase in ["pre", "post"]

	for fence in _queries.effect_sources(side, "discard-for-shield"):
		if (
			main
			and fence.get("shoreUsed", -1) != game.turn
			and not game.players[side].hand.is_empty()
		):
			for option in _choices.unit_options(side, "effect", "discard-for-shield-start", fence):
				option.label = "" + option.label
				event.options.append(option)

func _choose_discard(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if source != null and source.get("shoreUsed", -1) != _match.data.turn and target != null:
		_discard_choice(job.owner, source, "discard-for-shield-pay", {"unit": target.uid})

func _discard_choice(
	side: int, source: Dictionary, op := "discard-card", extra: Dictionary = {}
) -> void:
	var options := []

	for card in _match.data.players[side].hand:
		var details := extra.duplicate(true)

		details.target = card.uid
		options.append(
			{
				"label": _queries.name_of(card),
				"task": _choices.task(side, "effect", op, source, details)
			}
		)

	_resolution.ask(side, _queries.name_of(source) + " · discard a card", options)

func _discard(job: Dictionary) -> void:
	var source = _source(job)

	if (
		job.op == "discard-for-shield-pay"
		and (source == null or source.get("shoreUsed", -1) == _match.data.turn)
	):
		return

	var card = _actions.take_from_hand(job.owner, job.target)

	if card == null:
		return

	_lifecycle.discard(card)
	_events.append("discard", _queries.visual_card(card))

	if job.op == "discard-for-shield-pay":
		source.shoreUsed = _match.data.turn

		var target = _queries.unit(job.unit)

		if target != null and _status.can_affect(job.owner, target, source, true, false):
			_status.shield(target, _catalog.amount(source, "discard-for-shield"))

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.source)

	return _queries.artifact(job.source) if source == null else source
