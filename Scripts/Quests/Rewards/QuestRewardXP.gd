class_name QuestRewardXP
extends QuestReward

@export var amount: int

func valid_reward() -> bool:
	return amount >= 0

func grant(_add_cards: Callable, add_xp: Callable, _add_blanks: Callable) -> Dictionary:
	if not valid_reward() or not add_xp.is_valid():
		return {"ok": false, "message": "Invalid experience reward."}

	add_xp.call(amount)

	return {"ok": true}
