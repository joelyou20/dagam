extends RefCounted
const DEPENDENCIES := ["match", "lifecycle", "draw"]
var _match: BattleMatchState
var _lifecycle: BattleLifecycle
var _draw: BattleDrawService

func _init(
	match_service: BattleMatchState,
	lifecycle_service: BattleLifecycle,
	draw_service: BattleDrawService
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
