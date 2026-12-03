class_name HexTownTriggers
extends RefCounted
const SUPPORTED_BEHAVIORS := [
	"lynx",
	"ocelot",
	"cat-tree",
	"catnip",
	"mosquito",
	"dragonfly",
	"tombstone",
	"empty-grave",
	"shovel",
	"catfish",
	"fishing-pole",
	"wooden-stool",
	"wagon-wheel",
	"saddle",
	"brick",
	"turnip",
	"turnip-seeds",
	"melon",
	"melon-seeds"
]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _lifecycle: HexBattleLifecycle
var _draw: HexBattleDrawService
var _actions: HexBattleActions
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _choices: HexAbilityChoices

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	status: HexBattleStatusService,
	lifecycle: HexBattleLifecycle,
	draw_service: HexBattleDrawService,
	actions: HexBattleActions,
	resolution: HexBattleResolution,
	events: HexBattleEvents
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_status = status
	_lifecycle = lifecycle
	_draw = draw_service
	_actions = actions
	_resolution = resolution
	_events = events
	_choices = HexAbilityChoices.new(queries, resolution)

func install() -> bool:
	var tasks := {
		"scratch": ["_scratch", {"source": "string", "original": "dictionary"}],
		"tombstone": ["_tombstone", {"source": "string"}],
		"putCat": ["_put_cat", {"target": "string", "slot": "slot"}],
		"recover": ["_recover", {"target": "string"}],
		"returnFish": ["_return_fish", {"target": "string", "visualSource": "dictionary"}],
		"heal": ["_heal", {"target": "string", "amount": "int", "visualSource": "dictionary"}],
		"increaseStack":
		["_increase_stack", {"target": "string", "name": "string", "visualSource": "dictionary"}]
	}

	for key in tasks:
		if not _resolution.register_task("town/" + key, self, tasks[key][0], tasks[key][1]):
			return false

	var subscriptions := {
		"spell_cast": "_record_spell",
		"before_play": "_before_play",
		"unit_entered": "_entry",
		"card_played": "_played",
		"deaths": "_deaths",
		"damage_resolved": "_damage",
		"attack_declared": "_attack",
		"card_recycled": "_recycled",
		"active_options": "_active",
		"before_end_turn": "_end",
		"add_stack": "_add_stack"
	}

	for event in subscriptions:
		if not _resolution.register_trigger(event, "town", 30, self, subscriptions[event]):
			return false

	return _resolution.register_trigger("refresh", "empty-grave", -10, self, "_empty_grave")

func _record_spell(event: Dictionary) -> void:
	var game := _match.data
	var card: Dictionary = event.card

	if card.get("townCountedTurn", -1) == game.turn:
		return

	if game.get("townSpells", {}).get("turn", -1) != game.turn:
		game.townSpells = {"turn": game.turn, "count": 0}

	game.townSpells.count += 1
	card.townCountedTurn = game.turn

	for seed in _queries.trinkets(event.owner, "melon-seeds"):
		var options := []

		for unit in _queries.units():
			if not _queries.spell_targetable(unit):
				continue

			for name in unit.get("itemStacks", {}):
				if unit.itemStacks[name] > 0:
					options.append(
						{
							"label": _queries.name_of(unit) + " · " + name,
							"task":
							_choices.task(
								event.owner,
								"town",
								"increaseStack",
								seed,
								{"target": unit.uid, "name": name}
							)
						}
					)

		_resolution.ask(event.owner, "Melon Seeds", options, true)

