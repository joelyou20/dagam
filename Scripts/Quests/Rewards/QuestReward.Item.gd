class_name QuestRewardItem
extends QuestReward

@export var item: ItemResource
@export var quantity: int = 1

func valid_reward() -> bool:
	return item != null and quantity > 0 and AlchemyManager.cards.has(item.collection_card_id)

func apply_reward() -> bool:
	return AlchemyManager.transact(func(): return grant(AlchemyManager), false).ok

func grant(manager: Node) -> Dictionary:
	if not valid_reward():
		return {"ok": false, "message": "Item reward has no card mapping."}

	return {
		"ok":
		manager.ledger.grant(manager.cards[item.collection_card_id].item_id, quantity, manager)
	}
