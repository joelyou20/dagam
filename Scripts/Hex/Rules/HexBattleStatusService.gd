class_name HexBattleStatusService
extends RefCounted
## Mutates temporary combat state and reports committed visual events.
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _stats: HexBattleStatService
var _events: HexBattleEvents
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	queries: HexBattleQueries,
	stats: HexBattleStatService,
	events: HexBattleEvents,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_queries = queries
	_stats = stats
	_events = events
	_resolution = resolution

func install() -> bool:
	return _resolution.register_trigger("refresh", "health", 10, self, "_refresh_health")

func shield(card: Dictionary, amount: int) -> void:
	if card.get("noShieldUntil", -1) >= _match.data.turn:
		return

	card.shield = int(card.get("shield", 0)) + amount

	if amount > 0:
		var visual: Dictionary = _queries.visual_card(card)

		visual.merge({"text": "+%d Shield" % amount, "positive": true})
		_events.append("status", visual)

func clear_shield(card: Dictionary) -> void:
	if card.get("shield", 0) <= 0:
		return

	card.shield = 0
	card.erase("tempShield")
	card.erase("tempShieldUntil")
	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": "Shield removed", "positive": false})
	_events.append("status", visual)

func heal(card: Dictionary, amount: int) -> int:
	var before: int = card.hp

	card.hp = mini(int(_stats.stats(card).maxHp), int(card.hp) + amount)

	var actual: int = card.hp - before

	if actual > 0:
		var visual: Dictionary = _queries.visual_card(card)

		visual.amount = actual
		_events.append("heal", visual)

	return actual

func buff(card: Dictionary, attack: int, until := -1) -> void:
	if not card.has("mods"):
		card.mods = []

	card.mods.append({"attack": attack, "until": _match.data.turn if until < 0 else until})

	if attack != 0:
		var visual: Dictionary = _queries.visual_card(card)

		visual.merge(
			{"text": ("+" if attack > 0 else "") + str(attack) + " ATK", "positive": attack > 0}
		)
		_events.append("status", visual)

func grant(card: Dictionary, keyword: String, amount := 1, until := -1) -> void:
	if not card.has("grants"):
		card.grants = []

	card.grants.append(
		{"id": keyword, "value": amount, "until": _match.data.turn if until < 0 else until}
	)

func stun(card: Dictionary) -> void:
	var proposal := {"target": card, "prevented": false}

	_resolution.notify("before_stun", proposal)

	if proposal.prevented:
		return

	var game := _match.data
	var before: bool = (
		game.active == card.owner
		and game.phase in ["start", "pre"]
		and (_queries.keyword(card, "sprint") > 0 or card.playedTurn < game.turn)
	)

	card.stunUntil = maxi(
		int(card.get("stunUntil", 0)), int(game.turn) if before else next_owner_end(card.owner)
	)

func next_owner_end(side: int) -> int:
	return int(_match.data.turn) + (2 if _match.data.active == side else 1)

func can_affect(
	side: int,
	target: Dictionary,
	source: Variant,
	special := false,
	harmful := true,
	untargeted := false
) -> bool:
	if target.get("invisibleUntil") != null and not untargeted:
		return false

	if special and not _queries.spell_targetable(target):
		return false

	if harmful and _queries.ward_remaining(target) > 0:
		target.wardRemaining = _queries.ward_remaining(target) - 1
		target.erase("wardTurn")
		_events.append(
			"ward",
			{
				"source": _queries.visual_card(source),
				"target": _queries.visual_card(target),
				"remaining": target.wardRemaining
			}
		)
		_resolution.notify("ward_spent", {"target": target, "owner": side})
		_events.log_message(
			(
				"%s · Ward prevented an effect · %d remaining."
				% [_queries.name_of(target), target.wardRemaining]
			)
		)

		return false

	return true

func clean(card: Dictionary, fully_heal := true) -> void:
	for key in [
		"stunUntil",
		"burn",
		"scars",
		"zeroAttackUntil",
		"noShieldUntil",
		"enraptureDue",
		"sacrificeAtEnd",
		"itemSleep"
	]:
		card.erase(key)

	card.mods = card.get("mods", []).filter(
		func(modifier): return modifier.get("attack", 0) >= 0 and modifier.get("maxHp", 0) >= 0
	)
	card.attackBonus = maxi(0, int(card.get("attackBonus", 0)))
	_resolution.notify("refresh")

	if fully_heal:
		heal(card, _stats.stats(card).maxHp)

func _refresh_health(_event: Dictionary) -> void:
	for card in _queries.units():
		var maximum: int = _stats.stats(card).maxHp
		var previous: int = card.get("maxHp", maximum)

		if previous == 0:
			previous = maximum

		card.hp = mini(maximum, int(card.hp) + maxi(0, maximum - previous))
		card.maxHp = maximum
