extends SceneTree
const Table = preload("res://Scripts/Battle/Rules/BattleTable.gd")
const RecordedCommands = preload("res://Tests/Battle/Native/support/RecordedEffectCommands.gd")
const Policy = preload("res://Scripts/Battle/Rules/BattleAI.gd")
const Simulation = preload("res://Scripts/Battle/Rules/BattleSimulation.gd")
var _checks := 0
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var fixtures: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Battle/Native/fixtures/ai_queries.json")
	)
	var catalog := BattleCardCatalog.new()

	_check(catalog.load_catalog(), "Catalog loads")

	for recorded in fixtures:
		var fixture: Dictionary = RecordedCommands.translate(recorded)
		var table := Table.new()
		var policy := Policy.new()
		var state := Simulation.new()

		_check(table.initialize(fixture.game, catalog), fixture.label + " table installs")
		_check(state.initialize(table, 1), fixture.label + " hints install")

		for side in range(2):
			_check(
				is_equal_approx(policy.value(state, side), float(fixture.values[side])),
				fixture.label + " material evaluation"
			)
			_check(
				_normalized(policy.candidates(state, side)) == fixture.candidates[side],
				fixture.label + " candidate moves side " + str(side)
			)

			var active := table.actions.active_options(side)

			_check(active.size() == fixture.active[side].size(), fixture.label + " active count")

			for index in range(mini(active.size(), fixture.active[side].size())):
				_check(
					is_equal_approx(
						state.hints.choice_score(active[index]), float(fixture.active[side][index])
					),
					fixture.label + " active score"
				)

		for card in fixture.cards:
			_check(
				is_equal_approx(
					state.hints.card_value(table.queries.card(card.uid)), float(card.value)
				),
				fixture.label + " card value"
			)

		if table.match_state.data.choice != null:
			for index in range(fixture.choices.size()):
				_check(
					is_equal_approx(
						state.hints.choice_score(table.match_state.data.choice.options[index]),
						float(fixture.choices[index])
					),
					fixture.label + " choice score"
				)

	_check_observation(catalog, fixtures[0].game)

	for failure in _failures:
		push_error(failure)

	print("Native AI queries: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _check_observation(catalog: BattleCardCatalog, game: Dictionary) -> void:
	var table := Table.new()
	var state := Simulation.new()

	table.initialize(game, catalog)
	state.initialize(table, 1)

	var before := table.match_state.snapshot()
	var visible := state.visible_copy(1)

	_check(table.match_state.snapshot() == before, "Observing does not mutate the live match")
	_check(visible.table.match_state.data.seed == 173, "Planning does not reveal live RNG")
	_check(
		visible.table.match_state.data.players[0].hand.all(
			func(card): return card.id == catalog.id_for_world_key("rock")
		),
		"Opponent hand identities are concealed"
	)

func _normalized(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
