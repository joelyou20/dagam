class_name HexBattleAI
extends RefCounted
## Bounded tactical search using public information and legal native commands.
const Simulation = preload("res://Scripts/Hex/Rules/HexBattleSimulation.gd")
const SEARCH_BUDGET := 180
const ACTION_LIMIT := 64

func step(table: HexBattleTable, side := 1) -> bool:
	var action := plan(table, side)

	if action.is_empty():
		return false

	var live := Simulation.new()

	return live.initialize(table, side) and live.apply(side, action)

func plan(table: HexBattleTable, side := 1) -> Dictionary:
	var live := Simulation.new()

	if not live.initialize(table, side):
		return {}

	var visible := live.visible_copy(side)
	var scored := []
	var budget := SEARCH_BUDGET

	for action in candidates(visible, side):
		var state := visible.simulate(side, action)

		budget -= 1
		scored.append(
			{
				"action": action,
				"state": state,
				"score": value(state, side) if state != null else -INF,
				"order": scored.size()
			}
		)

	_rank_scores(scored)

	for entry in scored.slice(0, 4):
		var state: HexBattleSimulation = entry.state

		if state == null or state.table.match_state.data.winner != null:
			continue

		var continuation: float = entry.score

		for action in candidates(state, side):
			budget -= 1

			if budget < 0:
				break

			var after := state.simulate(side, action)

			if after != null:
				continuation = maxf(continuation, value(after, side))

		entry.score = continuation

	for entry in scored:
		var state: HexBattleSimulation = entry.state

		if (
			state != null
			and state.table.match_state.data.winner == null
			and state.table.match_state.data.phase == "post"
		):
			entry.score -= _counterattack_threat(state, side) * 0.35

	_rank_scores(scored)

	for entry in scored:
		if entry.action.kind != "attack" or attack_worthwhile(live, side, entry.action):
			return entry.action.duplicate(true)

	for entry in scored:
		if entry.state != null and entry.action.kind == "attack":
			return entry.action.duplicate(true)

	return {}

func candidates(state: HexBattleSimulation, side: int) -> Array:
	var table := state.table
	var game := table.match_state.data

	if game.winner != null:
		return []

	if game.choice != null:
		return _choice_actions(state, side)

	if not game.stack.is_empty():
		return _response_actions(state, side)

	if game.active != side or game.phase == "opening":
		return []

	var result := [{"kind": "next", "hint": -1.0}]

	if game.phase in ["pre", "post"]:
		for card in game.players[side].hand:
			var options := table.actions.play_options(side, card)

			for index in range(options.size()):
				if state.repeated_play(side, card.uid, index):
					continue

				result.append(
					{
						"kind": "play",
						"uid": card.uid,
						"index": index,
						"hint":
						(
							state.hints.spell_score(side, card, options[index])
							if table.catalog.is_type(card, "Spell")
							else state.hints.card_value(card)
						)
					}
				)

	if game.phase in ["pre", "combat", "post"]:
		var options := table.actions.active_options(side)

		for index in range(options.size()):
			if options[index].task.kind != "discardArtifact":
				result.append(
					{
						"kind": "active",
						"index": index,
						"hint": state.hints.choice_score(options[index])
					}
				)

	if game.phase == "combat":
		for attacker in table.queries.units(side):
			if not table.legality.ready(attacker):
				continue

			for target in table.legality.targets(attacker):
				result.append(
					{
						"kind": "attack",
						"attacker": attacker.uid,
						"target": target.uid,
						"hint":
						(
							10.0
							if (
								table.stats.stats(attacker).attack
								>= target.hp + target.get("shield", 0)
							)
							else 0.0
						)
					}
				)

	_rank_hints(result)

	if result.size() > ACTION_LIMIT:
		var next = null

		for action in result:
			if action.kind == "next":
				next = action

		result = (
			result
			. filter(func(action): return action.kind != "next")
			. slice(0, ACTION_LIMIT - (1 if next != null else 0))
		)

		if next != null:
			result.append(next)

	return result

func value(state: HexBattleSimulation, side: int) -> float:
	var game := state.table.match_state.data

	if game.winner != null:
		return 0.0 if game.winner == -1 else (100000.0 if game.winner == side else -100000.0)

	return _side_value(state, side) - _side_value(state, 1 - side)

func attack_worthwhile(state: HexBattleSimulation, side: int, action: Dictionary) -> bool:
	var visible := state.visible_copy(side)
	var before := value(visible, side)
	var after := visible.simulate(side, action)

	if after == null or _attack_would_lose(after, side):
		return false

	var winner = after.table.match_state.data.winner

	if winner != null:
		return winner == side or (winner == -1 and before <= 0)

	if value(after, side) - before + 1.3 >= -0.01:
		return true

	var budget := 24

	for ally in after.table.queries.units(side):
		if not after.table.legality.ready(ally):
			continue

		for enemy in after.table.legality.targets(ally):
			budget -= 1

			if budget < 0:
				return false

			var follow := after.simulate(
				side, {"kind": "attack", "attacker": ally.uid, "target": enemy.uid}
			)

			if follow != null and not _attack_would_lose(follow, side):
				if (
					follow.table.match_state.data.winner == side
					or value(follow, side) - before + 2.6 >= 0
				):
					return true

	return false

