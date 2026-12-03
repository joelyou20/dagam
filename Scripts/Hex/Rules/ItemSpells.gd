class_name HexItemSpells
extends RefCounted
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _damage: HexBattleDamageService
var _actions: HexBattleActions
var _resolution: HexBattleResolution
var _events: HexBattleEvents

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	status: HexBattleStatusService,
	damage_service: HexBattleDamageService,
	actions: HexBattleActions,
	resolution: HexBattleResolution,
	events: HexBattleEvents
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_status = status
	_damage = damage_service
	_actions = actions
	_resolution = resolution
	_events = events

func install() -> bool:
	var spells := {
		"rock": ["_rock", "_enemy_options"],
		"carrot": ["_carrot", "_unit_options"],
		"wheat": ["_wheat", "_unit_options"],
		"bed": ["_bed", "_unit_options"],
		"pressure-plate": ["_pressure_plate", "_empty_options"]
	}

	for key in spells:
		var fields := (
			{"option.side": "side", "option.slot": "slot"}
			if key == "pressure-plate"
			else {"option.target": "string"}
		)

		if not _resolution.register_task("spell/" + key, self, spells[key][0], fields):
			return false

		if not _actions.register_spell_options(key, self, spells[key][1]):
			return false

	return true

func _unit_options(_side: int, _card: Dictionary) -> Array:
	return _queries.units().filter(_queries.spell_targetable).map(
		func(card): return {"target": card.uid, "label": _queries.name_of(card)}
	)

func _enemy_options(side: int, card: Dictionary) -> Array:
	return _unit_options(side, card).filter(
		func(option): return _queries.unit(option.target).owner != side
	)

func _empty_options(side: int, _card: Dictionary) -> Array:
	var result := []

	for owner in range(2):
		var board: Array = _match.data.players[owner].board

		for slot in range(board.size()):
			if board[slot] == null:
				result.append(
					{
						"side": owner,
						"slot": slot,
						"label":
						"%s empty slot %d" % ["Your" if owner == side else "Enemy", slot + 1]
					}
				)

	return result

func _rock(job: Dictionary) -> void:
	_damage.ability_damage(job.owner, job.option.target, 1, job.card, {"special": true})

func _carrot(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		_status.heal(target, 1)

func _wheat(job: Dictionary) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		_status.buff(target, 1)

func _bed(job: Dictionary) -> void:
	var game := _match.data
	var target = _queries.unit(job.option.target)

	if target == null or not _status.can_affect(job.owner, target, job.card, true, true):
		return

	target.itemSleep = {
		"until":
		(
			game.players[target.owner].turns
			+ (1 if game.active == target.owner and game.phase == "pre" else 2)
		)
	}

	var visual: Dictionary = _queries.visual_card(target)

	visual.merge({"text": "Sleep 2", "positive": false})
	_events.append("status", visual)

func _pressure_plate(job: Dictionary) -> void:
	var game := _match.data
	var option: Dictionary = job.option

	if game.players[option.side].board[option.slot] != null:
		return

	if not game.has("itemPlates"):
		game.itemPlates = [
			[null, null, null, null, null, null], [null, null, null, null, null, null]
		]

	game.itemPlates[option.side][option.slot] = {
		"owner": job.owner, "source": job.card.duplicate(true)
	}

	var visual: Dictionary = _queries.visual_card(job.card)

	visual.merge(
		{"text": "Pressure Plate", "positive": false, "slot": option.slot, "owner": option.side},
		true
	)
	_events.append("status", visual)
