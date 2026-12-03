class_name HexBattleTurnEffects
extends RefCounted
## Generic turn effects; content handlers subscribe to card/phase events.
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _damage: HexBattleDamageService
var _lifecycle: HexBattleLifecycle
var _events: HexBattleEvents
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	queries: HexBattleQueries,
	status: HexBattleStatusService,
	damage_service: HexBattleDamageService,
	lifecycle: HexBattleLifecycle,
	events: HexBattleEvents,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_queries = queries
	_status = status
	_damage = damage_service
	_lifecycle = lifecycle
	_events = events
	_resolution = resolution

func install() -> bool:
	return (
		_resolution.register_task("start", self, "_start", {"owner": "side", "uid": "string"})
		and _resolution.register_task("fieldStart", self, "_field_start", {"owner": "side"})
		and _resolution.register_task("endTurn", self, "_end")
		and _resolution.register_task("bottomOne", self, "_bottom", {"owner": "side"})
	)

func _start(job: Dictionary) -> void:
	var card = _queries.unit(job.uid)

	if card == null:
		card = _queries.artifact(job.uid)

	if card == null:
		return

	var player: Dictionary = _match.data.players[card.owner]

	if card.get("burn") != null and card.burn.due <= player.turns:
		card.burn = null
		_damage.damage([{"target": card.uid, "amount": 2, "source": null}])

		if _queries.unit(card.uid) == null or _match.data.winner != null:
			return

	_resolution.notify("card_start", {"card": card})

func _field_start(job: Dictionary) -> void:
	_resolution.notify("field_start", job)

func _end(job: Dictionary) -> void:
	var game := _match.data

	_resolution.notify("before_end_turn", job)
	_events.log_message("End of turn.")

	for card in _queries.units(game.active):
		var restore := _queries.keyword(card, "restore")

		if restore > 0:
			_status.heal(card, restore)

	for card in _queries.units():
		if card.get("tempShieldUntil", -1) == game.turn:
			card.shield = maxi(0, int(card.shield) - int(card.get("tempShield", 0)))
			card.erase("tempShield")
			card.erase("tempShieldUntil")

		if card.get("sacrificeAtEnd", INF) <= game.turn:
			card.hp = 0

	_lifecycle.trigger_deaths(_lifecycle.deaths())

	if game.winner != null:
		return

	_resolution.notify("end_turn", job)

	for card in _queries.units(game.active):
		var regeneration := _queries.keyword(card, "regeneration")

		if regeneration > 0:
			_status.heal(card, regeneration)

	_resolution.enqueue({"kind": "finishTurn", "owner": game.active})

func _bottom(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]

	if not player.deck.is_empty():
		player.deck.append(player.deck.pop_front())
