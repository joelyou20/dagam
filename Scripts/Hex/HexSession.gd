extends RefCounted
signal fault(message: String)
const SAVE := "user://dagam-hex-match-v1.json"
var runtime: RefCounted
var state: Dictionary = {}
var catalog: Dictionary = {}
var last_error := ""

var alchemy_mode := false

func initialize(alchemy := false) -> bool:
	alchemy_mode = alchemy
	state = {}
	catalog = {}
	last_error = ""

	if not ClassDB.class_exists("HexRuntime"):
		return _initialization_failed("Build addons/hex_runtime first; see docs/hex.md.")

	runtime = ClassDB.instantiate("HexRuntime")

	if not _evaluate_script("res://Resources/Hex/Engine/battle.js", "ready"):
		return false

	if alchemy_mode and not _initialize_item_content():
		return false

	catalog = request({"op": "catalog"})

	if catalog.is_empty():
		return _initialization_failed("Catalog request: " + last_error)

	return true

func _initialize_item_content() -> bool:
	for module in ["alchemy-training", "item-expansion", "town-expansion", "shore-expansion"]:
		if not _evaluate_script("res://Resources/Hex/Engine/" + module + ".js"):
			return false

	var path := "res://Resources/Alchemy/catalog.json"
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	var starter_path := "res://Resources/Hex/item_starter_deck.json"
	var starter = JSON.parse_string(FileAccess.get_file_as_string(starter_path))

	if not data is Dictionary or not data.get("cards") is Array:
		return _initialization_failed(path + ": expected a card catalog")

	if not starter is Array:
		return _initialization_failed(starter_path + ": expected a deck array")

	var result: String = runtime.evaluate(
		"HexAlchemy.install(" + JSON.stringify(data.cards) + "," + JSON.stringify(starter) + ")"
	)

	if result != "alchemy-ready":
		return _initialization_failed("Item rule installation: " + result)

	return true

func _evaluate_script(path: String, expected := "module-ready") -> bool:
	if not FileAccess.file_exists(path):
		return _initialization_failed(path + ": module is missing")

	var source := FileAccess.get_file_as_string(path)

	if source.is_empty():
		return _initialization_failed(path + ": module is empty or unreadable")

	if expected == "module-ready":
		source += '\n;"module-ready";'

	var result: String = runtime.evaluate(source)

	if result != expected:
		return _initialization_failed(path + ": " + result)

	return true

func _initialization_failed(message: String) -> bool:
	last_error = message
	runtime = null
	state = {}
	catalog = {}

	return false

func request(command: Dictionary) -> Dictionary:
	if runtime == null:
		last_error = "Battle runtime is not initialized."
		fault.emit(last_error)

		return {}

	var result = JSON.parse_string(
		runtime.evaluate("JSON.stringify(Hex.dispatch(" + JSON.stringify(command) + "))")
	)

	if not result is Dictionary or result.has("error"):
		last_error = (
			str(result.get("error", "Invalid response"))
			if result is Dictionary
			else "Invalid response"
		)
		fault.emit(last_error)

		return {}

	if result.get("state") != null:
		state = result.state

	return result

func save_match() -> bool:
	if alchemy_mode:
		return true

	var saved = request({"op": "save"})

	if not saved.has("game"):
		return false

	var payload := JSON.stringify(saved)
	var file := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)

	if file == null:
		return false

	file.store_string(
		JSON.stringify({"version": 1, "payload": payload, "checksum": payload.sha256_text()})
	)
	file.close()
	var dir := DirAccess.open("user://")

	if dir.file_exists("dagam-hex-match-v1.json"):
		dir.rename("dagam-hex-match-v1.json", "dagam-hex-match-v1.backup.json")

	return dir.rename("dagam-hex-match-v1.json.tmp", "dagam-hex-match-v1.json") == OK

func load_match() -> bool:
	if alchemy_mode:
		return false

	if not FileAccess.file_exists(SAVE):
		return false

	var envelope = JSON.parse_string(FileAccess.get_file_as_string(SAVE))

	if not envelope is Dictionary or envelope.get("version") != 1:
		last_error = "Unsupported saved match."

		return false

	var payload: String = envelope.get("payload", "")

	if payload.sha256_text() != envelope.get("checksum", ""):
		last_error = "Saved match damaged; backup preserved."

		return false

	var saved = JSON.parse_string(payload)

	if not saved is Dictionary or not saved.has("game"):
		return false

	return not request({"op": "load", "game": saved.game}).is_empty()
