class_name HexBattleActions
extends RefCounted
## Commands own card movement. Spell and active abilities use explicit providers.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _legality: HexBattleLegality
var _status: HexBattleStatusService
var _lifecycle: HexBattleLifecycle
var _events: HexBattleEvents
var _resolution: HexBattleResolution
var _spell_options: Dictionary = {}

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	legality: HexBattleLegality,
	status: HexBattleStatusService,
	lifecycle: HexBattleLifecycle,
	events: HexBattleEvents,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_legality = legality
	_status = status
	_lifecycle = lifecycle
	_events = events
	_resolution = resolution

func install() -> bool:
	return (
		_resolution.register_task(
			"play",
			self,
			"_resolve_play",
			{"owner": "side", "card": "dictionary", "option": "dictionary"}
		)
		and _resolution.register_task(
			"discardArtifact", self, "_discard_artifact", {"owner": "side", "source": "string"}
		)
	)

func register_spell_options(behavior: String, recipient: Object, method: StringName) -> bool:
	if _spell_options.has(behavior) or not recipient.has_method(method):
		return false

	_spell_options[behavior] = {"recipient": weakref(recipient), "method": method}

	return true

func play_options(side: int, card: Dictionary) -> Array:
	var game := _match.data
	var definition := _catalog.definition(card)

	if (
		definition.get("retired", false)
		or definition.get("generated_only", false)
		or card.get("blockedUntil", -1) >= game.turn
		or game.winner != null
	):
		return []

	if not game.stack.is_empty() and game.stack.back().priority == side:
		var ambush := _legality.ambush_options(card, side, game.stack.back())

		if not ambush.is_empty():
			return ambush

	if (
		side != game.active
		or game.phase not in ["pre", "post"]
		or not game.stack.is_empty()
		or game.choice != null
	):
		return []

	return _normal_play_options(side, card)

func _normal_play_options(side: int, card: Dictionary) -> Array:
	var definition := _catalog.definition(card)
	var result := []

	match definition.card_type:
		"Spell":
			result = _provided_spell_options(side, card)
		"Creature":
			result = _unit_options(side, card)
		"Battlefield":
			result = [{"label": "Replace the shared Battlefield"}]
		"Item":
			result = (
				_gear_options(side, card)
				if definition.subtype == "Equipment"
				else _artifact_options(side)
			)

	return result

func _provided_spell_options(side: int, card: Dictionary) -> Array:
	var behavior := _catalog.behavior(card)

	if not _spell_options.has(behavior):
		return []

	var provider: Dictionary = _spell_options[behavior]
	var recipient: Object = provider.recipient.get_ref()

	return [] if recipient == null else recipient.call(provider.method, side, card)

func _unit_options(side: int, card: Dictionary) -> Array:
	var player: Dictionary = _match.data.players[side]
	var result := []

	for slot in range(player.board.size()):
		if player.board[slot] == null and _legality.fits(card, side, slot):
			result.append(
				{
					"label": "%s · column %d" % ["Front" if slot < 3 else "Back", slot % 3 + 1],
					"slot": slot
				}
			)

	return result

func _artifact_options(side: int) -> Array:
	var player: Dictionary = _match.data.players[side]
	var result := []

	for slot in range(player.artifacts.size()):
		var existing = player.artifacts[slot]

		result.append(
			{
				"label":
				(
					(
						"Empty artifact slot"
						if existing == null
						else "Replace " + _queries.name_of(existing)
					)
					+ " · "
					+ str(slot + 1)
				),
				"slot": slot
			}
		)

	return result

func play(side: int, uid: String, index := 0) -> bool:
	var game := _match.data
	var card = _hand_card(side, uid)

	if card == null or game.winner != null:
		return false

	var options := play_options(side, card)

	if index < 0 or index >= options.size():
		return false

	var option: Dictionary = options[index]

	if not game.stack.is_empty() and _queries.keyword(card, "ambush") > 0:
		game.stack.back().passes = 0
		game.stack.back().priority = 1 - side

	take_from_hand(side, uid)

	if _catalog.is_type(card, "Spell"):
		_resolution.notify("spell_cast", {"owner": side, "card": card, "option": option})

	var type: String = _catalog.definition(card).subtype

	if _catalog.is_type(card, "Spell"):
		type = "Spell"
	elif _catalog.is_type(card, "Battlefield"):
		type = "Battlefield"

	var event := {"kind": "play", "actor": side, "type": type}

	if option.has("target"):
		event.target = option.target

	_resolution.queue_response(
		event, {"kind": "play", "card": card, "owner": side, "option": option}
	)

	return _resolution.pump()

func active_options(side: int) -> Array:
	var game := _match.data

	if (
		game.active != side
		or game.winner != null
		or game.choice != null
		or not game.stack.is_empty()
		or game.phase not in ["pre", "combat", "post"]
	):
		return []

	var request := {"owner": side, "options": []}

	if game.phase in ["pre", "post"]:
		for card in game.players[side].artifacts:
			if card != null:
				request.options.append(
					{
						"label": "Discard " + _queries.name_of(card),
						"task": {"kind": "discardArtifact", "owner": side, "source": card.uid}
					}
				)

	_resolution.notify("active_options", request)

	return request.options

func activate(side: int, index: int) -> bool:
	var options := active_options(side)

	if index < 0 or index >= options.size():
		return false

	_resolution.enqueue(options[index].task)

	return _resolution.pump()

func take_from_hand(side: int, uid: String) -> Variant:
	var player: Dictionary = _match.data.players[side]

	for index in range(player.hand.size()):
		if player.hand[index].uid == uid:
			return player.hand.pop_at(index)

	return null

