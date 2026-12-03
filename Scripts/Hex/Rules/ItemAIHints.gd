class_name HexItemAIHints
extends RefCounted
## The current item roster's hints are separate from both effects and tactical search.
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
	for kind in ["item", "town", "shore"]:
		if not _hints.register_choice(kind, self, "_" + kind):
			return false

	for key in [
		"rock",
		"carrot",
		"wheat",
		"bed",
		"pressure-plate",
		"book",
		"maggot",
		"ale",
		"catnip",
		"brick",
		"turnip",
		"melon",
		"wagon-wheel",
		"brown-mushroom",
		"redberry",
		"lily-pad"
	]:
		if not _hints.register_spell(key, self, "_spell"):
			return false

	return true

func _card_score(uid: String) -> float:
	var card = _queries.card(uid)

	return _hints.card_value(card) if card != null else -100.0

func _item(option: Dictionary) -> float:
	var task: Dictionary = option.task
	var target = _queries.unit(task.get("target", ""))
	var score := -100.0

	match task.op:
		"worm":
			score = _card_score(task.targetCard)
		"destroyOne":
			if target != null:
				score = (
					(1.0 if target.owner != task.owner else -1.0)
					* (float(_stats.stats(target).attack) + float(target.hp) + 5.0)
				)
		"destroyTrinket":
			var trinket = _queries.artifact(task.target)

			if trinket != null:
				score = 8.0 if trinket.owner != task.owner else -8.0
		"seagull":
			score = 4.0
		"recoverItem":
			score = _card_score(task.target)
		"recycle":
			var card = _queries.card(task.cardUid)

			if card != null:
				score = (
					_hints.spell_score(task.owner, card, task)
					if _catalog.is_type(card, "Spell")
					else _hints.card_value(card) - 2.0
				)
		"garbageStart":
			if target != null:
				score = (
					8.0
					if _catalog.has_behavior(target, "black-fly")
					else (6.0 if _catalog.has_behavior(target, "crate") else -5.0)
				)
		_:
			if target != null:
				var friendly := 1.0 if target.owner == task.owner else -1.0

				if task.op == "buff":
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
							+ (5.0 if task.op == "clean" and impaired else 0.0)
						)
					)

	return score

func _town(option: Dictionary) -> float:
	var task: Dictionary = option.task
	var target = _queries.unit(task.get("target", ""))
	var score := 1.0

	match task.op:
		"heal":
			score = -100.0

			if target != null:
				score = (
					(1.0 if target.owner == task.owner else -1.0)
					* minf(float(task.amount), float(_stats.stats(target).maxHp) - float(target.hp))
				)
		"returnFish":
			score = -100.0

			if target != null:
				score = (
					_hints.card_value(target)
					if target.owner != task.owner
					else (3.0 if target.hp < 2 else -5.0)
				)
		"increaseStack":
			score = -100.0 if target == null else (5.0 if target.owner == task.owner else -8.0)
		"putCat":
			score = _card_score(task.target)
		"tombstone":
			score = 8.0
		"scratch":
			var original: Dictionary = task.original

			score = (
				8.0
				if _hints.spell_score(original.owner, original.card, original.option) > 0
				else -8.0
			)
		"recover":
			score = 7.0

	return score

func _shore(option: Dictionary) -> float:
	var task: Dictionary = option.task
	var target = _queries.unit(task.get("target", ""))
	var score := 2.0

	match task.op:
		"frog":
			score = 3.0 - _hints.card_value(target) if target != null else -100.0
		"mark", "inevitable":
			score = _hints.card_value(target) if target != null else 0.0
		"dollar":
			if target != null:
				score = (1.0 if target.owner != task.owner else -1.0) * _hints.card_value(target)
			else:
				score = 0.0
		"berries":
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
		"fence":
			score = 0.0 if target == null else (4.0 if target.owner == task.owner else -8.0)
		"discard", "fencePay":
			var card = _queries.card(task.target)

			score = -_hints.card_value(card) if card != null else 0.0

	return score

func _spell(request: Dictionary) -> float:
	var side: int = request.owner
	var card: Dictionary = request.card
	var option: Dictionary = request.option
	var target = _queries.unit(option.get("target", ""))
	var behavior := _catalog.behavior(card)
	var player: Dictionary = _match.data.players[side]
	var score := 0.0

	match behavior:
		"rock":
			score = 0.0 if target == null else 4.0 + (7.0 if target.hp <= 1 else 0.0)
		"carrot":
			if target != null:
				score = (
					(1.0 if target.owner == side else -1.0)
					* (float(_stats.stats(target).maxHp) - float(target.hp))
					* 3.0
				)
		"wheat":
			score = 0.0 if target == null else (4.0 if target.owner == side else -5.0)
		"bed":
			score = (
				0.0
				if target == null
				else (float(_stats.stats(target).attack) + 3.0 if target.owner != side else -8.0)
			)
		"pressure-plate":
			score = 7.0 if option.side != side else 1.0
		"book":
			score = 8.0 if player.deck.size() >= 2 else -100.0
		"maggot":
			if target != null:
				score = (
					(1.0 if target.owner != side else -1.0)
					* minf(3.0, float(_stats.stats(target).attack))
					* 3.0
				)
		"ale":
			if target != null:
				score = (
					(5.0 if target.hp > 1 else -15.0)
					if target.owner == side
					else (12.0 if target.hp <= 1 else -8.0)
				)
		"catnip", "brick", "turnip", "melon":
			if target != null:
				score = (
					(1.0 if target.owner == side else -1.0)
					* (float(_stats.stats(target).attack) if behavior == "catnip" else 4.0)
				)
		"wagon-wheel":
			score = 8.0 if player.hand.size() < 3 and player.deck.size() >= 5 else -6.0
		"brown-mushroom":
			score = (
				minf(3.0, float(_stats.stats(target).maxHp) - float(target.hp)) - 1.0
				if target != null and target.owner == side
				else -100.0
			)
		"redberry":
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
		"lily-pad":
			var slot: int = option.slot
			var pads: Array = _match.data.get("shoreLilyPads", [[], []])[side]
			var occupied = player.board[slot]

			score = (-5.0 if pads.any(func(existing): return existing == slot) else 1.0)
			score += 4.0 if occupied != null and _catalog.has_type(occupied, "Amphibean") else 0.0

	return score