func _before_play(event: Dictionary) -> void:
	var job: Dictionary = event.job

	if not _catalog.is_type(job.card, "Spell"):
		return

	_record_spell(job)

	var target = _queries.unit(job.option.get("target", ""))

	if (
		job.get("townScratchDecision", false)
		or target == null
		or target.owner == job.owner
		or not _catalog.has_type(target, "Cat")
	):
		return

	var options := []

	for tree in _queries.trinkets(target.owner, "cat-tree"):
		if tree.get("itemStacks", {}).get("scratch", 0) <= 0:
			continue

		var original: Dictionary = job.duplicate(true)

		original.townScratchDecision = true
		options.append(
			{
				"label": "Cat Tree · ignore the Spell",
				"task": _choices.task(target.owner, "town", "scratch", tree, {"original": original})
			}
		)

	if options.is_empty():
		return

	var original: Dictionary = job.duplicate(true)

	original.townScratchDecision = true
	options.append({"label": "Let the Spell resolve", "task": original})
	_resolution.ask(target.owner, "Protect " + _queries.name_of(target) + "?", options)
	event.intercepted = true

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card
	var allies := _queries.other_allies(card)

	if (
		_catalog.has_behavior(card, "tomcat")
		and allies.any(func(other): return _catalog.has_type(other, "Cat"))
	):
		_status.grant(card, "sprint", 1, 1000000000)

	if _catalog.has_behavior(card, "dragonfly"):
		card.sacrificeAtEnd = _match.data.turn

	if _catalog.has_behavior(card, "catfish"):
		if allies.any(func(other): return _catalog.has_type(other, "Cat")):
			card.attackBonus = int(card.get("attackBonus", 0)) + 2

		if allies.any(func(other): return _catalog.has_type(other, "Fish")):
			_status.shield(card, 2)

	if _catalog.has_behavior(card, "ocelot"):
		var options := []

		for candidate in _match.data.players[card.owner].deck:
			if (
				not _catalog.is_type(candidate, "Creature")
				or not _catalog.has_type(candidate, "Cat")
			):
				continue

			for option in _actions.play_options(card.owner, candidate):
				options.append(
					{
						"label": _queries.name_of(candidate),
						"preview": candidate.id,
						"task":
						_choices.task(
							card.owner,
							"town",
							"putCat",
							card,
							{"target": candidate.uid, "slot": option.slot}
						)
					}
				)

		_resolution.ask(card.owner, "Ocelot · find a Cat", options)

func _played(job: Dictionary) -> void:
	if _catalog.has_behavior(job.card, "cat-tree"):
		var present := _queries.trinkets(job.owner, "cat-tree").any(
			func(tree): return tree.uid == job.card.uid
		)

		if present:
			job.card.itemStacks = {"scratch": 3}

func _deaths(event: Dictionary) -> void:
	_empty_grave({})

	for dead in event.units:
		for tomb in _queries.trinkets(dead.owner, "tombstone"):
			_add_stack({"unit": tomb, "name": "rip", "amount": 1})

		var source = event.sources.get(dead.get("lastSource", ""))

		if source == null or source.owner == dead.owner or _match.data.winner != null:
			continue

		for equipment in _queries.gear(source):
			if _catalog.has_behavior(equipment, "shovel"):
				var live = _queries.unit(source.uid)

				_shovel(source if live == null else live, equipment)

func _shovel(source: Dictionary, equipment: Dictionary) -> void:
	var primary = source.get("eq")

	if primary != null and primary.uid == equipment.uid:
		source.eq = null

	source.itemGear = source.get("itemGear", []).filter(
		func(card): return card.uid != equipment.uid
	)
	_lifecycle.exile(equipment)

	var options := []

	for card in _match.data.players[source.owner].discard:
		if _catalog.is_type(card, "Creature") and _catalog.has_type(card, "Insect"):
			options.append(
				{
					"label": _queries.name_of(card),
					"task":
					_choices.task(source.owner, "town", "recover", equipment, {"target": card.uid})
				}
			)

	_resolution.ask(source.owner, "Shovel · recover an Insect", options)

func _damage(event: Dictionary) -> void:
	if _match.data.winner != null:
		return

	for hit in event.events:
		if (
			hit.get("combat", false)
			and _catalog.has_behavior(hit.get("source"), "mosquito")
			and hit.actual > 0
		):
			_choices.ask_units(
				hit.source.owner, "town", "heal", hit.source, Callable(), {"amount": hit.actual}
			)

func _attack(event: Dictionary) -> void:
	for equipment in _queries.gear(event.attacker):
		if _catalog.has_behavior(equipment, "fishing-pole"):
			_choices.ask_units(
				event.attacker.owner,
				"town",
				"returnFish",
				equipment,
				func(card): return _catalog.has_type(card, "Fish"),
				{},
				true
			)

func _recycled(event: Dictionary) -> void:
	for cat in _queries.units(event.owner):
		if _catalog.has_behavior(cat, "alley-cat"):
			cat.attackBonus = int(cat.get("attackBonus", 0)) + 1

			var visual: Dictionary = _queries.visual_card(cat)

			visual.merge({"text": "+1 ATK", "positive": true})
			_events.append("status", visual)

