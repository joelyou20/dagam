extends RefCounted
## Application command boundary for the native Standard battle engine.
signal fault(message: String)
const Table = preload("res://Scripts/Battle/Rules/BattleTable.gd")
const Decks = preload("res://Scripts/Battle/Rules/BattleDeckCatalog.gd")
const Keywords = preload("res://Scripts/Battle/Rules/BattleKeywordCatalog.gd")
const View = preload("res://Scripts/Battle/Rules/BattleView.gd")
const Validator = preload("res://Scripts/Battle/Rules/BattleStateValidator.gd")
const Schema = preload("res://Scripts/Battle/Rules/BattleValueSchema.gd")
const Policy = preload("res://Scripts/Battle/Rules/BattleAI.gd")
const SaveFile = preload("res://Scripts/Persistence/AtomicSaveFile.gd")
const SAVE := "user://dagam-card-match-v2.dat"
const LEGACY_SAVE := "user://dagam-hex-match-v2.dat"
var state: Dictionary = {}
var catalog: Dictionary = {}
var last_error := ""
var _card_catalog: BattleCardCatalog
var _decks: BattleDeckCatalog
var _keywords: BattleKeywordCatalog
var _table: BattleTable
var _view: BattleView
var _policy := Policy.new()

func initialize() -> bool:
	clear()
	_card_catalog = null
	_decks = null
	_keywords = null
	catalog = {}
	last_error = ""

	var card_catalog := BattleCardCatalog.new()
	var decks := Decks.new()
	var keywords := Keywords.new()

	if not card_catalog.load_catalog():
		_fail("Battle content: " + "; ".join(card_catalog.errors))

		return false

	if not decks.load_catalog(card_catalog) or not keywords.load_catalog():
		_fail("Battle deck or keyword resources: " + "; ".join(decks.errors + keywords.errors))

		return false

	_card_catalog = card_catalog
	_decks = decks
	_keywords = keywords
	catalog = {
		"cards": card_catalog.cards(),
		"keywords": keywords.entries(),
		"archetypes": [],
		"starter": decks.starter(),
		"enemies": decks.opponents()
	}

	return true

func clear() -> void:
	_table = null
	_view = null
	state = {}

func request(command: Dictionary) -> Dictionary:
	if _card_catalog == null:
		return _fail("Battle session is not initialized.")

	if not Schema.json_tree(command) or not command.get("op") is String:
		return _fail("Invalid battle command.")

	last_error = ""

	if command.op in ["catalog", "deckcheck", "developdeck"]:
		return _metadata_command(command)

	if command.op in ["new", "load", "save"]:
		return _lifecycle_command(command)

	return _live_command(command)

func _metadata_command(command: Dictionary) -> Dictionary:
	match command.op:
		"catalog":
			return catalog.duplicate(true)
		"deckcheck":
			return _card_catalog.check_deck(
				command.get("cards"), command.get("draft", false) == true
			)
		"developdeck":
			return _develop_deck(command.get("cards"))

	return {}

func _lifecycle_command(command: Dictionary) -> Dictionary:
	match command.op:
		"new":
			return _new_match(command)
		"load":
			return _load_match(command.get("game"))
		"save":
			return {"version": 1, "game": _table.match_state.snapshot() if _table != null else null}

	return {}

func _live_command(command: Dictionary) -> Dictionary:
	if _table == null:
		return {"ok": true, "state": null} if command.op == "view" else _fail("No active match.")

	var previous := _table.match_state.snapshot()
	var accepted := _apply(command)

	if not _table.resolution.error.is_empty():
		var message := _table.resolution.error

		_table.match_state.data = previous
		_table.resolution.error = ""

		return _fail(message)

	state = _view.snapshot()

	return {"ok": accepted, "state": state.duplicate(true)}

func save_match() -> bool:
	if _table == null:
		return false

	return SaveFile.write(SAVE, {"version": 1, "game": _table.match_state.snapshot()})

func load_match() -> bool:
	var path := SAVE if FileAccess.file_exists(SAVE) else LEGACY_SAVE

	if not FileAccess.file_exists(path):
		return false

	var result: Dictionary = SaveFile.read(path)

	if not result.ok or result.data.get("version") != 1:
		_fail(result.get("message", "Unsupported saved match."))

		return false

	return not _load_match(result.data.get("game")).is_empty()

