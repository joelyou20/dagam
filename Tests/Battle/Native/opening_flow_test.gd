extends SceneTree
const Catalog = preload("res://Scripts/Battle/Rules/BattleCardCatalog.gd")
const MatchState = preload("res://Scripts/Battle/Rules/BattleMatchState.gd")
const Queries = preload("res://Scripts/Battle/Rules/BattleQueries.gd")
const Legality = preload("res://Scripts/Battle/Rules/BattleLegality.gd")
const Events = preload("res://Scripts/Battle/Rules/BattleEvents.gd")
const Resolution = preload("res://Scripts/Battle/Rules/BattleResolution.gd")
const DrawService = preload("res://Scripts/Battle/Rules/BattleDrawService.gd")
const TurnFlow = preload("res://Scripts/Battle/Rules/BattleTurnFlow.gd")
const Table = preload("res://Scripts/Battle/Rules/BattleTable.gd")
var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog := Catalog.new()
	var rules = load("res://Resources/Battle/Rules/standard.tres")
	var cases: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Battle/Native/fixtures/opening_flow.json")
	)

	_check(catalog.load_catalog(), "Catalog loads")

	for fixture in cases:
		var table := Table.new()

		_check(table.initialize(fixture.initial, catalog), fixture.label + " installs")

		var match_state := table.match_state
		var turn_flow := table.turns

		for step in fixture.steps:
			var accepted := _dispatch(turn_flow, step.command)
			var actual = JSON.parse_string(JSON.stringify(match_state.snapshot()))
			var label: String = fixture.label + "/" + step.command.op

			_check(accepted == step.ok, label + " accepted")

			_check(actual == step.game, label + " state: " + _differences(actual, step.game))

	for failure in _failures:
		push_error(failure)

	print("Native opening flow: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _dispatch(flow: BattleTurnFlow, command: Dictionary) -> bool:
	match command.op:
		"coin":
			return flow.call_coin(command.call)
		"first":
			return flow.choose_first(command.side)
		"keep":
			return flow.keep()
		"mulligan":
			return flow.mulligan(0)
		"concede":
			return flow.concede(0)

	return false

func _differences(actual: Dictionary, expected: Dictionary) -> String:
	var keys := actual.keys()

	for key in expected:
		if not keys.has(key):
			keys.append(key)

	return str(keys.filter(func(key): return actual.get(key) != expected.get(key)))

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
