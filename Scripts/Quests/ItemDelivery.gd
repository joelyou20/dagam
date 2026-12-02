extends Resource
const CardReward = preload("res://Scripts/Quests/Rewards/QuestReward.Cards.gd")
@export var item_id := ""
@export var amount := 1
@export var completion_key := ""
@export var accepted_key := ""
@export var reward: CardReward
@export var success_message := "Delivery complete."

func complete(manager: Node, progress: Dictionary) -> Dictionary:
	if progress.get(completion_key, false) or not progress.get(accepted_key, false):
		return {"ok": false, "message": "There is no delivery waiting."}

	var card: Dictionary = manager.card_for_item(item_id)

	if card.is_empty() or not manager.ledger.spend(card.id, manager, amount):
		return {"ok": false, "message": "Bring %d %s cards." % [amount, item_id]}

	progress[completion_key] = true

	if reward != null:
		var granted: Dictionary = reward.grant(manager)

		if not granted.ok:
			return granted

	return {"ok": true, "message": success_message}
