extends SceneTree
const Catalog = preload("res://Scripts/Hex/Rules/BattleCardCatalog.gd")
const MatchState = preload("res://Scripts/Hex/Rules/BattleMatchState.gd")
const Queries = preload("res://Scripts/Hex/Rules/BattleQueries.gd")
const Legality = preload("res://Scripts/Hex/Rules/BattleLegality.gd")
const Events = preload("res://Scripts/Hex/Rules/BattleEvents.gd")
const Resolution = preload("res://Scripts/Hex/Rules/BattleResolution.gd")
const DrawService = preload("res://Scripts/Hex/Rules/BattleDrawService.gd")
const TurnFlow = preload("res://Scripts/Hex/Rules/BattleTurnFlow.gd")
const DrawRules = preload("res://Scripts/Hex/Rules/ItemDrawRules.gd")
var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog := Catalog.new()
	var rules = load("res://Resources/Hex/Rules/standard.tres")
	var cases: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Hex/Native/fixtures/opening_flow.json")
	)

	_check(catalog.load_catalog(), "Catalog loads")

	for fixture in cases:
		var match_state := MatchState.new()

		match_state.data = fixture.initial.duplicate(true)

		var queries := Queries.new(match_state, catalog, rules)
		var legality := Legality.new(match_state, catalog, queries, rules)
		var events := Events.new(match_state)
		var resolution := Resolution.new(match_state, queries, legality, events)
		var draw_service := DrawService.new(match_state, events, resolution)
		var turn_flow := TurnFlow.new(match_state, rules, catalog, draw_service, events, resolution)
		var draw_rules := DrawRules.new(match_state, catalog, queries, resolution, events)

		_check(turn_flow.install(), fixture.label + " core tasks install")
		_check(draw_rules.install(), fixture.label + " draw rules install")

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

func _dispatch(flow: HexBattleTurnFlow, command: Dictionary) -> bool:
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
