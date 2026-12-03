extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "actions", "resolution"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _actions: HexBattleActions
var _resolution: HexBattleResolution
var _choices: HexAbilityChoices

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	actions_service: HexBattleActions,
	resolution_service: HexBattleResolution
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_actions = actions_service
	_resolution = resolution_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger(
			"unit_entered", "deploy-type-from-deck-entry", 30, self, "_entry"
		)
		and _resolution.register_task(
			"effect/deploy-type-from-deck", self, "_deploy", {"target": "string", "slot": "slot"}
		)
	)

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if _catalog.has_effect(card, "deploy-type-from-deck-entry"):
		var options := []

		for candidate in _match.data.players[card.owner].deck:
			if (
				not _catalog.is_type(candidate, "Creature")
				or not _catalog.has_type(
					candidate, _catalog.effect(card, "deploy-type-from-deck-entry").unit_type
				)
			):
				continue

			for option in _actions.play_options(card.owner, candidate):
				options.append(
					{
						"label": _queries.name_of(candidate),
						"preview": candidate.id,
						"task":
						_choices.task(
							card.owner,
							"effect",
							"deploy-type-from-deck",
							card,
							{"target": candidate.uid, "slot": option.slot}
						)
					}
				)

		_resolution.ask(
			card.owner,
			(
				_queries.name_of(card)
				+ " · find "
				+ _catalog.effect(card, "deploy-type-from-deck-entry").unit_type
			),
			options
		)

func _deploy(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]

	for index in range(player.deck.size()):
		var card: Dictionary = player.deck[index]

		if (
			card.uid != job.target
			or not _catalog.is_type(card, "Creature")
			or not _catalog.has_type(
				card, _catalog.effect(job.visualSource, "deploy-type-from-deck-entry").unit_type
			)
		):
			continue

		if (
			player.board[job.slot] == null
			and _actions.play_options(job.owner, card).any(
				func(option): return option.slot == job.slot
			)
		):
			player.deck.pop_at(index)
			_resolution.execute_task(
				{"kind": "play", "owner": job.owner, "card": card, "option": {"slot": job.slot}}
			)
			player.deck = HexBattleRandom.shuffled(_match.data, player.deck)

		return
