class_name HexBattleTurnFlow
extends RefCounted
## Owns the standard phase clock; effect handlers settle each queued transition.
var _match: HexBattleMatchState
var _rules: HexStandardRules
var _catalog: HexBattleCardCatalog
var _draw: HexBattleDrawService
var _events: HexBattleEvents
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	rules: HexStandardRules,
	catalog: HexBattleCardCatalog,
	draw_service: HexBattleDrawService,
	events: HexBattleEvents,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_rules = rules
	_catalog = catalog
	_draw = draw_service
	_events = events
	_resolution = resolution

func install() -> bool:
	return (
		_resolution.register_task("finishTurn", self, "_finish_turn", {"owner": "side"})
		and _resolution.register_task("phase", self, "_phase", {"phase": "phase"})
		and _resolution.register_task("planeReset", self, "_plane_reset", {"owner": "side"})
		and _resolution.register_task("draw", self, "_draw_turn", {"owner": "side"})
		and _resolution.register_task("noop", self, "_noop")
		and _resolution.register_task(
			"prompt", self, "_prompt", {"owner": "side", "label": "string", "options": "array"}
		)
	)

func call_coin(call: String) -> bool:
	var game := _match.data

	if game.phase != "coin" or call not in ["heads", "tails"]:
		return false

	var face := "heads" if HexBattleRandom.next_value(game) < 0.5 else "tails"

	game.coin = {"call": call, "face": face, "winner": 0 if call == face else 1}
	game.phase = "coinResult"
	_events.log_message("Coin: " + face + " · " + _events.owner_label(game.coin.winner) + " won.")

	return true

func choose_first(side: int) -> bool:
	var game := _match.data

	if game.phase != "coinResult" or side not in [0, 1] or (game.coin.winner == 1 and side != 1):
		return false

	game.first = side
	game.active = side
	game.phase = "opening"
	_draw.draw(0, _rules.opening_size)
	_draw.draw(1, _rules.opening_size)

	var bot: Dictionary = game.players[1]
	var count: int = bot.hand.filter(func(card): return _catalog.is_type(card, "Creature")).size()

	if count < 2 or count > 4:
		_redraw(1)
		bot.mulligan = true

	_events.log_message("You go first." if side == 0 else "The bot goes first.")

	return true

func mulligan(side: int) -> bool:
	var game := _match.data

	if side not in [0, 1] or game.phase != "opening" or game.players[side].mulligan:
		return false

	_redraw(side)
	game.players[side].mulligan = true

	if side == 0:
		begin_turn()

	return _resolution.error.is_empty()

func keep() -> bool:
	if _match.data.phase != "opening":
		return false

	begin_turn()

	return _resolution.error.is_empty()

func begin_turn() -> void:
	var game := _match.data

	if game.winner != null:
		return

	if game.turn >= _rules.round_limit * 2:
		game.winner = -1
		game.phase = "over"
		game.drawReason = "roundLimit"
		game.tasks = []
		game.stack = []
		game.choice = null
		_events.log_message("Draw · Match reached %d full rounds." % _rules.round_limit)

		return

	game.turn += 1
	game.players[game.active].turns += 1
	game.phase = "start"
	game.attacks = []
	_events.append(
		"announcement",
		{
			"text": "Your Turn" if game.active == 0 else "Enemy’s Turn",
			"tone": "player" if game.active == 0 else "enemy"
		}
	)
	_events.log_message(
		"Turn %d · %s." % [ceili(float(game.turn) / 2.0), _events.owner_label(game.active)]
	)

	var player: Dictionary = game.players[game.active]

	for card in player.board + player.artifacts:
		if card != null:
			_resolution.enqueue({"kind": "start", "uid": card.uid, "owner": game.active})

	if game.field != null:
		_resolution.enqueue({"kind": "fieldStart", "owner": game.active})

	_resolution.enqueue({"kind": "draw", "owner": game.active, "skip": game.turn == 1})
	_resolution.enqueue({"kind": "planeReset", "owner": game.active})
	_resolution.enqueue({"kind": "phase", "phase": "pre"})
	_resolution.pump()