func enter(side: int, card: Dictionary, slot: int) -> bool:
	var game := _match.data
	var player: Dictionary = game.players[side]

	if (
		slot < 0
		or slot >= player.board.size()
		or player.board[slot] != null
		or not _legality.fits(card, side, slot)
	):
		if _catalog.has_type(card, "Summon"):
			_lifecycle.exile(card)
		else:
			player.hand.append(card)

		return false

	_lifecycle.reset(card)
	card.owner = side
	card.slot = slot
	card.playedTurn = game.turn
	card.playedOwnerTurn = player.turns
	card.hp = int(card.get("baseHp", _catalog.definition(card).hp))
	card.maxHp = card.hp
	card.shield = 0
	card.mods = []
	card.attackBonus = 0
	player.board[slot] = card
	_events.log_message(_events.owner_label(side) + " played " + _queries.name_of(card) + ".")
	_resolution.notify("refresh")

	entry_effects(card)

	if _queries.unit(card.uid) != null:
		_resolution.queue_response({"kind": "creatureEntered", "actor": side, "target": card.uid})

	return true

func entry_effects(card: Dictionary) -> void:
	var ward := _catalog.printed_keyword(card, "ward")
	var shield := _catalog.printed_keyword(card, "shield")

	if ward > 0:
		card.wardRemaining = ward

	if shield > 0:
		_status.shield(card, shield)

	if _queries.unit(card.uid) != null:
		_resolution.notify("unit_entered", {"card": card})

func swap(side: int, first: int, second: int) -> bool:
	if not _legality.can_swap(side, first, second):
		return false

	var board: Array = _match.data.players[side].board
	var a = board[first]
	var b = board[second]

	if a == null or b == null:
		return false

	board[first] = b
	board[second] = a
	a.slot = second
	b.slot = first
	_resolution.notify("refresh")

	return true

func summon(side: int, id: String, slot: int) -> Variant:
	var game := _match.data

	game.serial += 1

	var card := {
		"uid": "hc-%d" % game.serial,
		"id": id,
		"owner": side,
		"originalOwner": side,
		"spent": {},
		"summoned": true
	}

	_resolution.execute({"kind": "play", "owner": side, "card": card, "option": {"slot": slot}})

	return _queries.unit(card.uid)

func _hand_card(side: int, uid: String) -> Variant:
	for card in _match.data.players[side].hand:
		if card.uid == uid:
			return card

	return null

func _gear_options(side: int, card: Dictionary) -> Array:
	var result := []

	for unit in _queries.units(side):
		var current := _queries.gear(unit)
		var added := current + [card]

		if added.size() <= _legality.gear_capacity(added):
			result.append({"label": "Gear " + _queries.name_of(unit), "target": unit.uid})

			continue

		for replaced in current:
			var next := current.filter(func(entry): return entry.uid != replaced.uid) + [card]

			if next.size() <= _legality.gear_capacity(next):
				result.append(
					{
						"label":
						(
							"Gear "
							+ _queries.name_of(unit)
							+ " · replace "
							+ _queries.name_of(replaced)
						),
						"target": unit.uid,
						"gearReplace": replaced.uid
					}
				)

	return result

func _resolve_play(job: Dictionary) -> void:
	var game := _match.data
	var card: Dictionary = job.card
	var player: Dictionary = game.players[job.owner]
	var request := {"job": job, "intercepted": false}

	_resolution.notify("before_play", request)

	if request.intercepted:
		return

	if _catalog.is_type(card, "Spell"):
		_resolution.execute_task(
			{
				"kind": "spell",
				"op": _catalog.behavior(card),
				"owner": job.owner,
				"card": card,
				"option": job.option
			}
		)
		_events.log_message(_queries.name_of(card) + " resolved.")
		_lifecycle.discard(card)

		return

	if _catalog.is_type(card, "Creature"):
		enter(job.owner, card, job.option.slot)

		return

	if _catalog.is_type(card, "Battlefield"):
		if game.field != null:
			_lifecycle.discard(game.field)

		game.field = card
		_events.log_message(_queries.name_of(card) + " is the shared Battlefield.")
	elif _catalog.definition(card).subtype == "Equipment":
		_equip(job)
	else:
		var previous = player.artifacts[job.option.slot]

		if previous != null:
			_lifecycle.discard(previous)

		card.owner = job.owner
		player.artifacts[job.option.slot] = card
		_events.log_message(
			_events.owner_label(job.owner) + " played " + _queries.name_of(card) + "."
		)

	_resolution.notify("card_played", job)

func _equip(job: Dictionary) -> void:
	var unit = _queries.unit(job.option.target)

	if unit == null or unit.owner != job.owner:
		_lifecycle.discard(job.card)

		return

	var equipment := _queries.gear(unit)
	var replaced = null
	var next := []

	for card in equipment:
		if card.uid == job.option.get("gearReplace"):
			replaced = card
		else:
			next.append(card)

	next.append(job.card)

	if next.size() > _legality.gear_capacity(next):
		_match.data.players[job.owner].hand.append(job.card)

		return

	if replaced != null:
		_lifecycle.discard(replaced)

	unit.eq = next[0]
	unit.itemGear = next.slice(1)
	job.card.owner = job.owner

	var visual: Dictionary = _queries.visual_card(unit)

	visual.merge({"text": "Geared", "positive": true})
	_events.append("status", visual)
	_resolution.notify("refresh")

func _discard_artifact(job: Dictionary) -> void:
	var card = _queries.artifact(job.source)

	if card != null:
		var player: Dictionary = _match.data.players[card.owner]
		var slot: int = player.artifacts.find(card)

		player.artifacts[slot] = null
		_lifecycle.discard(card)
