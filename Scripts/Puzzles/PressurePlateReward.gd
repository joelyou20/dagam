extends Resource
const CounterReward = preload("res://Scripts/Quests/Rewards/QuestReward.Counter.gd")
@export var position := Vector3.ZERO
@export var plate_item := "pressure-plate"
@export var weight_item := "rock"
@export var completion_key := "puzzle_done"
@export var reward: CounterReward
@export_multiline var success_message := "The puzzle is complete."
@export_multiline var failure_message := "The pressure plate needs a weight."

func claim(manager: Node, progress: Dictionary) -> Dictionary:
	if (
		progress.get(completion_key, false)
		or not manager.ledger.item_at(plate_item, position)
		or not manager.ledger.item_at(weight_item, position)
	):
		return {"ok": false, "message": failure_message}

	progress[completion_key] = true

	if reward != null:
		reward.apply_to(progress)

	return {"ok": true, "message": success_message}
