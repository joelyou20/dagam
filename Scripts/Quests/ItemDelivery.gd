class_name ItemDelivery
extends Resource
const CardReward = preload("res://Scripts/Quests/Rewards/QuestReward.Cards.gd")
@export var quest: QuestResource
@export var card: CardResource
@export var amount := 1
@export var completion_key := ""
@export var accepted_key := ""
@export var reward: CardReward
@export var success_message := "Delivery complete."

func complete(manager: Node, progress: Node) -> Dictionary:
	if progress.is_flag_set(completion_key) or not progress.is_flag_set(accepted_key):
		return {"ok": false, "message": "There is no delivery waiting."}

	if card == null or not manager.spend_cards(card.id, amount):
		return {
			"ok": false,
			"message": "Bring %d %s cards." % [amount, card.name if card != null else "requested"]
		}

	progress.set_flag(completion_key)

	if reward != null:
		var granted: Dictionary = reward.grant(manager)

		if not granted.ok:
			return granted

	return {"ok": true, "message": success_message}
