extends SceneTree
const Table = preload("res://Scripts/Hex/Rules/HexBattleTable.gd")
const BattleProjection = preload("res://Tests/Hex/Native/support/BattleProjection.gd")
const RecordedCommands = preload("res://Tests/Hex/Native/support/RecordedEffectCommands.gd")
var _failures: Array[String] = []
var _checks := 0
var _evidence := []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var cases: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Hex/Native/fixtures/card_traces.json")
	)

	for recorded in cases:
		var fixture: Dictionary = RecordedCommands.translate(recorded)

		fixture.expected = BattleProjection.recorded_projection(fixture.expected)
		var table := Table.new()

		if not table.initialize(fixture.initial):
			_check(false, fixture.label + " installs")

			continue

		var accepted := _apply(table, fixture.action, fixture.args)
		var actual = JSON.parse_string(
			JSON.stringify(BattleProjection.project(table.match_state.data))
		)

		if fixture.accepted != null:
			_check(accepted == fixture.accepted, fixture.label + " acceptance")

		if actual != fixture.expected:
			_evidence.append(
				{"label": fixture.label, "actual": actual, "expected": fixture.expected}
			)

		_check(
			actual == fixture.expected,
			fixture.label + " outcomes: " + BattleProjection.differences(actual, fixture.expected)
		)
		_check(
			table.resolution.error.is_empty(),
			fixture.label + " resolves: " + table.resolution.error
		)

	if not _evidence.is_empty():
		var file := FileAccess.open("user://native-card-failures.json", FileAccess.WRITE)

		file.store_string(JSON.stringify(_evidence))
		file.close()

	for failure in _failures:
		push_error(failure)

	print("Native card traces: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _apply(table: RefCounted, action: String, args: Array) -> bool:
	var accepted := true

	match action:
		"hexRefresh":
			table.resolution.notify("refresh")
		"hexEntry":
			table.actions.entry_effects(_resolve_card(table, args[0]))
		"hexDraw":
			table.draw.draw(args[0], args[1] if args.size() > 1 else 1)
		"hexExecute":
			accepted = table.resolution.execute(args[0])
		"hexExecuteTask":
			accepted = table.resolution.execute_task(args[0])
			table.resolution.notify("refresh")
		"hexChoose":
			accepted = table.resolution.choose(args[0], args[1])
		"hexPass":
			accepted = table.resolution.pass_response(args[0])
		"hexPlay":
			accepted = table.actions.play(args[0], args[1], args[2] if args.size() > 2 else 0)
		"hexActivate":
			accepted = table.actions.activate(args[0], args[1])
		"hexPump":
			accepted = table.resolution.pump()
		"hexReturn":
			table.lifecycle.return_to_hand(_resolve_card(table, args[0]))
		"hexDamage":
			table.damage.damage(args[0])
		"hexNext":
			accepted = table.turns.next_phase(args[0])
		"hexSwap":
			accepted = table.actions.swap(args[0], args[1], args[2])
		"hexStun":
			table.status.stun(_resolve_card(table, args[0]))
		"hexStartEffect":
			table.resolution.notify("card_start", {"card": _resolve_card(table, args[0])})
		"hexAbilityDamage":
			accepted = table.damage.ability_damage(
				args[0], args[1], args[2], args[3], args[4] if args.size() > 4 else {}
			)
		"hexDeaths":
			table.lifecycle.deaths(args[0] if args.size() > 0 else [])
		_:
			_check(false, "Unimplemented trace action " + action)
			accepted = false

	return accepted

func _resolve_card(table: RefCounted, source: Dictionary) -> Dictionary:
	var card = table.queries.card(source.uid)

	return source if card == null else card

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
