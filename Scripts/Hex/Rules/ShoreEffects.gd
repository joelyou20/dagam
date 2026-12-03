class_name HexShoreEffects
extends RefCounted
const SUPPORTED_BEHAVIORS := [
	"wooden-fence",
	"brown-mushroom",
	"redberry",
	"redberry-bush",
	"tall-grass",
	"thicket",
	"bramble",
	"lobster",
	"blue-lobster",
	"lily-pad",
	"frog",
	"snail",
	"snailshell-necklace",
	"oyster",
	"seashell",
	"sand-dollar",
	"wooden-sign",
	"simple-house",
	"chicken-coop",
	"chicken",
	"rooster",
	"firefly",
	"well"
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
		"well": ["_well", {}],
		"sign": ["_sign", {"source": "string"}],
		"chicken": ["_chicken", {"source": "string", "slot": "slot"}],
		"mark": ["_mark", {"source": "string", "target": "string"}],
		"frog": ["_frog", {"source": "string", "target": "string"}],
		"fence": ["_fence", {"source": "string", "target": "string"}],
		"discard": ["_discard", {"source": "string", "target": "string"}],
		"fencePay": ["_discard", {"source": "string", "target": "string", "unit": "string"}],
		"berries": ["_berries", {"source": "string", "target": "string"}],
		"inevitable": ["_inevitable", {"source": "string", "target": "string"}],
		"dollar": ["_dollar", {"source": "string", "target": "string"}]
	}

	for key in tasks:
		if not _resolution.register_task("shore/" + key, self, tasks[key][0], tasks[key][1]):
			return false

	for key in ["brown-mushroom", "redberry", "lily-pad"]:
		var fields := {"option.slot": "slot"} if key == "lily-pad" else {"option.target": "string"}

		if not _resolution.register_task("spell/" + key, self, "_" + key.replace("-", "_"), fields):
			return false

		if not _actions.register_spell_options(
			key, self, "_slot_options" if key == "lily-pad" else "_unit_options"
		):
			return false

	var subscriptions := {
		"unit_entered": "_entry",
		"deaths": "_deaths",
		"pre_phase": "_pre",
		"combat_phase": "_combat",
		"active_options": "_active",
		"card_played": "_played"
	}

	for event in subscriptions:
		if not _resolution.register_trigger(event, "shore", 40, self, subscriptions[event]):
			return false

	return true

func _unit_options(side: int, card: Dictionary) -> Array:
	var result := []

	for target in _queries.units():
		if (
			_queries.spell_targetable(target)
			and (not _catalog.has_behavior(card, "brown-mushroom") or target.owner == side)
		):
			result.append({"target": target.uid, "label": _queries.name_of(target)})

	return result

func _slot_options(side: int, _card: Dictionary) -> Array:
	var result := []

	for slot in range(_match.data.players[side].board.size()):
		result.append({"slot": slot, "label": "Lily Pad"})

	return result

