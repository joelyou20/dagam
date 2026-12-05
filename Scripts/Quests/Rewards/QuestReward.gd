class_name QuestReward
extends Resource

func valid_reward() -> bool:
	return false

func grant(_add_cards: Callable, _add_xp: Callable) -> Dictionary:
	return {"ok": false, "message": "Reward has no implementation."}