func next_phase(side: int) -> bool:
	var game := _match.data

	if (
		side != game.active
		or game.winner != null
		or not game.stack.is_empty()
		or game.choice != null
	):
		return false

	match game.phase:
		"pre":
			game.phase = "combat"
			game.combatParticipants = []
			_resolution.notify("combat_phase", {"owner": side})
			_events.append("announcement", {"text": "Combat Phase", "tone": "phase"})
			_events.log_message("Choose attacks.")
			_resolution.queue_response({"kind": "combatStart", "actor": side})
		"combat":
			game.phase = "resolve"
			_resolution.enqueue({"kind": "combat"})
			_resolution.enqueue({"kind": "postEffects", "owner": side})
			_resolution.enqueue({"kind": "phase", "phase": "post"})
		"post":
			game.phase = "end"
			_resolution.enqueue({"kind": "endTurn"})
		_:
			return false

	return _resolution.pump()

func concede(side: int) -> bool:
	var game := _match.data

	if side not in [0, 1] or game.winner != null:
		return false

	game.winner = 1 - side
	game.phase = "over"
	game.choice = null
	game.tasks = []
	game.stack = []
	_events.log_message(_events.owner_label(side) + " conceded.")

	return true

func _redraw(side: int) -> void:
	var player: Dictionary = _match.data.players[side]

	player.deck = HexBattleRandom.shuffled(_match.data, player.deck + player.hand)
	player.hand = []
	_draw.draw(side, _rules.opening_size)

func _phase(job: Dictionary) -> void:
	var game := _match.data

	game.phase = job.phase

	if job.phase in ["pre", "post"]:
		_events.append(
			"announcement",
			{
				"text": "Pre-Combat Phase" if job.phase == "pre" else "Post-Combat Phase",
				"tone": "phase"
			}
		)

	if job.phase == "pre":
		_resolution.notify("pre_phase", {"owner": game.active})
		_events.log_message("Pre-combat · play cards.")

	if job.phase == "post":
		_events.log_message("Post-combat.")

func _draw_turn(job: Dictionary) -> void:
	_resolution.notify("before_turn_draw", job)

	if job.get("skip", false):
		_events.log_message("First player skips the opening draw.")

		return

	_draw.draw(job.owner)
	_events.log_message(_events.owner_label(job.owner) + " drew for turn.")
	_resolution.notify("after_turn_draw", job)

func _plane_reset(job: Dictionary) -> void:
	_match.data.players[job.owner].planePlayed = false

func _finish_turn(_job: Dictionary) -> void:
	var game := _match.data
	var player: Dictionary = game.players[game.active]

	if (
		not player.board.any(func(card): return card != null)
		and game.players[1 - game.active].board.any(func(card): return card != null)
	):
		player.exposure += 1
		_events.log_message(
			"%s ended empty · Exposure %d/3." % [_events.owner_label(game.active), player.exposure]
		)
		_events.append(
			"announcement",
			{
				"text": "%s · Exposure %d/3" % [_events.owner_label(game.active), player.exposure],
				"tone": "phase"
			}
		)

		if player.exposure >= _rules.exposure_limit:
			game.winner = 1 - game.active
			game.lossReason = "exposure"
			game.phase = "over"
			game.tasks = []
			game.stack = []
			game.choice = null
			_events.log_message(
				_events.owner_label(game.active) + " lost after three exposed turns."
			)

			return

	game.active = 1 - int(game.active)
	begin_turn()

func _prompt(job: Dictionary) -> void:
	_resolution.ask(
		job.owner, job.label, job.options, job.get("optional", false), job.get("required", false)
	)

func _noop(_job: Dictionary) -> void:
	pass
