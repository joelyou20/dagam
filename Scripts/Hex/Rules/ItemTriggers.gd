class_name HexItemTriggers
extends RefCounted
const SUPPORTED_BEHAVIORS := [
	"rock",
	"carrot",
	"flower",
	"lily",
	"carp",
	"sturgeon",
	"birch",
	"oak",
	"squirrel",
	"carrot-seeds",
	"wheat",
	"wheat-seeds",
	"crate",
	"bed",
	"mattock",
	"soil",
	"pressure-plate",
	"worm",
	"butterfly",
	"lily-sprite",
	"crow"
]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _draw: HexBattleDrawService
var _status: HexBattleStatusService
var _lifecycle: HexBattleLifecycle
var _damage: HexBattleDamageService
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _choices: HexAbilityChoices

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	draw_service: HexBattleDrawService,
	status: HexBattleStatusService,
	lifecycle: HexBattleLifecycle,
	damage_service: HexBattleDamageService,
	resolution: HexBattleResolution,
	events: HexBattleEvents
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_draw = draw_service
	_status = status
	_lifecycle = lifecycle
	_damage = damage_service
	_resolution = resolution
	_events = events
	_choices = HexAbilityChoices.new(queries, resolution)

func install() -> bool:
	var tasks := {
		"heal": ["_heal", {"target": "string", "amount": "int"}],
		"buff": ["_buff", {"target": "string", "amount": "int"}],
		"clean": ["_clean", {"target": "string"}],
		"worm": ["_worm", {"source": "string", "targetCard": "string"}]
	}

	for key in tasks:
		if not _resolution.register_task("item/" + key, self, tasks[key][0], tasks[key][1]):
			return false

	return (
		_resolution.register_trigger("unit_entered", "meadow", 10, self, "_entry")
		and _resolution.register_trigger("card_start", "flower", 10, self, "_flower")
		and _resolution.register_trigger("death_trigger", "crate", 10, self, "_death")
		and _resolution.register_trigger("active_options", "worm", 10, self, "_active")
		and _resolution.register_trigger("refresh", "pressure-plates", 30, self, "_plates")
	)

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if _catalog.has_type(card, "Fish"):
		for ally in _queries.other_allies(card):
			if _catalog.has_behavior(ally, "carp"):
				_status.shield(ally, 1)

	if _catalog.has_behavior(card, "sturgeon"):
		for ally in _queries.units(card.owner):
			if ally.slot < 3:
				_status.shield(ally, 2)

	if _catalog.has_behavior(card, "lily"):
		var options := _choices.unit_options(
			card.owner, "item", "clean", card, Callable(), {"amount": 0}
		)

		_resolution.ask(card.owner, "Lily · restore a unit", options)

	if _catalog.has_behavior(card, "butterfly"):
		_draw.draw(card.owner)

func _flower(event: Dictionary) -> void:
	var card: Dictionary = event.card
	var player: Dictionary = _match.data.players[card.owner]

	if not _catalog.has_behavior(card, "flower") or player.deck.is_empty():
		return

	var top: Dictionary = player.deck[0]

	_resolution.ask(
		card.owner,
		"Flower · " + _queries.name_of(top),
		[
			{
				"label": "Leave on top",
				"task": {"kind": "noop", "owner": card.owner},
				"preview": top.id
			},
			{
				"label": "Put on bottom",
				"task": {"kind": "bottomOne", "owner": card.owner},
				"preview": top.id
			}
		]
	)

func _death(event: Dictionary) -> void:
	var card: Dictionary = event.unit

	if _catalog.has_behavior(card, "crate") and _match.data.winner == null:
		_draw.draw(card.owner, 2)

func _active(event: Dictionary) -> void:
	for worm in _queries.units(event.owner):
		if not _catalog.has_behavior(worm, "worm"):
			continue

		for fish in _match.data.players[event.owner].discard:
			if _catalog.has_type(fish, "Fish"):
				event.options.append(
					{
						"label": "Sacrifice Worm · return " + _queries.name_of(fish),
						"task":
						{
							"kind": "item",
							"owner": event.owner,
							"op": "worm",
							"source": worm.uid,
							"targetCard": fish.uid
						}
					}
				)

func _heal(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null:
		_status.heal(target, job.amount)

func _buff(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null:
		_status.buff(target, job.amount)

func _clean(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null:
		_status.clean(target)

func _worm(job: Dictionary) -> void:
	var worm = _queries.unit(job.source)
	var player: Dictionary = _match.data.players[job.owner]
	var fish = null

	for card in player.discard:
		if card.uid == job.targetCard and _catalog.has_type(card, "Fish"):
			fish = card

	if worm == null or not _catalog.has_behavior(worm, "worm") or fish == null:
		return

	_events.append("sacrifice", _queries.visual_card(worm))
	_lifecycle.destroy(worm)

	if _match.data.winner == null:
		player.discard.erase(fish)
		_lifecycle.reset(fish)
		player.hand.append(fish)

func _plates(_event: Dictionary) -> void:
	var game := _match.data

	if game.get("itemResolvingPlate", false) or not game.has("itemPlates"):
		return

	var previous: Dictionary = game.get("itemPositions", {})
	var positions := {}
	var hits := []

	for card in _queries.units():
		var position := "%d/%d" % [card.owner, card.slot]
		var row: Array = game.itemPlates[card.owner]
		var plate = row[card.slot] if row.size() > card.slot else null

		positions[card.uid] = position

		if plate != null and previous.get(card.uid) != position:
			hits.append({"target": card.uid, "amount": 10, "source": plate.source, "special": true})

	game.itemPositions = positions

	if not hits.is_empty():
		game.itemResolvingPlate = true
		_damage.damage(hits)
		game.erase("itemResolvingPlate")
