extends SceneTree
const Table = preload("res://Scripts/Hex/Rules/HexBattleTable.gd")
const Policy = preload("res://Scripts/Hex/Rules/HexBattleAI.gd")
var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog := HexBattleCardCatalog.new()

	_check(catalog.load_catalog(), "Catalog loads")
	_check_losing_attack(catalog)
	_check_defensive_placement(catalog)
	_check_opening(catalog)

	for failure in _failures:
		push_error(failure)

	print("Native AI policy: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _empty(catalog: HexBattleCardCatalog, phase: String) -> HexBattleTable:
	var state := HexBattleMatchState.new()
	var rules: HexStandardRules = load("res://Resources/Hex/Rules/standard.tres")

	state.create([], [], 67, rules, {"alchemy": true})
	state.data.turn = 5
	state.data.active = 1
	state.data.phase = phase

	for player in state.data.players:
		player.turns = 3

	var table := Table.new()

	_check(table.initialize(state.snapshot(), catalog), "Table initializes")

	return table

func _card(table: HexBattleTable, behavior: String, side: int) -> Dictionary:
	var game := table.match_state.data

	game.serial += 1

	return {
		"id": table.catalog.id_for_world_key(behavior),
		"uid": "hc-%d" % game.serial,
		"owner": side,
		"originalOwner": side,
		"spent": {}
	}

func _unit(table: HexBattleTable, behavior: String, side: int, slot: int) -> Dictionary:
	var card := _card(table, behavior, side)
	var card_data := table.catalog.card_data(card)

	card.merge(
		{
			"slot": slot,
			"hp": card_data.hp,
			"maxHp": card_data.hp,
			"shield": 0,
			"mods": [],
			"attackBonus": 0,
			"playedTurn": 0,
			"playedOwnerTurn": 0
		}
	)
	table.match_state.data.players[side].board[slot] = card
	table.resolution.notify("refresh")

	return card

func _check_losing_attack(catalog: HexBattleCardCatalog) -> void:
	var table := _empty(catalog, "combat")
	var enemy := _unit(table, "carp", 0, 0)
	var last := _unit(table, "lobster", 1, 0)

	last.hp = 1
	table.match_state.data.players[1].losses = 5

	var before := table.match_state.snapshot()
	var policy := Policy.new()
	var action := policy.plan(table, 1)

	_check(not action.is_empty(), "AI finds a legal alternative")
	_check(action.get("kind") != "attack", "AI avoids sacrificing its final loss")
	_check(table.match_state.snapshot() == before, "Planning preserves the live match")
	_check(table.queries.unit(enemy.uid) != null, "Planning preserves enemy units")

func _check_defensive_placement(catalog: HexBattleCardCatalog) -> void:
	var table := _empty(catalog, "pre")
	var weak := _unit(table, "carp", 1, 3)
	var guard := _card(table, "oak", 1)

	weak.hp = 1
	table.match_state.data.players[1].hand.append(guard)

	var policy := Policy.new()
	var action := policy.plan(table, 1)

	_check(action.get("kind") == "play", "AI deploys a defender")
	_check(action.get("uid") == guard.uid, "AI selects the defensive unit")
	_check(action.get("index") == 0, "AI protects the fragile back-rank unit")

func _check_opening(catalog: HexBattleCardCatalog) -> void:
	var fixture: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Hex/Native/fixtures/seeded_openings.json")
	)
	var table := Table.new()

	table.initialize(fixture[0].game, catalog)
	table.turns.call_coin("heads")
	table.turns.choose_first(1)
	table.turns.keep()

	var policy := Policy.new()
	var started := Time.get_ticks_msec()

	for iteration in range(5):
		var game := table.match_state.data
		var side: int = (
			game.choice.player
			if game.choice != null
			else (game.stack.back().priority if not game.stack.is_empty() else game.active)
		)

		_check(policy.step(table, side), "Opening AI action " + str(iteration))
		_check(table.resolution.error.is_empty(), "Opening action resolves")

	print("Native AI: five opening actions in %d ms" % (Time.get_ticks_msec() - started))

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
