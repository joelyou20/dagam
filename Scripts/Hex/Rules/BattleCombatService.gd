class_name HexBattleCombatService
extends RefCounted
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _legality: HexBattleLegality
var _stats: HexBattleStatService
var _damage: HexBattleDamageService
var _events: HexBattleEvents
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	queries: HexBattleQueries,
	legality: HexBattleLegality,
	stats: HexBattleStatService,
	damage_service: HexBattleDamageService,
	events: HexBattleEvents,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_queries = queries
	_legality = legality
	_stats = stats
	_damage = damage_service
	_events = events
	_resolution = resolution

func install() -> bool:
	return (
		_resolution.register_task("combat", self, "_combat")
		and _resolution.register_task("strike", self, "_combat", {"attack": "string"})
		and _resolution.register_task("afterStrike", self, "_after_strike")
		and _resolution.register_task(
			"attackTrigger",
			self,
			"_attack_trigger",
			{"attacker": "string", "target": "string", "attack": "string"}
		)
		and _resolution.register_task(
			"combatHit",
			self,
			"_combat_hit",
			{"source": "dictionary", "target": "string", "actual": "int"}
		)
		and _resolution.register_task("postEffects", self, "_post_effects", {"owner": "side"})
	)

func declare(side: int, attacker_uid: String, target_uid: String) -> bool:
	var game := _match.data

	if (
		game.winner != null
		or game.phase != "combat"
		or side != game.active
		or not game.stack.is_empty()
		or game.choice != null
	):
		return false

	var attacker = _queries.unit(attacker_uid)
	var target = _queries.unit(target_uid)

	if (
		attacker == null
		or target == null
		or not _legality.ready(attacker)
		or not _legality.targets(attacker).any(func(card): return card.uid == target_uid)
	):
		return false

	game.serial += 1

	var attack := {
		"id": "ha-%d" % game.serial,
		"attacker": attacker_uid,
		"target": target_uid,
		"canceled": false
	}

	game.attacks.append(attack)
	_resolution.queue_response(
		{
			"kind": "attack",
			"actor": side,
			"attack": attack.id,
			"attacker": attacker_uid,
			"target": target_uid
		},
		{
			"kind": "attackTrigger",
			"attacker": attacker_uid,
			"target": target_uid,
			"attack": attack.id
		}
	)
	_resolution.enqueue({"kind": "strike", "attack": attack.id})
	_resolution.enqueue({"kind": "afterStrike"})

	return _resolution.pump()

func resolve(attack_id := "") -> void:
	var game := _match.data
	var hits := []
	var visuals := []

	if not game.has("combatParticipants"):
		game.combatParticipants = []

	for attack in game.attacks:
		if attack.get("resolved", false) or (not attack_id.is_empty() and attack.id != attack_id):
			continue

		attack.resolved = true

		var attacker = _queries.unit(attack.attacker)
		var target = _queries.unit(attack.target)

		if (
			attack.get("canceled", false)
			or attacker == null
			or target == null
			or not _legality.targets(attacker).any(func(card): return card.uid == target.uid)
		):
			continue

		visuals.append(
			{
				"attacker": attacker.uid,
				"defender": target.uid,
				"attackerId": attacker.id,
				"defenderId": target.id,
				"owner": attacker.owner,
				"attackerSlot": attacker.slot,
				"defenderSlot": target.slot
			}
		)
		hits.append(
			{
				"source": attacker.duplicate(true),
				"target": target.uid,
				"amount": _stats.stats(attacker).attack + int(attack.get("chargeBonus", 0)),
				"combat": true,
				"ignoreShield": _queries.keyword(attacker, "penetrate") > 0
			}
		)
		hits.append(
			{
				"source": target.duplicate(true),
				"target": attacker.uid,
				"amount": _stats.stats(target).attack,
				"combat": true,
				"ignoreShield": _queries.keyword(target, "penetrate") > 0
			}
		)
		game.combatParticipants.append(attacker.uid)

	_events.log_message(
		"Combat resolves · %d attack%s." % [visuals.size(), "" if visuals.size() == 1 else "s"]
	)

	var queued := []

	for visual in visuals:
		queued.append(_events.append("attack", visual))

	var damage_events := _damage.damage(hits)

	for visual in queued:
		visual.damage = _total_damage(damage_events, visual.attacker, visual.defender)
		visual.retaliation = _total_damage(damage_events, visual.defender, visual.attacker)

func _total_damage(events: Array, source_uid: String, target_uid: String) -> int:
	var result := 0

	for event in events:
		if event.get("source", {}).get("uid") == source_uid and event.target == target_uid:
			result += int(event.actual)

	return result

func _combat(job: Dictionary) -> void:
	resolve(job.get("attack", ""))

func _attack_trigger(job: Dictionary) -> void:
	var attacker = _queries.unit(job.attacker)
	var target = _queries.unit(job.target)

	if attacker != null and target != null:
		_resolution.notify("attack_declared", {"attacker": attacker, "target": target, "job": job})

func _combat_hit(job: Dictionary) -> void:
	_resolution.notify("combat_hit", job)

func _post_effects(job: Dictionary) -> void:
	_resolution.notify("post_combat", job)

func _after_strike(job: Dictionary) -> void:
	_resolution.notify("after_strike", job)
