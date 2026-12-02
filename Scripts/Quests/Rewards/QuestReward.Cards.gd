extends QuestReward
## grant() participates in an existing transaction; apply_reward() owns one.
@export var item_id := "carrot-seeds"
@export var amount := 1

func valid_reward() -> bool:
	return amount > 0 and not AlchemyManager.card_for_item(item_id).is_empty()

func apply_reward() -> bool:
	return AlchemyManager.transact(func(): return grant(AlchemyManager)).ok

func grant(manager: Node) -> Dictionary:
	return {"ok": amount > 0 and manager.ledger.grant(item_id, amount, manager)}
