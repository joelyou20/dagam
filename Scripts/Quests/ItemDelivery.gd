extends Resource
const CounterReward = preload("res://Scripts/Quests/Rewards/QuestReward.Counter.gd")
@export var item_id := ""
@export var amount := 1
@export var completion_key := ""
@export var accepted_key := ""
@export var reward: CounterReward
@export var success_message := "Delivery complete."

func complete(manager: Node, progress: Dictionary) -> Dictionary:
	if progress.get(completion_key, false) or not progress.get(accepted_key, false):
		return {"ok": false, "message": "There is no delivery waiting."}

	var objects: Array = manager.ledger.bag(item_id)

	if objects.size() < amount:
		return {"ok": false, "message": "Bring %d physical %s." % [amount, item_id]}

	for object in objects.slice(0, amount):
		object.state = "spent"

	progress[completion_key] = true

	if reward != null:
		reward.apply_to(progress)

	return {"ok": true, "message": success_message}
