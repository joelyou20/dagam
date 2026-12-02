extends SceneTree
const Session = preload("res://Scripts/Hex/HexSession.gd")
var checks := 0


class BrokenRuntime:
	extends RefCounted

	func evaluate(_source: String) -> String:
		return '{"error":"synthetic module failure"}'

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		quit(1)
		assert(value, message)

func run() -> void:
	var session := Session.new()

	check(session.initialize(true), "The complete item runtime initializes")
	check(session.catalog.cards.size() == 79, "All authored cards reach the runtime")
	check(
		not session._evaluate_script("res://Resources/Hex/Engine/missing-module.js"),
		"Missing modules fail immediately"
	)
	check(session.last_error.contains("missing-module.js"), "Startup error identifies its source")
	check(
		session.runtime == null and session.catalog.is_empty(),
		"Failed startup discards partial state"
	)
	check(session.initialize(true), "A failed session can initialize afresh")
	session.runtime = BrokenRuntime.new()
	check(
		not session._evaluate_script("res://Resources/Hex/Engine/item-expansion.js"),
		"Module evaluation errors fail initialization"
	)
	check(session.last_error.contains("item-expansion.js"), "Evaluation failure names the module")
	check(
		session.last_error.contains("synthetic module failure"),
		"Evaluation failure retains its cause"
	)
	check(
		session.runtime == null and session.state.is_empty(), "An incomplete runtime cannot be used"
	)
	print("Session startup boundary checks passed: ", checks)
	quit()
