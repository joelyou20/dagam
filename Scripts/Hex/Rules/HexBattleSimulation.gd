class_name HexBattleSimulation
extends RefCounted
## A forward model owns its own table; catalog and rule Resources remain shared.
const Hints = preload("res://Scripts/Hex/Rules/HexBattleAIHints.gd")
const EffectHints = preload("res://Scripts/Hex/Rules/HexEffectAIHints.gd")
var table: HexBattleTable
var hints: HexBattleAIHints
var observer: int
var _effect_hints: HexEffectAIHints

func initialize(source: HexBattleTable, perspective: int) -> bool:
	table = source
	observer = perspective
	hints = Hints.new(table.match_state, table.catalog, table.queries, observer)
	_effect_hints = EffectHints.new(
		table.match_state, table.catalog, table.queries, table.stats, table.legality, hints
	)

	return _effect_hints.install()

func fork() -> HexBattleSimulation:
	return _from_data(table.match_state.snapshot())

func visible_copy(side: int) -> HexBattleSimulation:
	var data := table.match_state.snapshot()

	data.seed = 173
	data.fx = []
	data.log = []
	data.context = {"opponentAI": "classic", "alchemy": true}

	if data.has("botPlayHistory"):
		data.botPlayHistory[str(1 - side)] = []

	for zone in ["hand", "deck"]:
		var concealed := []

		for index in range(data.players[1 - side][zone].size()):
			concealed.append(
				{
					"id": table.catalog.cards()[0].id,
					"uid": "unknown-%s-%d" % [zone, index],
					"owner": 1 - side,
					"spent": {}
				}
			)

		data.players[1 - side][zone] = concealed

	data.players[side].deck.sort_custom(
		func(a, b): return a.uid < b.uid if a.id == b.id else a.id < b.id
	)

	return _from_data(data)

func apply(side: int, action: Dictionary) -> bool:
	var result := false

	match action.kind:
		"choice":
			result = table.resolution.choose(side, action.index)
		"pass":
			result = table.resolution.pass_response(side)
		"play":
			result = _play(side, action.uid, action.index)
		"active":
			result = table.actions.activate(side, action.index)
		"attack":
			result = table.combat.declare(side, action.attacker, action.target)
		"next":
			result = table.turns.next_phase(side)

	return result

func simulate(side: int, action: Dictionary) -> HexBattleSimulation:
	var result := fork()

	if result == null or not result.apply(side, action):
		return null

	result.settle()
	result.table.match_state.data.fx = []
	result.table.match_state.data.log = []

	return result

func settle() -> void:
	var game := table.match_state.data

	for iteration in range(40):
		if game.winner != null:
			break

		if game.choice != null:
			var selected := 0
			var score := -INF

			for index in range(game.choice.options.size()):
				var candidate := hints.choice_score(game.choice.options[index])

				if candidate > score:
					score = candidate
					selected = index

			if not table.resolution.choose(game.choice.player, selected):
				break
		elif not game.stack.is_empty():
			if not table.resolution.pass_response(game.stack.back().priority):
				break
		elif not game.tasks.is_empty():
			if not table.resolution.pump():
				break
		else:
			break

func repeated_play(side: int, uid: String, index: int) -> bool:
	var game := table.match_state.data
	var history: Dictionary = game.get("botPlayHistory", {})

	return (
		history.get("turn", -1) == game.turn
		and history.get(str(side), []).has(_play_key(side, uid, index))
	)

func _play(side: int, uid: String, index: int) -> bool:
	if repeated_play(side, uid, index):
		return false

	var key := _play_key(side, uid, index)

	if not table.actions.play(side, uid, index):
		return false

	var game := table.match_state.data

	if game.get("botPlayHistory", {}).get("turn", -1) != game.turn:
		game.botPlayHistory = {"turn": game.turn, "0": [], "1": []}

	var history: Array = game.botPlayHistory[str(side)]

	history.append(key)

	if history.size() > 128:
		history.pop_front()

	return true

func _play_key(side: int, uid: String, index: int) -> String:
	var game := table.match_state.data
	var player: Dictionary = game.players[side]
	var enemy: Dictionary = game.players[1 - side]

	return JSON.stringify(
		{
			"uid": uid,
			"index": index,
			"phase": game.phase,
			"planes": player.planes,
			"hand": player.hand,
			"board": player.board,
			"artifacts": player.artifacts,
			"discard": player.discard,
			"deck": player.deck.size(),
			"enemyBoard": enemy.board,
			"enemyArtifacts": enemy.artifacts,
			"enemyDiscard": enemy.discard,
			"enemyHand": enemy.hand.size(),
			"enemyDeck": enemy.deck.size(),
			"losses": [player.losses, enemy.losses],
			"exposure": [player.exposure, enemy.exposure],
			"field": game.field
		}
	)

func _from_data(data: Dictionary) -> HexBattleSimulation:
	var copy := HexBattleTable.new()

	if not copy.initialize(data, table.catalog):
		return null

	var simulation := HexBattleSimulation.new()

	return simulation if simulation.initialize(copy, observer) else null
