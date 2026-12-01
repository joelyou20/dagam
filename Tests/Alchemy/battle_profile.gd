extends SceneTree
const Session = preload("res://Scripts/Hex/HexSession.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var session = Session.new()

	if not session.initialize(true):
		push_error(session.last_error)
		quit(1)

		return

	session.runtime.evaluate(FileAccess.get_file_as_string("res://Tests/Alchemy/battle_profile.js"))

	session.runtime.evaluate(
		FileAccess.get_file_as_string("res://Tests/Alchemy/expansion_profile.js")
	)

	session.runtime.evaluate(FileAccess.get_file_as_string("res://Tests/Alchemy/town_profile.js"))

	session.runtime.evaluate(FileAccess.get_file_as_string("res://Tests/Alchemy/shore_profile.js"))

	for expression in [
		"AlchemyBattleTests.regressions()",
		"ItemExpansionTests.regressions()",
		"TownCardTests.regressions()",
		"ShoreCardTests.regressions()",
		"AlchemyBattleTests.match(42)",
		"AlchemyBattleTests.match(1337)",
		"ItemExpansionTests.match(215)",
		"ItemExpansionTests.match(918)",
		"TownCardTests.match(381)",
		"TownCardTests.match(741)",
		"ShoreCardTests.match(901)",
		"ShoreCardTests.match(1301)"
	]:
		var result = JSON.parse_string(
			session.runtime.evaluate("JSON.stringify(" + expression + ")")
		)

		if not result is Dictionary or result.has("error"):
			push_error(str(result))
			quit(1)

			return

		print("Alchemy battle ", expression, ": ", result)

	session.runtime = null
	session = null
	quit()
