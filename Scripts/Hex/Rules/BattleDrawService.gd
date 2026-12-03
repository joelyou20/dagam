class_name HexBattleDrawService
extends RefCounted
## Drawing owns zone movement. Card packs subscribe to the resulting domain event.
var _match: HexBattleMatchState
var _events: HexBattleEvents
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState, events: HexBattleEvents, resolution: HexBattleResolution
) -> void:
	_match = match_state
	_events = events
	_resolution = resolution

func draw(side: int, amount := 1) -> Array:
	var game := _match.data
	var player: Dictionary = game.players[side]
	var drawn := []

	for index in range(maxi(0, amount)):
		if player.deck.is_empty():
			break

		var card: Dictionary = player.deck.pop_front()

		if game.get("drawCountTurn", -1) != game.turn:
			game.drawCountTurn = game.turn
			game.drawCounts = [0, 0]

		game.drawCounts[side] += 1
		player.hand.append(card)
		drawn.append(card)
		_events.append("draw", {"player": side, "uid": card.uid, "id": card.id})

	_resolution.notify("drawn", {"owner": side, "cards": drawn, "amount": amount})

	return drawn
