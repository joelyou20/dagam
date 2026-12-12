extends SceneTree
const Catalog = preload("res://Scripts/Battle/Rules/BattleCardCatalog.gd")
const MatchState = preload("res://Scripts/Battle/Rules/BattleMatchState.gd")
const Queries = preload("res://Scripts/Battle/Rules/BattleQueries.gd")
const Stats = preload("res://Scripts/Battle/Rules/BattleStatService.gd")
const Table = preload("res://Scripts/Battle/Rules/BattleTable.gd")
const Legality = preload("res://Scripts/Battle/Rules/BattleLegality.gd")
var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for name in DirAccess.get_files_at("res://Scripts/Battle/Rules"):
		if name.ends_with(".gd"):
			var script = load("res://Scripts/Battle/Rules/" + name)

			_check(script != null and script.can_instantiate(), "Native script loads: " + name)

	var catalog := Catalog.new()

	_check(catalog.load_catalog(), "Resource catalog loads")
	var recorded_cards: Array = _read("catalog.json")
	var recorded_ids := recorded_cards.map(func(card): return card.id)

	_check(
		(
			_rules_data(catalog.cards().filter(func(card): return card.id in recorded_ids))
			== _rules_data(recorded_cards)
		),
		"Recorded cards retain their printed rules and stats"
	)

	var rules = load("res://Resources/Battle/Rules/standard.tres")

	for fixture in _read("read_rules.json"):
		var match_state := MatchState.new()

		match_state.data = fixture.game.duplicate(true)

		var table := Table.new()

		_check(
			table.initialize(match_state.snapshot(), catalog),
			fixture.label + " effect handlers register"
		)
		var queries := table.queries
		var stats := table.stats
		var legality := table.legality

		for expected in fixture.units:
			var card: Dictionary = queries.unit(expected.uid)
			var label: String = fixture.label + "/" + expected.uid

			_check(_normalized(stats.stats(card)) == expected.stats, label + " stats")
			_check(legality.ready(card) == expected.ready, label + " ready")
			_check(
				legality.targets(card).map(func(target): return target.uid) == expected.targets,
				label + " attack targets"
			)
			_check(queries.ward_remaining(card) == expected.ward, label + " Ward")
			_check(queries.sleep_remaining(card) == expected.sleep, label + " Sleep")
			_check(catalog.types(card) == expected.types, label + " types")

			for key in expected.keywords:
				_check(queries.keyword(card, key) == expected.keywords[key], label + " " + key)

	_check_catalog_isolation(catalog)
	_check_decks(catalog)

	for failure in _failures:
		push_error(failure)

	print("Native read rules: %d checks; %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _check_catalog_isolation(catalog: BattleCardCatalog) -> void:
	var card := catalog.card_data("IT-004")

	card.name = "Changed"
	card.types.clear()
	_check(catalog.card_data("IT-004").name == "Lily", "Definition names are isolated")
	_check(catalog.has_type({"id": "IT-004"}, "Flower"), "Definition arrays are isolated")

	var broken := catalog.cards()

	broken[0].effects = [{"kind": -1}]
	_check(not catalog.install(broken), "Invalid catalog rejected")
	_check(catalog.card_data("IT-004").name == "Lily", "Rejected catalog preserves current data")

func _check_decks(catalog: BattleCardCatalog) -> void:
	var starter: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Battle/item_starter_deck.json")
	)

	_check(catalog.check_deck(starter).valid, "Starter is valid")
	_check(catalog.check_deck([], true).valid, "Empty draft is valid")
	_check(not catalog.check_deck([]).valid, "Empty complete deck is invalid")
	_check(not catalog.check_deck("wrong").valid, "Malformed deck rejected")
	starter[0] = "missing"
	_check(not catalog.check_deck(starter).valid, "Unknown card rejected")
	starter.fill("IT-001")
	_check(not catalog.check_deck(starter).valid, "Copy limit enforced")

func _read(name: String) -> Variant:
	return JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Battle/Native/fixtures/" + name)
	)

func _normalized(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failures.append(message)

func _rules_data(cards: Array) -> Array:
	var result := cards.duplicate(true)

	for card in result:
		card.erase("battle_behavior")
		card.erase("effects")
		card.erase("ward_grant")
		card.erase("subtype")

	return _normalized(result)
