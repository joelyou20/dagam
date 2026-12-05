class_name QuestRewardCards
extends QuestReward
## grant() participates in the caller's transaction; apply_reward() owns one.
@export var card: CardResource
@export var amount := 1

func valid_reward() -> bool:
	return card != null and amount > 0 and AlchemyManager.cards.has(card.id)

func apply_reward() -> bool:
	return AlchemyManager.transact(func(): return grant(AlchemyManager)).ok

func grant(manager: Node) -> Dictionary:
	if card == null or amount <= 0 or not manager.cards.has(card.id):
		return {"ok": false, "message": "Card reward is not configured."}

	return {"ok": manager.grant_cards_for_object(card.world_key, amount)}
