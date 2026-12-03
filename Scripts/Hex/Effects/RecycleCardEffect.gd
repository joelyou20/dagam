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
		_resolution.register_trigger("active_options", "recycle", 20, self, "_active")
		and _resolution.register_task(
			"effect/recycle", self, "_recycle", {"cardUid": "string", "option": "int"}
		)
	)

func _active(event: Dictionary) -> void:
	var game := _match.data
	var side: int = event.owner

	if game.phase not in ["pre", "post"]:
		return

	for card in game.players[side].discard:
		if _catalog.printed_keyword(card, "recycle") == 0:
			continue

		var options := _actions.play_options(side, card)

		for index in range(options.size()):
			var extra := {"cardUid": card.uid, "option": index}

			extra.merge(options[index], true)
			event.options.append(
				{
					"label": "Recycle · " + _queries.name_of(card),
					"preview": card.id,
					"task": _choices.task(side, "effect", "recycle", card, extra)
				}
			)

func _recycle(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]
	var index := -1

	for current in range(player.discard.size()):
		var card: Dictionary = player.discard[current]

		if card.uid == job.cardUid and _catalog.printed_keyword(card, "recycle") > 0:
			index = current

	if index < 0:
		return

	var card: Dictionary = player.discard[index]
	var options := _actions.play_options(job.owner, card)
	var option: int = job.option

	if option < 0 or option >= options.size():
		return

	player.discard.pop_at(index)
	card.itemRecycled = true
	player.hand.append(card)

	if not _actions.play(job.owner, card.uid, option):
		player.hand.erase(card)
		card.erase("itemRecycled")
		player.discard.insert(index, card)
	else:
		_resolution.notify("card_recycled", {"owner": job.owner, "card": card})
