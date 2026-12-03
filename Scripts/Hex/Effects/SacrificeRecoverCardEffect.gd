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
		_resolution.register_trigger(
			"active_options", "sacrifice-recover-card", 19, self, "_active"
		)
		and _resolution.register_task(
			"effect/sacrifice-recover-start",
			self,
			"_choose_sacrifice",
			{"source": "string", "target": "string"}
		)
		and _resolution.register_task(
			"effect/sacrifice-recover-choice",
			self,
			"_choose_recovery",
			{"visualSource": "dictionary"}
		)
		and _resolution.register_task("effect/recover-card", self, "_recover", {"target": "string"})
	)

func _active(event: Dictionary) -> void:
	var game := _match.data
	var side: int = event.owner

	if game.phase not in ["pre", "post"]:
		return

	for can in _queries.effect_sources(side, "sacrifice-recover-card"):
		if can.get("itemGarbageTurn", -1) == game.turn:
			continue

		for unit in _queries.units(side):
			event.options.append(
				{
					"label": _queries.name_of(can) + " · sacrifice " + _queries.name_of(unit),
					"task":
					_choices.task(
						side, "effect", "sacrifice-recover-start", can, {"target": unit.uid}
					)
				}
			)

func _choose_sacrifice(job: Dictionary) -> void:
	var game := _match.data
	var can = _queries.artifact(job.source)
	var target = _queries.unit(job.target)

	if (
		can == null
		or not _catalog.has_effect(can, "sacrifice-recover-card")
		or can.get("itemGarbageTurn", -1) == game.turn
		or target == null
		or target.owner != job.owner
		or game.phase not in ["pre", "post"]
	):
		return

	can.itemGarbageTurn = game.turn
	_events.append("sacrifice", _queries.visual_card(target))
	_lifecycle.destroy(target)

	if game.winner == null:
		_resolution.enqueue(
			{
				"kind": "effect",
				"owner": job.owner,
				"op": "sacrifice-recover-choice",
				"visualSource": _queries.visual_card(can)
			}
		)

func _choose_recovery(job: Dictionary) -> void:
	var options := []

	for card in _match.data.players[job.owner].discard:
		options.append(
			{
				"label": _queries.name_of(card),
				"task":
				{
					"kind": "effect",
					"owner": job.owner,
					"op": "recover-card",
					"target": card.uid,
					"visualSource": job.visualSource
				}
			}
		)

	_resolution.ask(job.owner, "Return a card", options)

func _recover(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]

	for index in range(player.discard.size()):
		var card: Dictionary = player.discard[index]

		if card.uid == job.target:
			player.discard.pop_at(index)
			_lifecycle.reset(card)
			card.owner = job.owner
			player.hand.append(card)

			return
