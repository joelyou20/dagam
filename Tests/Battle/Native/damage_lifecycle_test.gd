extends SceneTree
const BattleProjection = preload("res://Tests/Battle/Native/support/BattleProjection.gd")
const Table = preload("res://Scripts/Battle/Rules/BattleTable.gd")
var _failures: Array[String] = []
var _checks := 0
var _evidence := []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var cases: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Battle/Native/fixtures/damage_lifecycle.json")
	)

	for fixture in cases:
		var table := Table.new()

		_check(table.initialize(fixture.initial), fixture.label + " installs")

		for step in fixture.steps:
			var accepted := _act(table, step.command)
			var actual = JSON.parse_string(
				JSON.stringify(BattleProjection.project(table.match_state.data))
			)
			var label: String = fixture.label + "/" + step.command.op

			if actual != step.expected:
				_evidence.append({"label": label, "actual": actual, "expected": step.expected})

			_check(accepted == step.accepted, label + " acceptance")
			_check(
				actual == step.expected,
				label + " outcomes: " + BattleProjection.differences(actual, step.expected)
			)
			_check(table.resolution.error.is_empty(), label + " resolves")

	if not _evidence.is_empty():
		var file := FileAccess.open("user://native-failures.json", FileAccess.WRITE)

		file.store_string(JSON.stringify(_evidence))
		file.close()

	for failure in _failures:
		push_error(failure)

	print("Native damage/lifecycle: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _act(table: RefCounted, command: Dictionary) -> bool:
	var target = table.queries.unit(command.get("target", ""))

	match command.op:
		"shield":
			table.status.shield(target, command.amount)
		"heal":
			table.status.heal(target, command.amount)
		"buff":
			table.status.buff(target, command.amount, command.get("until", -1))
		"stun":
			table.status.stun(target)
		"clean":
			table.status.clean(target)
		"affect":
			var allowed: bool = table.status.can_affect(
				command.owner, target, command.source, true, command.harmful
			)

			if allowed:
				table.status.buff(target, -1)

			return allowed
		"damage":
			table.damage.damage(command.hits)
		"ability":
			return table.damage.ability_damage(
				command.owner, command.target, command.amount, command.source, {"special": true}
			)
		"return":
			table.lifecycle.return_to_hand(target)
		"destroy":
			target.hp = 0
			table.lifecycle.deaths([target.uid] if command.get("noLoss", false) else [])
		"refresh":
			table.resolution.notify("refresh")
		"removeGear":
			target.eq = null
			table.resolution.notify("refresh")
		"attack":
			return table.combat.declare(command.owner, command.attacker, command.target)
		"next":
			return table.turns.next_phase(command.owner)
		_:
			_check(false, "Unknown test action " + command.op)

			return false

	return true

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
