class_name HexEffectAIHints
extends RefCounted
## Effect-based hints are separate from both effects and tactical search.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _stats: HexBattleStatService
var _legality: HexBattleLegality
var _hints: HexBattleAIHints

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	stats: HexBattleStatService,
	legality: HexBattleLegality,
	hints: HexBattleAIHints
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_stats = stats
	_legality = legality
	_hints = hints

func install() -> bool:
	if not _hints.register_choice("effect", self, "_choice_score"):
		return false

	for key in [
		"damage",
		"heal",
		"attack-buff",
		"sleep",
		"slot-damage",
		"draw",
		"attack-health-buff",
		"double-attack-then-stun",
		"shield",
		"stack-then-shield",
		"stalwart-per-spell",
		"replace-hands",
		"coin-heal-or-weaken",
		"cleanse",
		"slot-type-attack"
	]:
		if not _hints.register_spell(key, self, "_spell"):
			return false

	return true

func _card_score(uid: String) -> float:
	var card = _queries.card(uid)

	return _hints.card_value(card) if card != null else -100.0

func _choice_score(option: Dictionary) -> float:
	var op: String = option.task.get("op", "")

	if (
		op
		in [
			"heal",
			"buff-attack",
			"restore-unit",
			"sacrifice-recover-type",
			"destroy-unit",
			"destroy-trinket",
			"exile-discard-type-entry",
			"sacrifice-recover-start",
			"sacrifice-recover-choice",
			"recover-card",
			"recycle"
		]
	):
		return _unit_choice(option)

	if (
		op
		in [
			"protect-with-stack",
			"death-stack-draw",
			"deploy-type-from-deck",
			"recover-unit-type",
			"return-type-unit",
			"heal-with-source",
			"increase-stack"
		]
	):
		return _stack_choice(option)

	return _phase_choice(option)

func _unit_choice(option: Dictionary) -> float:
	var task: Dictionary = option.task
	var target = _queries.unit(task.get("target", ""))
	var score := -100.0

	match task.op:
		"sacrifice-recover-type":
			score = _card_score(task.targetCard)
		"destroy-unit":
			if target != null:
				score = (
					(1.0 if target.owner != task.owner else -1.0)
					* (float(_stats.stats(target).attack) + float(target.hp) + 5.0)
				)
		"destroy-trinket":
			var trinket = _queries.artifact(task.target)

			if trinket != null:
				score = 8.0 if trinket.owner != task.owner else -8.0
		"exile-discard-type-entry":
			score = 4.0
		"recover-card":
			score = _card_score(task.target)
		"recycle":
			var card = _queries.card(task.cardUid)

			if card != null:
				score = (
					_hints.spell_score(task.owner, card, task)
					if _catalog.is_type(card, "Spell")
					else _hints.card_value(card) - 2.0
				)
		"sacrifice-recover-start":
			if target != null:
				score = (
					8.0
					if _catalog.has_effect(target, "expendable")
					else (6.0 if _catalog.has_effect(target, "draw-on-death") else -5.0)
				)
		_:
			if target != null:
				var friendly := 1.0 if target.owner == task.owner else -1.0

				if task.op == "buff-attack":
					score = friendly * (6.0 if _legality.ready(target) else 1.0)
				else:
					var impaired: bool = (
						target.get("itemSleep") != null
						or target.get("burn") != null
						or target.get("stunUntil", -1) >= _match.data.turn
					)

					score = (
						friendly
						* (
							(float(_stats.stats(target).maxHp) - float(target.hp)) * 3.0
							+ (5.0 if task.op == "restore-unit" and impaired else 0.0)
						)
					)

	return score

func _stack_choice(option: Dictionary) -> float:
	var task: Dictionary = option.task
	var target = _queries.unit(task.get("target", ""))
	var score := 1.0

	match task.op:
		"heal-with-source":
			score = -100.0

			if target != null:
				score = (
					(1.0 if target.owner == task.owner else -1.0)
					* minf(float(task.amount), float(_stats.stats(target).maxHp) - float(target.hp))
				)
		"return-type-unit":
			score = -100.0

			if target != null:
				score = (
					_hints.card_value(target)
					if target.owner != task.owner
					else (3.0 if target.hp < 2 else -5.0)
				)
		"increase-stack":
			score = -100.0 if target == null else (5.0 if target.owner == task.owner else -8.0)
		"deploy-type-from-deck":
			score = _card_score(task.target)
		"death-stack-draw":
			score = 8.0
		"protect-with-stack":
			var original: Dictionary = task.original

			score = (
				8.0
				if _hints.spell_score(original.owner, original.card, original.option) > 0
				else -8.0
			)
		"recover-unit-type":
			score = 7.0

	return score

