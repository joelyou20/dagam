extends RefCounted
const DEPENDENCIES := ["match", "queries", "damage", "resolution", "events"]
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _damage: HexBattleDamageService
var _resolution: HexBattleResolution
var _events: HexBattleEvents

func _init(
	match_service: HexBattleMatchState,
	queries_service: HexBattleQueries,
	damage_service: HexBattleDamageService,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents
) -> void:
	_match = match_service
	_queries = queries_service
	_damage = damage_service
	_resolution = resolution_service
	_events = events_service

func install() -> bool:
	return _resolution.register_trigger("refresh", "slot-damage", 30, self, "_plates")

func options(side: int, _card: Dictionary, _effect: CardEffect) -> Array:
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

func apply_spell(job: Dictionary, effect: CardEffect) -> void:
	var game := _match.data
	var option: Dictionary = job.option

	if game.players[option.side].board[option.slot] != null:
		return

	if not game.has("itemPlates"):
		game.itemPlates = [
			[null, null, null, null, null, null], [null, null, null, null, null, null]
		]

	game.itemPlates[option.side][option.slot] = {
		"owner": job.owner, "source": job.card.duplicate(true), "amount": effect.amount
	}

	var visual: Dictionary = _queries.visual_card(job.card)

	visual.merge(
		{"text": "Pressure Plate", "positive": false, "slot": option.slot, "owner": option.side},
		true
	)
	_events.append("status", visual)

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
			hits.append(
				{
					"target": card.uid,
					"amount": plate.get("amount", 10),
					"source": plate.source,
					"special": true
				}
			)

	game.itemPositions = positions

	if not hits.is_empty():
		game.itemResolvingPlate = true
		_damage.damage(hits)
		game.erase("itemResolvingPlate")
