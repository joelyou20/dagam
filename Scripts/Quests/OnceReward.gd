extends Resource
const CardReward = preload("res://Scripts/Quests/Rewards/QuestReward.Cards.gd")
@export var completion_key := ""
@export var reward: CardReward
@export_multiline var message := ""

func claim(progress: Dictionary, eligible := true, manager: Node = AlchemyManager) -> Dictionary:
	if not eligible or progress.get(completion_key, false):
		return {"ok": true}

	progress[completion_key] = true

	if reward != null:
		reward.grant(manager)

	return {"ok": true, "message": message}