func _phase_choice(option: Dictionary) -> float:
	var task: Dictionary = option.task
	var target = _queries.unit(task.get("target", ""))
	var score := 2.0

	match task.op:
		"sacrifice-type-entry":
			score = 3.0 - _hints.card_value(target) if target != null else -100.0
		"mark-target", "destroy-marked":
			score = _hints.card_value(target) if target != null else 0.0
		"sacrifice-return-unit":
			if target != null:
				score = (1.0 if target.owner != task.owner else -1.0) * _hints.card_value(target)
			else:
				score = 0.0
		"sacrifice-lane-buff":
			var source = _queries.unit(task.source)

			score = (
				0.0
				if target == null
				else (
					4.0 + float(source.get("itemStacks", {}).get("berry", 0))
					if source != null
					else 4.0
				)
			)
		"discard-for-shield-start":
			score = 0.0 if target == null else (4.0 if target.owner == task.owner else -8.0)
		"discard-card", "discard-for-shield-pay":
			var card = _queries.card(task.target)

			score = -_hints.card_value(card) if card != null else 0.0

	return score

func _spell(request: Dictionary) -> float:
	var side: int = request.owner
	var card: Dictionary = request.card
	var option: Dictionary = request.option
	var target = _queries.unit(option.get("target", ""))
	var behavior: String = request.effect.key()
	var player: Dictionary = _match.data.players[side]
	var score := 0.0

	match behavior:
		"damage":
			score = 0.0 if target == null else 4.0 + (7.0 if target.hp <= 1 else 0.0)
		"heal":
			if target != null:
				score = (
					(1.0 if target.owner == side else -1.0)
					* (float(_stats.stats(target).maxHp) - float(target.hp))
					* 3.0
				)
		"attack-buff":
			if target != null:
				score = (
					(4.0 if target.owner == side else -5.0)
					if request.effect.amount >= 0
					else (
						(1.0 if target.owner != side else -1.0)
						* minf(absf(request.effect.amount), float(_stats.stats(target).attack))
						* 3.0
					)
				)

		"sleep":
			score = (
				0.0
				if target == null
				else (float(_stats.stats(target).attack) + 3.0 if target.owner != side else -8.0)
			)
		"slot-damage":
			score = 7.0 if option.side != side else 1.0
		"draw":
			score = 8.0 if player.deck.size() >= 2 else -100.0
		"attack-health-buff":
			if target != null:
				score = (
					(5.0 if target.hp > 1 else -15.0)
					if target.owner == side
					else (12.0 if target.hp <= 1 else -8.0)
				)
		"double-attack-then-stun", "shield", "stack-then-shield", "stalwart-per-spell":
			if target != null:
				score = (
					(1.0 if target.owner == side else -1.0)
					* (
						float(_stats.stats(target).attack)
						if behavior == "double-attack-then-stun"
						else 4.0
					)
				)
		"replace-hands":
			score = 8.0 if player.hand.size() < 3 and player.deck.size() >= 5 else -6.0
		"coin-heal-or-weaken":
			score = (
				minf(3.0, float(_stats.stats(target).maxHp) - float(target.hp)) - 1.0
				if target != null and target.owner == side
				else -100.0
			)
		"cleanse":
			if (
				target != null
				and target.owner == side
				and (
					target.get("stunUntil", 0) != 0
					or target.get("burn") != null
					or target.get("itemSleep") != null
				)
			):
				score = 5.0
			else:
				score = -3.0
		"slot-type-attack":
			var slot: int = option.slot
			var pads: Array = _match.data.get("shoreLilyPads", [[], []])[side]
			var occupied = player.board[slot]

			score = (-5.0 if pads.any(func(existing): return existing == slot) else 1.0)
			score += 4.0 if occupied != null and _catalog.has_type(occupied, "Amphibean") else 0.0

	return score