func _new_match(command: Dictionary) -> Dictionary:
	if (
		command.has("enemy")
		and (
			not command.enemy is String
			or not _decks.opponents().any(func(deck): return deck.id == command.enemy)
		)
	):
		return _fail("Unknown opponent deck.")

	var deck = command.get("deck", _decks.starter())
	var checked := _card_catalog.check_deck(deck)

	if not checked.valid:
		return _fail(" ".join(checked.errors))

	var encounter = command.get("encounter")

	if encounter != null and (not encounter is Dictionary or not _encounter_layout(encounter)):
		return _fail("Invalid encounter layout.")

	var seed = command.get("seed", int(Time.get_unix_time_from_system()))

	if not Schema.integer(seed, 0):
		return _fail("Invalid random seed.")

	var data := BattleMatchState.new()
	var rules: BattleStandardRules = load("res://Resources/Battle/Rules/standard.tres")

	data.create(
		deck,
		_decks.enemy(),
		int(seed),
		rules,
		{
			"collection": true,
			"opponentAI": "ascended",
			"playerDeck": deck.duplicate(),
			"encounter": encounter
		}
	)
	var practice = command.get("practice")

	if practice != null:
		if not _valid_practice(practice):
			return _fail("Invalid suspended practice match.")

		data.data.context.practice_game = practice.duplicate(true)

	return _load_match(data.snapshot())

func _valid_practice(data: Variant) -> bool:
	if not data is Dictionary or not Schema.json_tree(data):
		return false

	var candidate := Table.new()

	if not candidate.initialize(data, _card_catalog):
		return false

	var validation := Validator.new(_card_catalog, candidate.rules)

	return validation.validate(candidate) and not data.context.has("practice_game")

func _load_match(data: Variant) -> Dictionary:
	if not data is Dictionary or not Schema.json_tree(data):
		return _fail("Invalid serialized battle.")

	var candidate := Table.new()

	if not candidate.initialize(SaveNamingMigration.match_state(data), _card_catalog):
		return _fail(
			(
				candidate.error
				if not candidate.error.is_empty()
				else "Unable to compose native battle rules."
			)
		)

	var validation := Validator.new(_card_catalog, candidate.rules)

	if not validation.validate(candidate):
		return _fail(validation.error)

	var practice = candidate.match_state.data.context.get("practice_game")

	if practice != null and not _valid_practice(practice):
		return _fail("Invalid suspended practice match.")

	candidate.match_state.data.context.opponentAI = "ascended"
	candidate.events.acknowledge()

	if (
		candidate.match_state.data.phase == "opening"
		and candidate.match_state.data.players[0].mulligan
	):
		if not candidate.turns.keep():
			return _fail("Unable to settle the opening hand.")

	_table = candidate
	_view = View.new(candidate, _keywords.by_id(), _decks.starter())
	state = _view.snapshot()

	return {"ok": true, "state": state.duplicate(true)}

func _apply(command: Dictionary) -> bool:
	var accepted := false
	var index := _index(command.get("index", 0))
	var game := _table.match_state.data

	match command.op:
		"coin":
			if command.get("call") is String:
				accepted = _table.turns.call_coin(command.call)
		"first":
			if Schema.side(command.get("side")):
				accepted = _table.turns.choose_first(int(command.side))
		"mulligan":
			accepted = _table.turns.mulligan(0)
		"keep":
			accepted = _table.turns.keep()
		"next":
			accepted = _table.turns.next_phase(0)
		"play":
			if command.get("uid") is String:
				accepted = _table.actions.play(0, command.uid, index)
		"attack":
			if command.get("attacker") is String and command.get("target") is String:
				accepted = _table.combat.declare(0, command.attacker, command.target)
		"choice":
			accepted = _table.resolution.choose(0, index)
		"active":
			accepted = _table.actions.activate(0, index)
		"pass":
			accepted = _table.resolution.pass_response(0)
		"concede":
			accepted = _table.turns.concede(0)
		"ai":
			var side: int = game.active

			if game.choice != null:
				side = game.choice.player
			elif not game.stack.is_empty():
				side = game.stack.back().priority

			if side == 1 and game.winner == null:
				accepted = _policy.step(_table, 1)
		"ack":
			_table.events.acknowledge()
			accepted = true
		"view":
			accepted = true
		_:
			_table.resolution.error = "Unknown battle command: " + command.op

	return accepted

func _develop_deck(cards: Variant) -> Dictionary:
	if (
		not cards is Array
		or not cards.all(func(id): return id is String and _card_catalog.contains(id))
	):
		return _fail("Invalid deck cards.")

	return {"cards": cards.duplicate()}

func _encounter_layout(encounter: Dictionary) -> bool:
	var layout = encounter.get("planes", [])

	if not layout is Array or layout.size() > 2:
		return false

	for row in layout:
		if not row is Array or row.size() > 6:
			return false

		for plane in row:
			if (
				plane != null
				and (not plane is Dictionary or not plane.get("locked", false) is bool)
			):
				return false

	return true

func _index(value: Variant) -> int:
	return int(value) if Schema.integer(value, 0) and value <= 2147483647 else -1

func _fail(message: String) -> Dictionary:
	last_error = message
	fault.emit(message)

	return {}
