extends SceneTree
const Table = preload("res://Scripts/Hex/Rules/HexBattleTable.gd")
const Policy = preload("res://Scripts/Hex/Rules/HexBattleAI.gd")
const Validator = preload("res://Scripts/Hex/Rules/HexBattleStateValidator.gd")
var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog := HexBattleCardCatalog.new()

	_check(catalog.load_catalog(), "Catalog loads")

	var ids := catalog.cards().map(func(card): return card.id)

	var represented := {}

	for start in range(0, ids.size(), 20):
		var deck: Array = ids.slice(start, start + 20)

		deck.append_array(ids.slice(0, 20 - deck.size()))

		for id in deck:
			represented[id] = true

		_play(catalog, deck, 7919 + (start / 20) * 97)

	_check(
		represented.size() == ids.size(), "Every current card is represented in native self-play"
	)

	for failure in _failures:
		push_error(failure)

	print("Native self-play: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _play(catalog: HexBattleCardCatalog, deck: Array, seed: int) -> void:
	var rules: HexStandardRules = load("res://Resources/Hex/Rules/standard.tres")
	var match_state := HexBattleMatchState.new()

	match_state.create(deck, deck, seed, rules, {"alchemy": true, "playerDeck": deck})

	var table := Table.new()

	_check(table.initialize(match_state.snapshot(), catalog), "Self-play table initializes")
	table.turns.call_coin("heads")
	table.turns.choose_first(1)

	var creatures: int = (
		table
		. match_state
		. data
		. players[0]
		. hand
		. filter(func(card): return catalog.is_type(card, "Creature"))
		. size()
	)

	if creatures < 2 or creatures > 4:
		table.turns.mulligan(0)
	else:
		table.turns.keep()

	var policy := Policy.new()
	var validator := Validator.new(catalog, rules)
	var count := 0
	var started := Time.get_ticks_msec()

	while table.match_state.data.winner == null and count < 2000:
		var game := table.match_state.data
		var side: int = game.active

		if game.choice != null:
			side = game.choice.player
		elif not game.stack.is_empty():
			side = game.stack.back().priority

		if not policy.step(table, side):
			_check(false, "Native AI stalled at seed %d / %s" % [seed, game.phase])

			break

		if not table.resolution.error.is_empty():
			_check(false, table.resolution.error)

			break

		count += 1
		_check_zone_uniqueness(table, seed)
		_check(validator.validate(table), "Generated match remains loadable: " + validator.error)

	_check(table.match_state.data.winner != null, "Native match finishes: seed " + str(seed))
	print(
		(
			"Native match seed %d: result %s, tick %d, %d actions in %d ms"
			% [
				seed,
				str(table.match_state.data.winner),
				table.match_state.data.turn,
				count,
				Time.get_ticks_msec() - started
			]
		)
	)

func _check_zone_uniqueness(table: HexBattleTable, seed: int) -> void:
	var seen := {}

	for player in table.match_state.data.players:
		for zone in ["hand", "deck", "board", "artifacts", "discard", "exile"]:
			for card in player.get(zone, []):
				if card == null:
					continue

				_check(not seen.has(card.uid), "Unique zone UID at seed " + str(seed))
				seen[card.uid] = true

				for gear in table.queries.gear(card):
					_check(not seen.has(gear.uid), "Unique gear UID")
					seen[gear.uid] = true

	var field = table.match_state.data.field

	if field != null:
		_check(not seen.has(field.uid), "Battlefield is not duplicated in another zone")

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
