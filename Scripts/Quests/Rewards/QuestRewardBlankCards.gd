class_name QuestRewardBlankCards
extends QuestReward

@export var card: BlankCardResource
@export var amount := 1

func valid_reward() -> bool:
	return card in BlankCardInventory.types() and amount > 0

func grant(_add_cards: Callable, _add_xp: Callable, add_blanks: Callable) -> Dictionary:
	if not valid_reward() or not add_blanks.is_valid():
		return {"ok": false, "message": "Blank card reward is not configured."}

	return {"ok": add_blanks.call(card, amount)}
