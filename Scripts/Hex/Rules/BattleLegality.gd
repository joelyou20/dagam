class_name HexBattleLegality
extends RefCounted
## Shared legality for command validation, UI options and simulated AI moves.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _rules: HexStandardRules

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	rules: HexStandardRules
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_rules = rules

func ready(card: Dictionary) -> bool:
	var game := _match.data

	return (
		card.owner == game.active
		and card.hp > 0
		and card.get("stunUntil", -1) < game.turn
		and not game.attacks.any(func(attack): return attack.attacker == card.uid)
		and (_queries.keyword(card, "sprint") > 0 or card.playedTurn < game.turn)
		and _queries.sleep_remaining(card) == 0
		and _queries.keyword(card, "inanimate") == 0
	)

func targets(attacker: Dictionary) -> Array:
	var game := _match.data
	var enemies := _queries.units(1 - int(attacker.owner))
	var board: Array = game.players[1 - attacker.owner].board
	var aerial := _catalog.printed_keyword(attacker, "aerial") > 0
	var ranged := _catalog.printed_keyword(attacker, "ranged") > 0
	var bypass := _queries.keyword(attacker, "ranged") > 0
	var forced: Array = enemies.filter(func(card): return card.get("tauntUntil", -1) >= game.turn)
	var webbed := enemies.any(
		func(card):
			return (
				_catalog.has_behavior(card, "orb-weaver")
				and _queries.lane(card.slot) == _queries.lane(attacker.slot)
			)
	)

	return enemies.filter(
		func(card):
			if not _queries.spell_targetable(card):
				return false

			if not aerial:
				if not forced.is_empty() and not forced.has(card):
					return false

				if (
					not forced.has(card)
					and card.slot >= _rules.columns
					and board[card.slot - _rules.columns] != null
					and not bypass
				):
					return false

			if _catalog.printed_keyword(card, "aerial") > 0 and not (aerial or ranged):
				return false

			return not webbed or _queries.lane(card.slot) == _queries.lane(attacker.slot)
	)

func fits(card: Dictionary, side: int, slot: int) -> bool:
	if side not in [0, 1] or slot < 0 or slot >= _rules.slots:
		return false

	return not _queries.units(side).any(
		func(other):
			return (
				other.uid != card.get("uid")
				and _queries.lane(other.slot) == _queries.lane(slot)
				and (
					_catalog.has_behavior(card, "tarantula")
					or _catalog.has_behavior(other, "tarantula")
				)
			)
	)

func gear_capacity(equipment: Array) -> int:
	return (
		1
		+ 2 * equipment.filter(func(card): return _catalog.has_behavior(card, "backpack")).size()
		+ int(_queries.field_is("simple-house"))
	)

func can_swap(side: int, first: int, second: int) -> bool:
	var game := _match.data

	if (
		side not in [0, 1]
		or first < 0
		or first >= _rules.slots
		or second < 0
		or second >= _rules.slots
	):
		return false

	var board: Array = game.players[side].board.duplicate()
	var card = board[first]

	board[first] = board[second]
	board[second] = card

	for slot in range(board.size()):
		if not _catalog.has_behavior(board[slot], "tarantula"):
			continue

		for other in range(board.size()):
			if (
				other != slot
				and board[other] != null
				and _queries.lane(other) == _queries.lane(slot)
			):
				return false

	return true

func ambush_options(card: Dictionary, side: int, frame: Dictionary) -> Array:
	var game := _match.data

	if (
		game.winner != null
		or card.get("blockedUntil", -1) >= game.turn
		or _queries.keyword(card, "ambush") == 0
		or frame.event.kind != "combatStart"
		or frame.event.actor == side
	):
		return []

	var result := []
	var board: Array = game.players[side].board

	for slot in range(board.size()):
		if board[slot] == null and fits(card, side, slot):
			result.append({"label": "Ambush · slot %d" % (slot + 1), "slot": slot})

	return result
