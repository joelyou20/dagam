extends RefCounted
const DEPENDENCIES := ["draw"]
var _draw: BattleDrawService

func _init(draw_service: BattleDrawService) -> void:
	_draw = draw_service

func options(_side: int, _card: Dictionary, _effect: CardEffect) -> Array:
	return [{"label": "Resolve"}]

func apply_spell(job: Dictionary, effect: CardEffect) -> void:
	_draw.draw(job.owner, effect.amount)
