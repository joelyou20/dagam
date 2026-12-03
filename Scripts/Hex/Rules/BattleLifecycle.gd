class_name HexBattleLifecycle
extends RefCounted
## Owns leaving-play rules, original ownership, simultaneous losses and exile.
const RESET_FIELDS := [
	"hp",
	"maxHp",
	"slot",
	"shield",
	"attackBonus",
	"mods",
	"stunUntil",
	"burn",
	"scars",
	"playedTurn",
	"playedOwnerTurn",
	"wardTurn",
	"wardRemaining",
	"lastCombat",
	"lastSource",
	"grants",
	"tauntUntil",
	"reflectUntil",
	"control",
	"sacrificeAtEnd",
	"invisibleUntil",
	"zeroAttackUntil",
	"noShieldUntil",
	"tempShield",
	"tempShieldUntil",
	"enraptureDue",
	"itemSleep",
	"itemFlowerCount",
	"itemGear",
	"itemStacks",
	"townCatnipDue",
	"townWardGear",
	"townCountedTurn",
	"shoreUsed",
	"shoreMark",
	"shoreMarkPending"
]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _rules: HexStandardRules
var _events: HexBattleEvents
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	rules: HexStandardRules,
	events: HexBattleEvents,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_rules = rules
	_events = events
	_resolution = resolution

func discard(card: Dictionary) -> void:
	if card.get("itemRecycled", false) or _queries.field_has_effect("exile-discards-field"):
		exile(card)

		return

	var player: Dictionary = _match.data.players[_queries.original_owner(card)]

	player.discard.append(card)

func exile(card: Dictionary) -> void:
	var game := _match.data

	for player in game.players:
		for zone in ["hand", "deck", "discard"]:
			player[zone] = player[zone].filter(func(entry): return entry.uid != card.uid)

	var owner: Dictionary = game.players[_queries.original_owner(card)]

	if not owner.has("exile"):
		owner.exile = []

	if not owner.exile.any(func(entry): return entry.uid == card.uid):
		owner.exile.append(card)

func reset(card: Dictionary) -> void:
	# Spent once-per-game protections deliberately survive a return to hand.
	for key in RESET_FIELDS:
		card.erase(key)

func return_to_hand(card: Dictionary) -> void:
	var summon := _catalog.has_type(card, "Summon")
	var equipment := _queries.gear(card)
	var owner := _queries.original_owner(card)

	_events.append("destroy" if summon else "return", _queries.visual_card(card))
	_match.data.players[card.owner].board[card.slot] = null
	card.eq = null

	for gear_card in equipment:
		discard(gear_card)

	if summon:
		exile(card)
		_events.log_message(
			_queries.name_of(card) + " left the battlefield · Summon removed from the game."
		)
	else:
		reset(card)
		card.owner = owner
		_match.data.players[owner].hand.append(card)

		if card.get("itemRecycled", false):
			exile(card)

		_events.log_message(_queries.name_of(card) + " returned to hand.")

	_resolution.notify("left_play", {"unit": card})

func deaths(no_loss: Array = []) -> Array:
	var game := _match.data
	var dead := []
	var sources := {}

	for card in _queries.units():
		sources[card.uid] = card.duplicate(true)

	# Collect the entire batch before removing any aura or checking defeat.

	for side in range(2):
		var player: Dictionary = game.players[side]

		for slot in range(player.board.size()):
			var card = player.board[slot]

			if card == null or card.hp > 0:
				continue

			card.owner = side
			card.slot = slot
			dead.append(card)

	if dead.is_empty():
		return dead

	var fallen_gear := []

	for card in dead:
		fallen_gear.append_array(_queries.gear(card))
		_remove_dead(card, no_loss)

	for equipment in fallen_gear:
		discard(equipment)

	var losers := []

	for side in range(2):
		if game.players[side].losses >= _rules.loss_limit:
			losers.append(side)

	if not losers.is_empty():
		game.winner = -1 if losers.size() == 2 else 1 - int(losers[0])
		game.phase = "over"
		game.tasks = []
		game.stack = []
		game.choice = null
	else:
		for card in dead:
			_resolution.queue_response(
				{
					"kind": "death",
					"actor": 1 - int(card.owner),
					"owner": card.owner,
					"dead": card.uid
				}
			)

	_resolution.notify("deaths", {"units": dead, "sources": sources})

	return dead

func trigger_deaths(dead: Array) -> void:
	for card in dead:
		if _match.data.winner == null:
			_resolution.notify("death_trigger", {"unit": card})

func destroy(card: Dictionary, no_loss := false) -> void:
	card.hp = 0
	trigger_deaths(deaths([card.uid] if no_loss else []))

func sacrifice_trinket(card: Dictionary) -> bool:
	var player: Dictionary = _match.data.players[card.owner]
	var slot: int = player.artifacts.find(card)

	if slot < 0:
		return false

	player.artifacts[slot] = null
	discard(card)
	_events.append("sacrifice", _queries.visual_card(card))

	return true

func _remove_dead(card: Dictionary, no_loss: Array) -> void:
	var game := _match.data
	var player: Dictionary = game.players[card.owner]
	var summon := _catalog.has_type(card, "Summon")
	var counts := (
		not summon and not no_loss.has(card.uid) and _queries.keyword(card, "expendable") == 0
	)

	_events.append("destroy", _queries.visual_card(card))
	player.board[card.slot] = null

	if counts:
		player.losses += 1

	card.eq = null
	card.erase("itemGear")

	if summon:
		exile(card)
	else:
		discard(card)

	var message := "%s fell · " % _queries.name_of(card)

	if counts:
		message += (
			"%s lost %d/%d" % [_events.owner_label(card.owner), player.losses, _rules.loss_limit]
		)
	else:
		message += (
			"%s · defeat count unchanged (%d/%d)"
			% ["Summon" if summon else "Effect", player.losses, _rules.loss_limit]
		)

	_events.log_message(message + ".")
