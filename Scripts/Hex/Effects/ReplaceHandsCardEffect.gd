extends RefCounted
const DEPENDENCIES := ["match", "lifecycle", "draw"]
var _match: HexBattleMatchState
var _lifecycle: HexBattleLifecycle
var _draw: HexBattleDrawService

func _init(
	match_service: HexBattleMatchState,
	lifecycle_service: HexBattleLifecycle,
	draw_service: HexBattleDrawService
) -> void:
	_match = match_service
	_lifecycle = lifecycle_service
	_draw = draw_service

func options(_side: int, _card: Dictionary, _effect: CardEffect) -> Array:
	return [{"label": "Resolve"}]

func apply_spell(_job: Dictionary, effect: CardEffect) -> void:
	for player in _match.data.players:
		for card in player.hand:
			_lifecycle.discard(card)

		player.hand = []

	_draw.draw(0, effect.amount)
	_draw.draw(1, effect.amount)