func _choice_actions(state: HexBattleSimulation, side: int) -> Array:
	var choice: Dictionary = state.table.match_state.data.choice
	var result := []

	if choice.player == side:
		for index in range(choice.options.size()):
			result.append(
				{
					"kind": "choice",
					"index": index,
					"hint": state.hints.choice_score(choice.options[index])
				}
			)

	return result

func _response_actions(state: HexBattleSimulation, side: int) -> Array:
	var game := state.table.match_state.data
	var frame: Dictionary = game.stack.back()

	if frame.priority != side:
		return []

	var result := [{"kind": "pass", "hint": 0.0}]

	for card in state.table.resolution.reactions(side):
		var options := state.table.legality.ambush_options(card, side, frame)

		for index in range(options.size()):
			result.append({"kind": "play", "uid": card.uid, "index": index, "hint": 4.0})

	return result

func _side_value(state: HexBattleSimulation, side: int) -> float:
	var table := state.table
	var game := table.match_state.data
	var player: Dictionary = game.players[side]
	var result := (
		-float(player.losses) * 24.0
		- float(player.exposure) * 14.0
		+ float(player.hand.size()) * 1.6
		+ float(mini(player.deck.size(), 5)) * 0.15
	)

	for plane in player.planes:
		if plane.get("id"):
			result += 2.0

	for card in table.queries.units(side):
		var stats := table.stats.stats(card)

		result += (
			9.0
			+ float(stats.attack) * 2.3
			+ float(card.hp) * 0.8
			+ float(card.get("shield", 0)) * 0.55
		)

		if table.legality.ready(card):
			result += 1.3

		if card.get("stunUntil", -1) >= game.turn:
			result -= 2.5

		if card.get("burn") != null:
			result -= minf(2.0, float(card.hp))

		if card.get("eq") != null:
			result += 2.0

		var columns: int = game.rules.columns

		if card.slot < columns:
			var rear = player.board[card.slot + columns]

			if rear != null:
				var guard := float(card.hp) + float(card.get("shield", 0))
				var fragile := float(rear.hp) + float(rear.get("shield", 0))

				result += (
					2.0
					+ minf(6.0, guard * 0.8)
					+ maxf(0.0, guard - fragile) * 1.1
					+ (5.0 if rear.hp <= 2 else 0.0)
					- maxf(0.0, fragile - guard) * 0.9
				)
		elif player.board[card.slot - columns] == null and card.hp <= 2:
			result -= 5.0

		result += float(mini(3, table.queries.ward_remaining(card)))

	for artifact in player.artifacts:
		if artifact != null:
			result += 2.0

	return result

func _counterattack_threat(state: HexBattleSimulation, side: int) -> float:
	var table := state.table
	var result := 0.0

	for attacker in table.queries.units(1 - side):
		for target in table.legality.targets(attacker):
			var kill: bool = (
				table.stats.stats(attacker).attack >= target.hp + target.get("shield", 0)
			)
			var dies: bool = (
				table.stats.stats(target).attack >= attacker.hp + attacker.get("shield", 0)
			)

			result = maxf(result, (12.0 if kill else 0.0) - (10.0 if dies else 0.0))

	return result

func _end_preview(state: HexBattleSimulation, side: int) -> HexBattleSimulation:
	var result := state.fork()
	var game := result.table.match_state.data

	game.active = side

	if game.phase == "combat":
		result.table.turns.next_phase(side)
		result.settle()

	if game.winner == null and game.phase == "post":
		result.table.turns.next_phase(side)
		result.settle()

	return result

func _post_combat_rescue(
	state: HexBattleSimulation, side: int, depth: int, budget: Dictionary
) -> bool:
	var game := state.table.match_state.data

	if game.winner != null:
		return game.winner != 1 - side

	if _end_preview(state, side).table.match_state.data.winner != 1 - side:
		return true

	if depth <= 0 or budget.left <= 0:
		return false

	var post := state.fork()

	post.table.match_state.data.active = side

	if post.table.match_state.data.phase == "combat":
		post.table.turns.next_phase(side)
		post.settle()

	if post.table.match_state.data.winner != null:
		return post.table.match_state.data.winner != 1 - side

	post.table.match_state.data.phase = "post"

	for action in candidates(post, side):
		if action.kind not in ["play", "active"]:
			continue

		budget.left -= 1

		if budget.left < 0:
			break

		var after := post.simulate(side, action)

		if after == null or after.table.match_state.data.winner == 1 - side:
			continue

		if (
			after.table.match_state.data.winner == side
			or _post_combat_rescue(after, side, depth - 1, budget)
		):
			return true

	return false

func _attack_would_lose(state: HexBattleSimulation, side: int) -> bool:
	var game := state.table.match_state.data

	if game.winner != null:
		return game.winner == 1 - side

	return (
		_end_preview(state, side).table.match_state.data.winner == 1 - side
		and not _post_combat_rescue(state, side, 2, {"left": 32})
	)

func _rank_scores(entries: Array) -> void:
	entries.sort_custom(
		func(a, b): return a.order < b.order if a.score == b.score else a.score > b.score
	)

func _rank_hints(entries: Array) -> void:
	for index in range(entries.size()):
		entries[index]._order = index

	entries.sort_custom(
		func(a, b): return a._order < b._order if a.hint == b.hint else a.hint > b.hint
	)

	for entry in entries:
		entry.erase("_order")