func _brown_mushroom(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target == null or target.owner != job.owner:
		return

	var heads := _coin(job.card)

	if _status.can_affect(job.owner, target, job.card, true, not heads):
		if heads:
			_status.heal(target, 3)
		else:
			target.attackBonus = int(target.get("attackBonus", 0)) - 3

func _redberry(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		_status.clean(target, false)

func _lily_pad(job: Dictionary) -> void:
	var game := _match.data
	var slot: int = job.option.slot

	if slot < 0 or slot >= game.rules.slots:
		return

	if not game.has("shoreLilyPads"):
		game.shoreLilyPads = [[], []]

	if not game.shoreLilyPads[job.owner].any(func(existing): return existing == slot):
		game.shoreLilyPads[job.owner].append(slot)

	_events.append(
		"status",
		{
			"source": _queries.visual_card(job.card),
			"owner": job.owner,
			"slot": slot,
			"text": "Lily Pad",
			"positive": true
		}
	)

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if _catalog.has_behavior(card, "frog"):
		_choices.ask_units(
			card.owner,
			"shore",
			"frog",
			card,
			func(target):
				return (
					target.owner == card.owner
					and target.uid != card.uid
					and _catalog.has_type(target, "Insect")
				),
			{},
			true
		)

	if _catalog.has_behavior(card, "snail"):
		_request_mark(card)

	if _catalog.has_behavior(card, "firefly"):
		for ally in _queries.other_allies(card):
			if ally.slot >= _match.data.rules.columns:
				ally.attackBonus = int(ally.get("attackBonus", 0)) + 1

	for snail in _queries.units():
		if _catalog.has_behavior(snail, "snail") and not snail.get("shoreMark"):
			_request_mark(snail)

func _deaths(event: Dictionary) -> void:
	for snail in _queries.units():
		if (
			_catalog.has_behavior(snail, "snail")
			and event.units.any(func(dead): return dead.uid == snail.get("shoreMark"))
		):
			snail.erase("shoreMark")
			_request_mark(snail)

func _pre(event: Dictionary) -> void:
	for sign_card in _queries.trinkets(event.owner, "wooden-sign"):
		_resolution.enqueue(_choices.task(event.owner, "shore", "sign", sign_card))

	for coop in _queries.trinkets(event.owner, "chicken-coop"):
		var options := []

		for option in _actions.play_options(
			event.owner, {"id": _catalog.id_for_behavior("chicken")}
		):
			options.append(
				{
					"label": option.label,
					"task":
					_choices.task(event.owner, "shore", "chicken", coop, {"slot": option.slot})
				}
			)

		_resolution.ask(event.owner, "Chicken Coop", options)

func _combat(event: Dictionary) -> void:
	for card in _queries.units(event.owner):
		if _catalog.has_behavior(card, "snail"):
			_stack(card, "inevitable")

		if _catalog.has_behavior(card, "chicken") and _coin(card):
			_status.stun(card)

func _active(event: Dictionary) -> void:
	var game := _match.data
	var side: int = event.owner
	var main: bool = game.phase in ["pre", "post"]

	for fence in _queries.trinkets(side, "wooden-fence"):
		if (
			main
			and fence.get("shoreUsed", -1) != game.turn
			and not game.players[side].hand.is_empty()
		):
			for option in _choices.unit_options(side, "shore", "fence", fence):
				option.label = "Wooden Fence · " + option.label
				event.options.append(option)

	for card in _queries.units(side):
		if main and _catalog.has_behavior(card, "redberry-bush"):
			var other = game.players[side].board[
				(int(card.slot) + int(game.rules.columns)) % int(game.rules.slots)
			]

			if other != null:
				event.options.append(
					{
						"label": "Redberry Bush · harvest",
						"task": _choices.task(side, "shore", "berries", card, {"target": other.uid})
					}
				)

		if (
			_catalog.has_behavior(card, "snail")
			and card.get("itemStacks", {}).get("inevitable", 0) >= 3
		):
			var target = _queries.unit(card.get("shoreMark", ""))

			if target != null and target.owner == 1 - side:
				event.options.append(
					{
						"label": "Snail · inevitable",
						"task":
						_choices.task(side, "shore", "inevitable", card, {"target": target.uid})
					}
				)

	for dollar in _queries.trinkets(side, "sand-dollar"):
		for option in _choices.unit_options(side, "shore", "dollar", dollar):
			option.label = "Sand Dollar · " + option.label
			event.options.append(option)

func _played(job: Dictionary) -> void:
	if _catalog.definition(job.card).subtype != "Equipment":
		return

	var target = _queries.unit(job.option.target)

	if (
		target != null
		and _catalog.has_type(target, "Crustacean")
		and _queries.gear(target).any(func(card): return card.uid == job.card.uid)
	):
		for shell in _queries.trinkets(job.owner, "seashell"):
			_draw.draw(job.owner)

func _request_mark(card: Dictionary) -> void:
	if card.get("shoreMarkPending", false):
		return

	var enemies := _queries.units(1 - int(card.owner)).filter(_queries.spell_targetable)

	if enemies.is_empty():
		return

	card.shoreMarkPending = true
	_choices.ask_units(
		card.owner, "shore", "mark", card, func(target): return target.owner != card.owner
	)

func _coin(card: Dictionary) -> bool:
	var heads := HexBattleRandom.next_value(_match.data) < 0.5

	_events.log_message(_queries.name_of(card) + " · " + ("Heads" if heads else "Tails"))

	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": "Heads" if heads else "Tails", "positive": heads})
	_events.append("status", visual)

	return heads

func _stack(card: Dictionary, name: String) -> void:
	if not card.has("itemStacks"):
		card.itemStacks = {}

	card.itemStacks[name] = int(card.itemStacks.get(name, 0)) + 1

	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": name + " +1", "positive": true})
	_events.append("status", visual)

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.source)

	return _queries.artifact(job.source) if source == null else source

func _well(job: Dictionary) -> void:
	_draw.draw(job.owner)

func _sign(job: Dictionary) -> void:
	var source = _source(job)

	if source != null:
		_draw.draw(job.owner)
		_discard_choice(job.owner, source)

func _chicken(job: Dictionary) -> void:
	var source = _source(job)
	var id := _catalog.id_for_behavior("chicken")

	if (
		source != null
		and _actions.play_options(job.owner, {"id": id}).any(
			func(option): return option.slot == job.slot
		)
	):
		_actions.summon(job.owner, id, job.slot)

func _mark(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if source != null:
		source.erase("shoreMarkPending")

		if target != null and target.owner != job.owner:
			source.shoreMark = target.uid

func _frog(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if (
		source != null
		and target != null
		and target.owner == job.owner
		and _catalog.has_type(target, "Insect")
	):
		_lifecycle.destroy(target)

		if _queries.unit(source.uid) != null:
			source.attackBonus = int(source.get("attackBonus", 0)) + 2

func _fence(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if source != null and source.get("shoreUsed", -1) != _match.data.turn and target != null:
		_discard_choice(job.owner, source, "fencePay", {"unit": target.uid})

func _discard_choice(
	side: int, source: Dictionary, op := "discard", extra: Dictionary = {}
) -> void:
	var options := []

	for card in _match.data.players[side].hand:
		var details := extra.duplicate(true)

		details.target = card.uid
		options.append(
			{
				"label": _queries.name_of(card),
				"task": _choices.task(side, "shore", op, source, details)
			}
		)

	_resolution.ask(side, _queries.name_of(source) + " · discard a card", options)

func _discard(job: Dictionary) -> void:
	var source = _source(job)

	if job.op == "fencePay" and (source == null or source.get("shoreUsed", -1) == _match.data.turn):
		return

	var card = _actions.take_from_hand(job.owner, job.target)

	if card == null:
		return

	_lifecycle.discard(card)
	_events.append("discard", _queries.visual_card(card))

	if job.op == "fencePay":
		source.shoreUsed = _match.data.turn

		var target = _queries.unit(job.unit)

		if target != null and _status.can_affect(job.owner, target, source, true, false):
			_status.shield(target, 2)

func _berries(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if (
		source == null
		or not _catalog.has_behavior(source, "redberry-bush")
		or target == null
		or target.owner != job.owner
		or _queries.lane(target.slot) != _queries.lane(source.slot)
	):
		return

	var amount: int = source.get("itemStacks", {}).get("berry", 0)

	_lifecycle.destroy(source)

	if _queries.unit(target.uid) != null:
		target.attackBonus = int(target.get("attackBonus", 0)) + amount

func _inevitable(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if (
		source == null
		or source.get("itemStacks", {}).get("inevitable", 0) < 3
		or target == null
		or target.uid != source.get("shoreMark")
		or target.owner == job.owner
	):
		return

	source.itemStacks.inevitable -= 3

	if _status.can_affect(job.owner, target, source, true, true):
		_lifecycle.destroy(target)

func _dollar(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if (
		source != null
		and target != null
		and _lifecycle.sacrifice_trinket(source)
		and _status.can_affect(job.owner, target, source, true, target.owner != job.owner)
	):
		_lifecycle.return_to_hand(target)
