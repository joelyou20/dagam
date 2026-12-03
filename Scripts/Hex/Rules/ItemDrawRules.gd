class_name HexItemDrawRules
extends RefCounted
## Item-pack subscriptions; drawing itself has no knowledge of card identities.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _events: HexBattleEvents

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	resolution: HexBattleResolution,
	events: HexBattleEvents
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_resolution = resolution
	_events = events

func install() -> bool:
	return (
		_resolution.register_trigger("drawn", "seeds", 10, self, "_seeds")
		and _resolution.register_trigger("drawn", "well", 40, self, "_well")
		and _resolution.register_trigger("before_turn_draw", "trash", 20, self, "_trash")
		and _resolution.register_trigger("before_turn_draw", "berries", 40, self, "_berries")
	)

func _seeds(event: Dictionary) -> void:
	var player: Dictionary = _match.data.players[event.owner]

	for drawn in event.cards:
		for trinket in player.artifacts:
			var behavior := _catalog.behavior(trinket)

			if behavior not in ["carrot-seeds", "wheat-seeds"]:
				continue

			var op := "heal" if behavior == "carrot-seeds" else "buff"
			var options := []

			for target in _queries.units():
				if _queries.spell_targetable(target):
					options.append(
						{
							"label": _catalog.definition(target).name,
							"task":
							{
								"kind": "item",
								"owner": event.owner,
								"op": op,
								"target": target.uid,
								"amount": 1,
								"visualSource": _queries.visual_card(trinket)
							}
						}
					)

			_resolution.ask(event.owner, _catalog.definition(trinket).name, options)

func _well(event: Dictionary) -> void:
	var game := _match.data
	var side: int = event.owner

	if game.get("shoreDrawTurn", -1) != game.turn:
		game.shoreDrawTurn = game.turn
		game.shoreDrawCounts = [0, 0]

	var previous: int = game.shoreDrawCounts[side]

	game.shoreDrawCounts[side] += event.cards.size()

	if side == game.active and previous < 2 and game.shoreDrawCounts[side] >= 2:
		for well in _queries.trinkets(1 - side, "well"):
			_resolution.enqueue(
				{
					"kind": "shore",
					"owner": 1 - side,
					"op": "well",
					"source": well.uid,
					"visualSource": _queries.visual_card(well)
				}
			)

func _trash(event: Dictionary) -> void:
	var player: Dictionary = _match.data.players[event.owner]

	if event.get("skip", false) or not _queries.field_is("trash") or player.deck.is_empty():
		return

	var milled: Dictionary = player.deck.pop_front()

	player.discard.append(milled)
	_events.append("discard", _queries.visual_card(milled))

func _berries(event: Dictionary) -> void:
	for card in _queries.units(event.owner):
		if not _catalog.has_behavior(card, "redberry-bush"):
			continue

		if not card.has("itemStacks"):
			card.itemStacks = {}

		card.itemStacks.berry = int(card.itemStacks.get("berry", 0)) + 1
		var visual: Dictionary = _queries.visual_card(card)

		visual.merge({"text": "berry +1", "positive": true})
		_events.append("status", visual)
