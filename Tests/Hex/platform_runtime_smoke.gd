extends SceneTree

func _initialize() -> void:
	if not ClassDB.class_exists("HexRuntime"):
		fail("HexRuntime extension did not load")

		return

	var runtime: RefCounted = ClassDB.instantiate("HexRuntime")
	var result: String = runtime.evaluate("JSON.stringify({answer:21*2,modern:[1,2].at(-1)})")

	if result != '{"answer":42,"modern":2}':
		fail("Native JavaScript evaluation failed: " + result)

		return

	var bundle := FileAccess.get_file_as_string("res://Resources/Hex/Engine/battle.js")

	if runtime.evaluate(bundle) != "ready":
		fail("Battle bundle could not initialize")

		return

	print("Native extension loaded and evaluated the battle bundle on ", OS.get_name())
	quit()

func fail(message: String) -> void:
	push_error(message)
	quit(1)
