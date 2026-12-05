extends SceneTree
const RecordedCommands = preload("res://Tests/Hex/Native/support/RecordedEffectCommands.gd")
const Table = preload("res://Scripts/Hex/Rules/HexBattleTable.gd")
const View = preload("res://Scripts/Hex/Rules/HexBattleView.gd")
var _checks := 0
var _failures: Array[String] = []
var _evidence := []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var cards_by_id := HexBattleCardCatalog.new()
	var decks := HexBattleDeckCatalog.new()
	var keywords := HexBattleKeywordCatalog.new()

	_check(cards_by_id.load_catalog(), "Definitions load")
	_check(decks.load_catalog(cards_by_id), "Decks load")
	_check(keywords.load_catalog(), "Keywords load")

	var cases: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Hex/Native/fixtures/public_views.json")
	)

	for recorded in cases:
		var fixture: Dictionary = RecordedCommands.translate(recorded)
		var table := Table.new()

		_check(table.initialize(fixture.game, cards_by_id), fixture.label + " composes")

		var view := View.new(table, keywords.by_id(), decks.starter())
		var actual = JSON.parse_string(JSON.stringify(_normalize(view.snapshot())))
		var expected = JSON.parse_string(JSON.stringify(_normalize(fixture.state)))

		if actual != expected:
			_evidence.append({"label": fixture.label, "actual": actual, "expected": expected})

		_check(actual == expected, fixture.label + " UI contract")

	if not _evidence.is_empty():
		var file := FileAccess.open("user://native-view-failures.json", FileAccess.WRITE)

		file.store_string(JSON.stringify(_evidence))
		file.close()

	for failure in _failures:
		push_error(failure)

	print("Native public view: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _normalize(value: Variant) -> Variant:
	if value is Array:
		return value.map(_normalize)

	if value is Dictionary:
		var result := {}

		for key in value:
			if key not in ["description", "label"]:
				result[key] = _normalize(value[key])

		# The native task adds an explicit source UID where the old task supplied
		# only its identical visualSource. Both identify the same source card.

		if result.get("visualSource") is Dictionary:
			if result.get("source") == result.visualSource.get("uid"):
				result.erase("source")

		return result

	return value

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)
