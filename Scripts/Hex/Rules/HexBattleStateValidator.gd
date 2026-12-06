class_name HexBattleStateValidator
extends RefCounted
## Offline preflight; validation never runs commands or changes the live match.
const Schema = preload("res://Scripts/Hex/Rules/HexBattleValueSchema.gd")
const Cards = preload("res://Scripts/Hex/Rules/HexBattleCardStateValidator.gd")
const Tasks = preload("res://Scripts/Hex/Rules/HexBattleTaskStateValidator.gd")
const PHASES := [
	"coin", "coinResult", "opening", "start", "pre", "combat", "resolve", "post", "end", "over"
]
var error := ""
var _catalog: HexBattleCardCatalog
var _rules: HexStandardRules
var _cards: HexBattleCardStateValidator
var _tasks: HexBattleTaskStateValidator

func _init(catalog: HexBattleCardCatalog, rules: HexStandardRules) -> void:
	_catalog = catalog
	_rules = rules

func validate(table: HexBattleTable) -> bool:
	error = ""

	var game := table.match_state.data

	if not Schema.json_tree(game) or not _header(game):
		return _check(false, "Invalid serialized match")

	_cards = Cards.new(_catalog, int(game.serial))
	_tasks = Tasks.new(_catalog, _cards, table.resolution)

	for side in range(2):
		if not _player(game.players[side], side):
			return false

	if (
		game.field != null
		and (
			not _cards.validate(game.field, true) or not _catalog.is_type(game.field, "Battlefield")
		)
	):
		return _check(false, "Invalid shared Battlefield: " + _cards.error)

	return _board_constraints(table) and _pending(game) and _events(game) and _slot_effects(game)

func _board_constraints(table: HexBattleTable) -> bool:
	for card in table.queries.units():
		var gear := table.queries.gear(card)

		if not _check(
			(
				table.legality.fits(card, card.owner, card.slot)
				and gear.size() <= table.legality.gear_capacity(gear)
			),
			"Invalid lane or Gear capacity"
		):
			return false

		if not _check(card.maxHp == table.stats.stats(card).maxHp, "Inconsistent unit maximum HP"):
			return false

	return true

func _header(game: Dictionary) -> bool:
	for key in ["field", "choice", "winner"]:
		if not _check(game.has(key), "Missing match field: " + key):
			return false

	if not _check(
		(
			game.get("v") == 3
			and Schema.side(game.get("active"))
			and (game.winner == null or Schema.side(game.winner) or game.winner == -1)
			and game.get("phase") in PHASES
		),
		"Unsupported match state"
	):
		return false

	for key in ["tasks", "stack", "attacks", "fx", "log"]:
		if not _check(game.get(key) is Array, "Invalid match list: " + key):
			return false

	if not _check(
		(
			game.get("players") is Array
			and game.players.size() == 2
			and game.get("log") is Array
			and game.log.all(func(line): return line is String)
		),
		"Invalid players or match log"
	):
		return false

	return _context(game) and _clocks(game)

func _context(game: Dictionary) -> bool:
	if not _check(
		(
			game.get("context") is Dictionary
			and game.context.get("alchemy") == true
			and game.get("rules") is Dictionary
		),
		"Expected a current Standard match"
	):
		return false

	var expected := _rules.snapshot()

	for key in expected:
		if not _check(game.rules.get(key) == expected[key], "Invalid Standard rules: " + key):
			return false

	if (
		game.context.has("playerDeck")
		and not _check(_catalog.check_deck(game.context.playerDeck).valid, "Invalid player deck")
	):
		return false

	if (
		game.context.get("encounter") != null
		and not _check(game.context.encounter is Dictionary, "Invalid encounter metadata")
	):
		return false

	var modifiers = game.context.get("dailyModifiers", [])

	return _check(
		game.context.get("dailyDay") == null and modifiers is Array and modifiers.is_empty(),
		"Only Standard card battles are supported"
	)

func _clocks(game: Dictionary) -> bool:
	for key in ["seed", "serial", "turn", "fxSerial", "fxAck"]:
		if not _check(Schema.integer(game.get(key), 0), "Invalid match counter: " + key):
			return false

	return _check(
		(
			game.seed <= HexBattleRandom.MASK
			and Schema.integer(game.get("combatDamageTurn", 0), 0)
			and game.get("combatDamageTurn", 0) <= game.turn
			and game.fxAck <= game.fxSerial
			and ((game.winner == null) == (game.phase != "over"))
		),
		"Invalid RNG, event or outcome clock"
	)

func _player(player: Variant, side: int) -> bool:
	if not _check(player is Dictionary, "Invalid player"):
		return false

	for key in ["losses", "turns", "exposure"]:
		if not _check(Schema.integer(player.get(key), 0), "Invalid player counter: " + key):
			return false

	if not _check(
		(
			player.exposure <= _rules.exposure_limit
			and player.get("mulligan") is bool
			and player.get("planePlayed") is bool
		),
		"Invalid player flags"
	):
		return false

	for zone in ["hand", "deck", "discard", "exile", "board", "artifacts"]:
		if not _zone(player.get(zone, [] if zone == "exile" else null), zone, side):
			return false

	return _planes(player.get("planes"))

