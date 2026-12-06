class_name QuestRewardCards
extends QuestReward
## The caller owns the reward transaction.
@export var card: CardResource
@export var amount := 1

func valid_reward() -> bool:
	return card != null and amount > 0

func grant(add_cards: Callable, _add_xp: Callable, _add_blanks: Callable) -> Dictionary:
	if card == null or amount <= 0 or not add_cards.is_valid():
		return {"ok": false, "message": "Card reward is not configured."}

	return {"ok": add_cards.call(card.world_key, amount)}
