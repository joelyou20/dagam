extends QuestReward
## Card grants participate in the enclosing Alchemy transaction.
@export var item_id := "carrot-seeds"
@export var amount := 1

func apply_reward() -> void:
	AlchemyManager.transact(func(): return grant(AlchemyManager))

func grant(manager: Node) -> Dictionary:
	return {"ok": manager.ledger.grant(item_id, amount, manager)}
