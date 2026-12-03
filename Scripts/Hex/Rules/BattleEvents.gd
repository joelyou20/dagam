class_name HexBattleEvents
extends RefCounted
## Serializable presentation events; no scene tree, timers or animation decisions.
var _match: HexBattleMatchState

func _init(match_state: HexBattleMatchState) -> void:
	_match = match_state

func append(kind: String, details: Dictionary = {}) -> Dictionary:
	var game := _match.data

	game.fxSerial += 1

	var event := {"serial": game.fxSerial, "kind": kind}

	if game.has("fxBatch"):
		event.batch = game.fxBatch

	event.merge(details, true)
	game.fx.append(event)

	if game.fx.size() > 100:
		game.fx = game.fx.slice(-100)

	return event

func log_message(message: String) -> void:
	_match.data.log.append(message)

	if _match.data.log.size() > 80:
		_match.data.log = _match.data.log.slice(-80)

func begin_batch() -> bool:
	var game := _match.data

	if game.has("fxBatch"):
		return false

	game.fxBatchSerial = int(game.get("fxBatchSerial", 0)) + 1
	game.fxBatch = game.fxBatchSerial

	return true

func end_batch(owns_batch: bool) -> void:
	if owns_batch:
		_match.data.erase("fxBatch")

func acknowledge() -> void:
	_match.data.fxAck = _match.data.fxSerial
	_match.data.fx = []

func owner_label(side: int) -> String:
	return "You" if side == 0 else "The bot"
