extends Resource
const CounterReward = preload("res://Scripts/Quests/Rewards/QuestReward.Counter.gd")
@export var completion_key := ""
@export var reward: CounterReward
@export_multiline var message := ""

func claim(progress: Dictionary, eligible := true) -> Dictionary:
	if not eligible or progress.get(completion_key, false):
		return {"ok": true}

	progress[completion_key] = true

	if reward != null:
		reward.apply_to(progress)

	return {"ok": true, "message": message}
