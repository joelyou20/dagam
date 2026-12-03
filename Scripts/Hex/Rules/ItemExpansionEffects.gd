class_name HexItemExpansionEffects
extends RefCounted
const SUPPORTED_BEHAVIORS := [
	"log",
	"wolf-spider",
	"tarantula",
	"orb-weaver",
	"spiderling",
	"maggot",
	"ladybug",
	"seagull",
	"trash",
	"garbage-can",
	"black-fly",
	"book",
	"backpack",
	"ale",
	"alley-cat",
	"tomcat"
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
		"destroyOne": ["_destroy_one", {"target": "string"}],
		"destroyTrinket": ["_destroy_trinket", {"target": "string"}],
		"seagull": ["_seagull", {"source": "string", "target": "string"}],
		"garbageStart": ["_garbage_start", {"source": "string", "target": "string"}],
		"garbageRecover": ["_garbage_recover", {"visualSource": "dictionary"}],
		"recoverItem": ["_recover", {"target": "string"}],
		"recycle": ["_recycle", {"cardUid": "string", "option": "int"}]
	}

	for key in tasks:
		if not _resolution.register_task("item/" + key, self, tasks[key][0], tasks[key][1]):
			return false

	for key in ["maggot", "ale", "book"]:
		if not _actions.register_spell_options(
			key, self, "_book_options" if key == "book" else "_unit_options"
		):
			return false

		var fields := {} if key == "book" else {"option.target": "string"}

		if not _resolution.register_task("spell/" + key, self, "_" + key, fields):
			return false

	return (
		_resolution.register_trigger("unit_entered", "item-expansion", 20, self, "_entry")
		and _resolution.register_trigger("death_trigger", "ladybug", 20, self, "_death")
		and _resolution.register_trigger("active_options", "item-expansion", 20, self, "_active")
	)

func _unit_options(_side: int, _card: Dictionary) -> Array:
	return _queries.units().filter(_queries.spell_targetable).map(
		func(card): return {"target": card.uid, "label": _queries.name_of(card)}
	)

func _book_options(_side: int, _card: Dictionary) -> Array:
	return [{"label": "Draw 2 cards"}]

func _book(job: Dictionary) -> void:
	_draw.draw(job.owner, 2)

func _maggot(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, true):
		_status.buff(target, -3)

