extends SceneTree
const MatchState = preload("res://Scripts/Battle/Rules/BattleMatchState.gd")

func _initialize() -> void:
	var rules = load("res://Resources/Battle/Rules/standard.tres")
	var fixtures: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Battle/Native/fixtures/seeded_openings.json")
	)

	for fixture in fixtures:
		var expected: Dictionary = fixture.game
		var decks := []

		for side in range(2):
			var original: Array = expected.players[side].deck.duplicate(true)

			original.sort_custom(
				func(a, b): return int(a.uid.trim_prefix("hc-")) < int(b.uid.trim_prefix("hc-"))
			)
			decks.append(original.map(func(card): return card.id))

		var actual := MatchState.new()

		actual.create(decks[0], decks[1], int(fixture.seed), rules, expected.context)
		var normalized = JSON.parse_string(JSON.stringify(actual.snapshot()))

		if normalized != expected:
			push_error("Native setup differs for seed %d" % int(fixture.seed))
			quit(1)

			return

	print("Native match construction parity: five seeds passed")
	quit()