func _active(event: Dictionary) -> void:
	if _match.data.phase not in ["pre", "post"]:
		return

	for tomb in _queries.trinkets(event.owner, "tombstone"):
		if tomb.get("itemStacks", {}).get("rip", 0) >= 3:
			event.options.append(
				{
					"label": "Tombstone · draw a card",
					"preview": tomb.id,
					"task":
					{"kind": "town", "owner": event.owner, "op": "tombstone", "source": tomb.uid}
				}
			)

func _end(_event: Dictionary) -> void:
	var game := _match.data

	for card in _queries.units():
		if card.get("townCatnipDue", -1) == game.turn:
			_status.stun(card)
			card.stunUntil = maxi(int(card.get("stunUntil", 0)), _status.next_owner_end(card.owner))
			card.erase("townCatnipDue")

func _add_stack(event: Dictionary) -> void:
	var card: Dictionary = event.unit
	var name: String = event.name
	var amount: int = event.get("amount", 1)

	if not card.has("itemStacks"):
		card.itemStacks = {}

	for index in range(amount):
		card.itemStacks[name] = int(card.itemStacks.get(name, 0)) + 1

		if name == "hearty":
			for seed in _queries.trinkets(card.owner, "turnip-seeds"):
				_status.heal(card, card.itemStacks[name])

	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": name + " +" + str(amount), "positive": true})
	_events.append("status", visual)

func _empty_grave(_event: Dictionary) -> void:
	if _queries.field_is("empty-grave"):
		for player in _match.data.players:
			for card in player.discard.duplicate():
				_lifecycle.exile(card)

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.get("source", ""))

	return _queries.artifact(job.get("source", "")) if source == null else source

func _scratch(job: Dictionary) -> void:
	var tree = _source(job)

	if _catalog.has_behavior(tree, "cat-tree") and tree.get("itemStacks", {}).get("scratch", 0) > 0:
		tree.itemStacks.scratch -= 1
		_lifecycle.discard(job.original.card)
		_events.append(
			"counter",
			{
				"source": _queries.visual_card(tree),
				"target": _queries.visual_card(job.original.card)
			}
		)
	else:
		_resolution.enqueue(job.original, true)

func _tombstone(job: Dictionary) -> void:
	var source = _source(job)

	if (
		source != null
		and source.owner == job.owner
		and source.get("itemStacks", {}).get("rip", 0) >= 3
	):
		source.itemStacks.rip -= 3
		_draw.draw(job.owner)

func _put_cat(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]

	for index in range(player.deck.size()):
		var card: Dictionary = player.deck[index]

		if (
			card.uid != job.target
			or not _catalog.is_type(card, "Creature")
			or not _catalog.has_type(card, "Cat")
		):
			continue

		if (
			player.board[job.slot] == null
			and _actions.play_options(job.owner, card).any(
				func(option): return option.slot == job.slot
			)
		):
			player.deck.pop_at(index)
			_resolution.execute_task(
				{"kind": "play", "owner": job.owner, "card": card, "option": {"slot": job.slot}}
			)
			player.deck = HexBattleRandom.shuffled(_match.data, player.deck)

		return

func _recover(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]

	for index in range(player.discard.size()):
		var card: Dictionary = player.discard[index]

		if (
			card.uid == job.target
			and _catalog.is_type(card, "Creature")
			and _catalog.has_type(card, "Insect")
		):
			player.discard.pop_at(index)
			_lifecycle.reset(card)
			card.owner = job.owner
			player.hand.append(card)

			return

func _return_fish(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if (
		target != null
		and _catalog.has_type(target, "Fish")
		and _status.can_affect(job.owner, target, job.visualSource, true, target.owner != job.owner)
	):
		_lifecycle.return_to_hand(target)

func _heal(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null and _status.can_affect(job.owner, target, job.visualSource, true, false):
		_status.heal(target, job.amount)

func _increase_stack(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if (
		target != null
		and target.get("itemStacks", {}).get(job.name, 0) > 0
		and _status.can_affect(job.owner, target, job.visualSource, true, false)
	):
		_add_stack({"unit": target, "name": job.name, "amount": 1})