func _ale(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target == null or not _status.can_affect(job.owner, target, job.card, true, true):
		return

	target.mods.append({"attack": 2, "maxHp": -1, "until": _match.data.turn})
	target.hp = maxi(0, int(target.hp) - 1)

	var visual: Dictionary = _queries.visual_card(target)

	visual.merge({"text": "+2 ATK · −1 HP", "positive": true})
	_events.append("status", visual)
	_resolution.notify("refresh")
	_lifecycle.trigger_deaths(_lifecycle.deaths())

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if _catalog.has_type(card, "Insect"):
		var logs := _queries.trinkets(card.owner, "log").size()

		if logs > 0:
			_status.shield(card, logs)

	if _catalog.has_behavior(card, "wolf-spider"):
		_resolution.ask(
			card.owner, "Destroy 1", _choices.unit_options(card.owner, "item", "destroyOne", card)
		)

	if _catalog.has_behavior(card, "seagull"):
		var options := []

		for fish in _match.data.players[card.owner].discard:
			if _catalog.is_type(fish, "Creature") and _catalog.has_type(fish, "Fish"):
				options.append(
					{
						"label": _queries.name_of(fish),
						"task":
						_choices.task(card.owner, "item", "seagull", card, {"target": fish.uid})
					}
				)

		_resolution.ask(card.owner, "Seagull · remove a Fish", options, true)

func _death(event: Dictionary) -> void:
	var card: Dictionary = event.unit

	if not _catalog.has_behavior(card, "ladybug") or _match.data.winner != null:
		return

	var options := []

	for player in _match.data.players:
		for trinket in player.artifacts:
			if trinket != null:
				options.append(
					{
						"label": _queries.name_of(trinket),
						"task":
						_choices.task(
							card.owner, "item", "destroyTrinket", card, {"target": trinket.uid}
						)
					}
				)

	_resolution.ask(card.owner, "Destroy a Trinket", options)

func _active(event: Dictionary) -> void:
	var game := _match.data
	var side: int = event.owner

	if game.phase not in ["pre", "post"]:
		return

	for can in _queries.trinkets(side, "garbage-can"):
		if can.get("itemGarbageTurn", -1) == game.turn:
			continue

		for unit in _queries.units(side):
			event.options.append(
				{
					"label": "Garbage Can · sacrifice " + _queries.name_of(unit),
					"task": _choices.task(side, "item", "garbageStart", can, {"target": unit.uid})
				}
			)

	for card in game.players[side].discard:
		if _catalog.printed_keyword(card, "recycle") == 0:
			continue

		var options := _actions.play_options(side, card)

		for index in range(options.size()):
			var extra := {"cardUid": card.uid, "option": index}

			extra.merge(options[index], true)
			event.options.append(
				{
					"label": "Recycle · " + _queries.name_of(card),
					"preview": card.id,
					"task": _choices.task(side, "item", "recycle", card, extra)
				}
			)

func _destroy_one(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if (
		target != null
		and _status.can_affect(job.owner, target, job.get("visualSource"), true, true)
	):
		_lifecycle.destroy(target, true)

func _destroy_trinket(job: Dictionary) -> void:
	var card = _queries.artifact(job.target)

	if card == null:
		return

	var player: Dictionary = _match.data.players[card.owner]
	var slot: int = player.artifacts.find(card)

	player.artifacts[slot] = null
	_lifecycle.discard(card)
	_events.append("destroy", _queries.visual_card(card))

func _seagull(job: Dictionary) -> void:
	var source = _queries.unit(job.source)
	var player: Dictionary = _match.data.players[job.owner]

	if source == null or not _catalog.has_behavior(source, "seagull") or source.owner != job.owner:
		return

	for card in player.discard:
		if (
			card.uid == job.target
			and _catalog.is_type(card, "Creature")
			and _catalog.has_type(card, "Fish")
		):
			_lifecycle.exile(card)
			source.attackBonus = int(source.get("attackBonus", 0)) + 2

			var visual: Dictionary = _queries.visual_card(source)

			visual.merge({"text": "+2 ATK", "positive": true})
			_events.append("status", visual)

			return

func _garbage_start(job: Dictionary) -> void:
	var game := _match.data
	var can = _queries.artifact(job.source)
	var target = _queries.unit(job.target)

	if (
		can == null
		or not _catalog.has_behavior(can, "garbage-can")
		or can.get("itemGarbageTurn", -1) == game.turn
		or target == null
		or target.owner != job.owner
		or game.phase not in ["pre", "post"]
	):
		return

	can.itemGarbageTurn = game.turn
	_events.append("sacrifice", _queries.visual_card(target))
	_lifecycle.destroy(target)

	if game.winner == null:
		_resolution.enqueue(
			{
				"kind": "item",
				"owner": job.owner,
				"op": "garbageRecover",
				"visualSource": _queries.visual_card(can)
			}
		)

func _garbage_recover(job: Dictionary) -> void:
	var options := []

	for card in _match.data.players[job.owner].discard:
		options.append(
			{
				"label": _queries.name_of(card),
				"task":
				{
					"kind": "item",
					"owner": job.owner,
					"op": "recoverItem",
					"target": card.uid,
					"visualSource": job.visualSource
				}
			}
		)

	_resolution.ask(job.owner, "Return a card", options)

func _recover(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]

	for index in range(player.discard.size()):
		var card: Dictionary = player.discard[index]

		if card.uid == job.target:
			player.discard.pop_at(index)
			_lifecycle.reset(card)
			card.owner = job.owner
			player.hand.append(card)

			return

func _recycle(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]
	var index := -1

	for current in range(player.discard.size()):
		var card: Dictionary = player.discard[current]

		if card.uid == job.cardUid and _catalog.printed_keyword(card, "recycle") > 0:
			index = current

	if index < 0:
		return

	var card: Dictionary = player.discard[index]
	var options := _actions.play_options(job.owner, card)
	var option: int = job.option

	if option < 0 or option >= options.size():
		return

	player.discard.pop_at(index)
	card.itemRecycled = true
	player.hand.append(card)

	if not _actions.play(job.owner, card.uid, option):
		player.hand.erase(card)
		card.erase("itemRecycled")
		player.discard.insert(index, card)
	else:
		_resolution.notify("card_recycled", {"owner": job.owner, "card": card})
