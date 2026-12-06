class_name HexBattleDamageService
extends RefCounted
## Resolves simultaneous hits before lethal prevention and the loss check.
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _lifecycle: HexBattleLifecycle
var _events: HexBattleEvents
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	queries: HexBattleQueries,
	status: HexBattleStatusService,
	lifecycle: HexBattleLifecycle,
	events: HexBattleEvents,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_queries = queries
	_status = status
	_lifecycle = lifecycle
	_events = events
	_resolution = resolution

func damage(hits: Array) -> Array:
	var batch := _events.begin_batch()
	var request := {"hits": hits.duplicate(true)}

	_resolution.notify("before_damage", request)

	var result := _apply_hits(request.hits)

	_events.end_batch(batch)

	return result

func ability_damage(
	side: int, target_uid: String, amount: int, source: Variant, extra: Dictionary = {}
) -> bool:
	var target = _queries.unit(target_uid)

	if target == null:
		return false

	if not _status.can_affect(side, target, source, extra.get("special", false), true):
		return false

	var hit := {"target": target_uid, "amount": amount, "source": source, "wardChecked": true}

	hit.merge(extra, true)
	damage([hit])

	return true

func _apply_hits(hits: Array) -> Array:
	var game := _match.data
	var result := []
	var reflections := []

	for hit in hits:
		var target = _queries.unit(hit.target)

		if target == null or target.hp <= 0 or not _can_hit(hit, target):
			continue

		var source = hit.get("source")
		var amount := maxi(0, int(hit.amount))

		if source != null and _queries.keyword(source, "penetrate") > 0:
			hit.ignoreShield = true

		if target.get("amberUntil", -1) >= game.turn and target.get("stunUntil", -1) >= game.turn:
			amount = maxi(0, amount - 1)

		if amount > 0:
			_resolution.notify("before_shield", {"hit": hit, "target": target})

		var reflect: bool = (
			target.get("reflectUntil", -1) >= game.turn or _queries.keyword(target, "reflect") > 0
		)

		var absorbed := (
			0 if hit.get("ignoreShield", false) else mini(amount, int(target.get("shield", 0)))
		)

		target.shield = maxi(0, int(target.get("shield", 0)) - absorbed)
		amount -= absorbed

		if target.has("tempShield"):
			target.tempShield = maxi(0, int(target.tempShield) - absorbed)

		if absorbed > 0 and reflect and source != null and not hit.get("reflected", false):
			reflections.append(
				{
					"target": source.uid,
					"amount": absorbed,
					"source": target.duplicate(true),
					"reflected": true
				}
			)

		var actual := mini(int(target.hp), amount)

		target.hp -= amount

		if not hit.get("combat", false) and (actual > 0 or absorbed > 0):
			_events.append(
				"damage",
				{
					"source": _queries.visual_card(source),
					"target": _queries.visual_card(target),
					"amount": actual,
					"absorbed": absorbed
				}
			)

		if actual <= 0:
			continue

		if source != null:
			target.lastSource = source.uid
		else:
			target.erase("lastSource")

		target.lastCombat = hit.get("combat", false)

		if target.lastCombat:
			game.combatDamageTurn = game.turn

		var event: Dictionary = hit.duplicate(true)

		event.merge(
			{"target": target.uid, "actual": actual, "targetSnapshot": target.duplicate(true)}, true
		)
		result.append(event)
		target.erase("itemSleep")

	for card in _queries.units():
		if (
			card.hp <= 0
			and _queries.keyword(card, "resilient") > 0
			and not card.spent.get("resilient", false)
			and not card.spent.get("lich", false)
		):
			card.spent.resilient = true
			card.hp = 1
			_events.log_message(_queries.name_of(card) + " · Resilient survives at 1 HP.")

	var dead := _lifecycle.deaths()

	if game.winner != null:
		return result

	for index in range(result.size() - 1, -1, -1):
		if result[index].get("combat", false):
			var task: Dictionary = result[index].duplicate(true)

			task.kind = "combatHit"
			_resolution.enqueue(task, true)

	_lifecycle.trigger_deaths(dead)

	if not reflections.is_empty() and game.winner == null:
		damage(reflections)

	_resolution.notify("damage_resolved", {"events": result})

	return result

func _can_hit(hit: Dictionary, target: Dictionary) -> bool:
	var request := {"hit": hit, "target": target, "prevented": false}

	_resolution.notify("before_hit", request)

	if request.prevented:
		return false

	var source = hit.get("source")

	if hit.get("combat", false) or hit.get("wardChecked", false) or source == null:
		return true

	return _status.can_affect(
		source.owner, target, source, false, true, hit.get("untargeted", false)
	)
