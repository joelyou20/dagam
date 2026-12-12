extends SceneTree
const Session = preload("res://Scripts/Battle/BattleSession.gd")
var _checks := 0
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var session := Session.new()

	_check(session.initialize(), "Native session initializes")
	_check(session.catalog.cards.size() == 81, "Current catalog has 81 cards")
	_check(
		not (
			session
			. request(
				{
					"op": "new",
					"seed": 42,
					"deck": preload("res://Resources/Battle/Rules/meadow_loan.tres").cards
				}
			)
			. is_empty()
		),
		"Native match starts"
	)

	var before: Dictionary = session.request({"op": "save"}).game
	var openings: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Battle/Native/fixtures/seeded_openings.json")
	)

	_check(_normalized(before) == openings[2].game, "New command matches the existing seeded setup")
	_reject(session, {"bad": true}, "Malformed match rejected")
	_reject(session, _changed(before, "active", 2), "Invalid active side rejected")
	_reject(session, _changed(before, "phase", "power"), "Retired phase rejected")

	var duplicate: Dictionary = before.duplicate(true)

	duplicate.players[0].deck[0].uid = duplicate.players[1].deck[0].uid
	_reject(session, duplicate, "Duplicate instance rejected")

	var unknown: Dictionary = before.duplicate(true)

	unknown.players[0].deck[0].id = "LT-001"
	_reject(session, unknown, "Archived card rejected")

	var bad_task: Dictionary = before.duplicate(true)

	bad_task.tasks.append({"kind": "phase", "phase": "not-a-phase"})
	_reject(session, bad_task, "Invalid queued transition rejected")
	bad_task.tasks = [{"kind": "item", "op": "heal", "owner": 0}]
	_reject(session, bad_task, "Incomplete ability payload rejected")
	bad_task.tasks = [{"kind": "not-registered"}]
	_reject(session, bad_task, "Unknown ability handler rejected")

	var malformed: Dictionary = before.duplicate(true)

	malformed.context.dailyModifiers = true
	_reject(session, malformed, "Malformed mode metadata rejected without a runtime error")
	malformed = before.duplicate(true)
	malformed.seed = NAN
	_reject(session, malformed, "Non-finite state rejected")
	malformed = before.duplicate(true)
	malformed.context.practice_game = {"bad": true}
	_reject(session, malformed, "Malformed suspended practice rejected")

	for enemy in ["retired-deck", {}, 1]:
		_check(session.request({"op": "new", "enemy": enemy}).is_empty(), "Invalid enemy rejected")
		_check(session.request({"op": "save"}).game == before, "Rejected enemy preserves the match")

	_check(session.request({"op": "coin", "call": "heads"}).ok, "Coin command")
	_check(
		session.request({"op": "first", "side": session.state.coin.winner}).ok,
		"First-player command"
	)
	_check(session.request({"op": "mulligan"}).ok, "Mulligan immediately begins turn")
	_check(session.state.phase == "pre", "Native view reaches pre-combat")
	_check(session.state.turn == 1, "Displayed round starts at one")
	_check(session.state.players[1].hand.is_empty(), "Enemy hand remains concealed")

	var saved := session.request({"op": "save"})
	var view := session.request({"op": "view"})

	view.state.players[0].losses = 99
	_check(session.request({"op": "save"}).game == saved.game, "Returned views cannot mutate rules")
	var reloaded := session.request({"op": "load", "game": saved.game})

	_check(reloaded.get("ok", false), "Valid current match reloads: " + session.last_error)
	_check(session.request({"op": "ack"}).ok, "Event acknowledgement")

	var retained: Dictionary = session.request({"op": "save"}).game

	_check(session.request({"op": "unknown"}).is_empty(), "Unknown command fails clearly")
	_check(session.request({"op": "save"}).game == retained, "Rejected command rolls back")
	session.clear()
	_check(session.state.is_empty(), "Clear removes the presented match")
	_check(session.request({"op": "save"}).game == null, "Clear removes the authoritative match")

	for failure in _failures:
		push_error(failure)

	print("Native session boundary: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _reject(session: RefCounted, game: Dictionary, label: String) -> void:
	var before: Dictionary = session.request({"op": "save"}).game

	_check(session.request({"op": "load", "game": game}).is_empty(), label)
	_check(not session.last_error.is_empty(), label + " reports a cause")
	_check(session.request({"op": "save"}).game == before, label + " preserves live state")

func _changed(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var result := source.duplicate(true)

	result[key] = value

	return result

func _normalized(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
