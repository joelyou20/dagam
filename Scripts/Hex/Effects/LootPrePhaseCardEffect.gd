extends RefCounted
const DEPENDENCIES := [
	"match", "catalog", "queries", "actions", "resolution", "events", "lifecycle", "draw"
]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _actions: HexBattleActions
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _lifecycle: HexBattleLifecycle
var _draw: HexBattleDrawService
var _choices: HexAbilityChoices

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	actions_service: HexBattleActions,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents,
	lifecycle_service: HexBattleLifecycle,
	draw_service: HexBattleDrawService
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_actions = actions_service
	_resolution = resolution_service
	_events = events_service
	_lifecycle = lifecycle_service
	_draw = draw_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("pre_phase", "loot-pre-phase", 40, self, "_pre")
		and _resolution.register_task("effect/loot", self, "_loot", {"source": "string"})
		and _resolution.register_task(
			"effect/discard-card", self, "_discard", {"source": "string", "target": "string"}
		)
	)

func _pre(event: Dictionary) -> void:
	for sign_card in _queries.effect_sources(event.owner, "loot-pre-phase"):
		_resolution.enqueue(_choices.task(event.owner, "effect", "loot", sign_card))

func _loot(job: Dictionary) -> void:
	var source = _source(job)

	if source != null:
		_draw.draw(job.owner, _catalog.amount(source, "loot-pre-phase"))
		_discard_choice(job.owner, source)

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.source)

	return _queries.artifact(job.source) if source == null else source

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
	var card = _actions.take_from_hand(job.owner, job.target)

	if card != null:
		_lifecycle.discard(card)
		_events.append("discard", _queries.visual_card(card))