func _zone(cards: Variant, zone: String, side: int) -> bool:
	if not _check(cards is Array, "Invalid card zone: " + zone):
		return false

	var count := _rules.slots if zone == "board" else _rules.artifact_slots

	if zone in ["board", "artifacts"] and not _check(cards.size() == count, "Invalid fixed zone"):
		return false

	for slot in range(cards.size()):
		var card = cards[slot]

		if card == null and zone in ["board", "artifacts"]:
			continue

		if not _cards.validate(card, true):
			return _check(false, _cards.error)

		if zone == "board" and not _cards.active_unit(card, side, slot):
			return _check(false, _cards.error)

		if (
			zone == "artifacts"
			and not _check(
				card.owner == side and _catalog.card_data(card).subtype == "Artifact",
				"Invalid active Trinket"
			)
		):
			return false

	return true

func _planes(planes: Variant) -> bool:
	if not _check(planes is Array and planes.size() == _rules.slots, "Invalid plane layout"):
		return false

	for plane in planes:
		if not _check(
			(
				plane is Dictionary
				and plane.get("types") is Array
				and plane.types.all(func(type): return type is String)
				and Schema.integer(plane.get("level"), 0)
				and plane.get("locked", false) is bool
			),
			"Invalid plane state"
		):
			return false

	return true

func _pending(game: Dictionary) -> bool:
	for job in game.tasks:
		if not _tasks.validate(job):
			return _check(false, _tasks.error)

	for frame in game.stack:
		if not _frame(frame):
			return false

	if game.choice != null and not _choice(game.choice):
		return false

	for attack in game.attacks:
		if not _check(
			(
				attack is Dictionary
				and attack.get("id") is String
				and attack.get("attacker") is String
				and attack.get("target") is String
			),
			"Invalid attack"
		):
			return false

	return true

func _frame(frame: Variant) -> bool:
	if not _check(
		(
			frame is Dictionary
			and frame.get("id") is String
			and Schema.side(frame.get("priority"))
			and Schema.integer(frame.get("passes"), 0)
			and frame.passes <= 2
			and frame.get("event") is Dictionary
			and frame.event.get("kind") is String
			and Schema.side(frame.event.get("actor"))
		),
		"Invalid response frame"
	):
		return false

	return _tasks.validate(frame.get("job")) or _check(false, _tasks.error)

func _choice(choice: Variant) -> bool:
	if not _check(
		(
			choice is Dictionary
			and Schema.side(choice.get("player"))
			and choice.get("label") is String
			and choice.get("required", false) is bool
		),
		"Invalid pending choice"
	):
		return false

	if choice.get("source") != null and not _cards.validate(choice.source):
		return _check(false, "Invalid choice source: " + _cards.error)

	return _tasks.options(choice.get("options")) or _check(false, _tasks.error)

func _events(game: Dictionary) -> bool:
	var previous := 0

	for event in game.fx:
		if not _check(
			(
				event is Dictionary
				and event.get("kind") is String
				and Schema.integer(event.get("serial"), 1)
				and event.serial > previous
				and event.serial <= game.fxSerial
			),
			"Invalid presentation event"
		):
			return false

		previous = int(event.serial)

	return true

func _slot_effects(game: Dictionary) -> bool:
	if game.has("shoreLilyPads"):
		if not _check(
			game.shoreLilyPads is Array and game.shoreLilyPads.size() == 2, "Invalid Lily Pads"
		):
			return false

		for row in game.shoreLilyPads:
			if not _check(row is Array and row.all(Schema.slot), "Invalid Lily Pad slot"):
				return false

	if game.has("slotTypeEffects"):
		if not _check(
			game.slotTypeEffects is Array and game.slotTypeEffects.size() == 2,
			"Invalid slot effects"
		):
			return false

		for row in game.slotTypeEffects:
			if not _check(row is Dictionary, "Invalid slot effect row"):
				return false

			for key in row:
				if not _check(
					(
						key is String
						and key.is_valid_int()
						and Schema.slot(int(key), _rules.slots)
						and CardEffect.valid_data(row[key])
					),
					"Invalid slot effect"
				):
					return false

	return not game.has("itemPlates") or _plates(game.itemPlates)

func _plates(plates: Variant) -> bool:
	if not _check(plates is Array and plates.size() == 2, "Invalid Pressure Plates"):
		return false

	for row in plates:
		if not _check(row is Array and row.size() == _rules.slots, "Invalid Pressure Plate row"):
			return false

		for plate in row:
			if plate == null:
				continue

			if not _check(
				(
					plate is Dictionary
					and Schema.side(plate.get("owner"))
					and _cards.validate(plate.get("source"))
				),
				"Invalid Pressure Plate source"
			):
				return false

	return true

func _check(condition: bool, message: String) -> bool:
	if not condition and error.is_empty():
		error = message

	return condition
