extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution", "events", "lifecycle"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _lifecycle: HexBattleLifecycle
var _choices: HexAbilityChoices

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
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("unit_entered", "exile-discard-type-entry", 20, self, "_entry")
		and _resolution.register_task(
			"effect/exile-discard-type-entry",
			self,
			"_exile_for_attack",
			{"source": "string", "target": "string"}
		)
	)

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card
	var effect := _catalog.effect(card, "exile-discard-type-entry")

	if effect == null:
		return

	var options := []

	for candidate in _match.data.players[card.owner].discard:
		if (
			_catalog.is_type(candidate, "Creature")
			and _catalog.has_type(candidate, effect.unit_type)
		):
			options.append(
				{
					"label": _queries.name_of(candidate),
					"task":
					_choices.task(
						card.owner,
						"effect",
						"exile-discard-type-entry",
						card,
						{"target": candidate.uid}
					)
				}
			)

	_resolution.ask(card.owner, "Exile a unit for Attack", options, true)

func _exile_for_attack(job: Dictionary) -> void:
	var source = _queries.unit(job.source)
	var player: Dictionary = _match.data.players[job.owner]

	if (
		source == null
		or not _catalog.has_effect(source, "exile-discard-type-entry")
		or source.owner != job.owner
	):
		return

	for card in player.discard:
		if (
			card.uid == job.target
			and _catalog.is_type(card, "Creature")
			and _catalog.has_type(
				card, _catalog.effect(source, "exile-discard-type-entry").unit_type
			)
		):
			_lifecycle.exile(card)
			source.attackBonus = (
				int(source.get("attackBonus", 0))
				+ _catalog.amount(source, "exile-discard-type-entry")
			)

			var visual: Dictionary = _queries.visual_card(source)

			visual.merge({"text": "+2 ATK", "positive": true})
			_events.append("status", visual)

			return
