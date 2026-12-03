class_name HexBattleView
extends RefCounted
## The only battle representation exposed to UI: every returned value is detached.
var _table: HexBattleTable
var _statuses: HexBattleCardStatuses
var _starter: Array

func _init(table: HexBattleTable, keywords: Dictionary, starter: Array) -> void:
	_starter = starter.duplicate()
	_table = table
	_statuses = HexBattleCardStatuses.new(table.match_state, table.catalog, table.queries, keywords)

func snapshot() -> Dictionary:
	var game := _table.match_state.data
	var result := {
		"playerDeck": game.context.get("playerDeck", _starter),
		"encounter": game.context.get("encounter"),
		"turn": ceili(float(game.turn) / 2.0),
		"tick": game.turn,
		"phase": game.phase,
		"active": game.active,
		"winner": game.winner,
		"reason": game.get("lossReason", game.get("drawReason", "")),
		"log": game.log.slice(-40),
		"coin": game.get("coin"),
		"players": [],
		"field": _enrich(game.field),
		"lilyPads": game.get("shoreLilyPads", [[], []]),
		"pressurePlates": game.get("itemPlates", [[], []]),
		"choice": _choice(),
		"response": _response(),
		"handOptions": {},
		"handReasons": {},
		"targets": {},
		"activeOptions": _options(_table.actions.active_options(0)),
		"fx": game.fx.filter(func(event): return event.serial > game.fxAck)
	}

	if game.has("first"):
		result.first = game.first

	for side in range(2):
		result.players.append(_player(side))

	for card in game.players[0].hand:
		result.handOptions[card.uid] = _options(_table.actions.play_options(0, card))
		result.handReasons[card.uid] = (
			"No empty hex. Free a slot to play this creature."
			if (
				_table.catalog.is_type(card, "Creature")
				and _table.queries.units(0).size() >= game.rules.slots
			)
			else "This card cannot be played in the current phase or response window."
		)

	for card in _table.queries.units(0):
		if _table.legality.ready(card):
			result.targets[card.uid] = _table.legality.targets(card).map(
				func(target): return target.uid
			)

	return result.duplicate(true)

func _player(side: int) -> Dictionary:
	var player: Dictionary = _table.match_state.data.players[side]
	var board: Array = player.board.map(_enrich)
	var artifacts: Array = player.artifacts.map(_enrich)

	for card in board:
		if card != null:
			card.large = _table.catalog.printed_keyword(card, "large") > 0
			_statuses.active(card, card.statuses)

	for card in artifacts:
		if card != null:
			card.statuses = []
			_statuses.active(card, card.statuses)

	return {
		"hand": player.hand.map(_enrich) if side == 0 else [],
		"handCount": player.hand.size(),
		"deckCount": player.deck.size(),
		"board": board,
		"artifacts": artifacts,
		"discard": player.discard.map(_enrich),
		"exile": player.get("exile", []).map(_enrich),
		"planes": player.planes,
		"planePlayed": player.planePlayed,
		"losses": player.losses,
		"exposure": player.exposure,
		"mulligan": player.mulligan
	}

func _enrich(card: Variant) -> Variant:
	if card == null:
		return null

	var result: Dictionary = card.duplicate(true)

	if _table.catalog.is_type(card, "Creature") and card.get("hp") != null:
		var stats := _table.stats.stats(card)

		result.attack = stats.attack
		result.maxHp = stats.maxHp
		result.ready = _table.match_state.data.phase == "combat" and _table.legality.ready(card)
		result.ward = _table.queries.ward_remaining(card)
		result.statuses = _statuses.core(card)

	return result

func _options(options: Array) -> Array:
	var result := []

	for index in range(options.size()):
		var option: Dictionary = options[index].duplicate(true)
		var task: Dictionary = option.get("task", option)
		var uid := _reference_uid(task)

		option.index = index
		option.card = _enrich(_table.queries.card(uid))
		result.append(option)

	return result

func _reference_uid(task: Dictionary) -> String:
	for key in ["target", "take", "discard", "uid"]:
		var value = task.get(key)

		if value is String and not value.is_empty():
			return value

	return ""

func _choice() -> Variant:
	var game := _table.match_state.data

	if game.choice == null:
		return null

	var result: Dictionary = game.choice.duplicate(true)
	var source = game.choice.get("source")

	if source == null:
		for option in game.choice.options:
			source = option.get("task", {}).get("visualSource")

			if source != null:
				break

	if source != null:
		var live = _table.queries.card(source.uid)

		source = _enrich(live) if live != null else source

	result.source = source
	result.options = _options(game.choice.options)

	return result

func _response() -> Variant:
	var game := _table.match_state.data

	if game.stack.is_empty():
		return null

	var frame: Dictionary = game.stack.back()
	var trigger = null

	for pending in game.stack:
		if pending.job.get("card") != null:
			trigger = pending.job.card

			break

	return {
		"priority": frame.priority,
		"card": _enrich(frame.job.get("card")),
		"trigger": _enrich(trigger),
		"reactions": _table.resolution.reactions(0).map(_enrich)
	}
