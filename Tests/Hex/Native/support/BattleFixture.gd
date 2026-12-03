extends RefCounted
## Small domain fixtures for UI tests; no code evaluation or access to session internals.
const Table = preload("res://Scripts/Hex/Rules/BattleTable.gd")

static func empty(phase := "pre") -> HexBattleTable:
	var state := HexBattleMatchState.new()
	var rules: HexStandardRules = load("res://Resources/Hex/Rules/standard.tres")

	state.create([], [], 67, rules, {"alchemy": true})
	state.data.turn = 5
	state.data.phase = phase
	state.data.coin = null

	for player in state.data.players:
		player.turns = 3

	var table := Table.new()

	assert(table.initialize(state.snapshot()), table.error)

	return table

static func card(table: HexBattleTable, behavior: String, side := 0) -> Dictionary:
	var game := table.match_state.data

	game.serial += 1

	return {
		"id": table.catalog.id_for_world_key(behavior),
		"uid": "hc-%d" % game.serial,
		"owner": side,
		"originalOwner": side,
		"spent": {}
	}

static func unit(table: HexBattleTable, behavior: String, side := 0, slot := 0) -> Dictionary:
	var instance := card(table, behavior, side)
	var definition := table.catalog.definition(instance)

	instance.merge(
		{
			"slot": slot,
			"hp": definition.hp,
			"maxHp": definition.hp,
			"shield": 0,
			"mods": [],
			"attackBonus": 0,
			"playedTurn": 0,
			"playedOwnerTurn": 0
		}
	)
	table.match_state.data.players[side].board[slot] = instance
	table.resolution.notify("refresh")

	return instance

static func install(session: RefCounted, table: HexBattleTable) -> bool:
	return session.request({"op": "load", "game": table.match_state.snapshot()}).get("ok", false)
