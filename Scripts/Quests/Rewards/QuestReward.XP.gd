class_name QuestRewardXP
extends QuestReward

@export var amount: int

func valid_reward() -> bool:
	return amount >= 0

func apply_reward() -> bool:
	return AlchemyManager.transact(func(): return grant(AlchemyManager), false).ok

func grant(_manager: Node) -> Dictionary:
	if not valid_reward():
		return {"ok": false, "message": "Invalid reward definition."}

	PlayerManager.add_xp(amount)

	return {"ok": true}
