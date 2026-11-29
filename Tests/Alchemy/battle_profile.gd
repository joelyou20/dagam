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

	for expression in ["regressions()", "match(42)", "match(1337)"]:
		var result = JSON.parse_string(
			session.runtime.evaluate("JSON.stringify(AlchemyBattleTests." + expression + ")")
		)

		if not result is Dictionary or result.has("error"):
			push_error(str(result))
			quit(1)

			return

		print("Alchemy battle ", expression, ": ", result)

	session.runtime = null
	session = null
	quit()
