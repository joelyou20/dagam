class_name QuestReward
extends Resource

func apply_reward() -> bool:
	return false

func valid_reward() -> bool:
	return false

func grant(_manager: Node) -> Dictionary:
	return {"ok": false, "message": "Reward has no implementation."}
