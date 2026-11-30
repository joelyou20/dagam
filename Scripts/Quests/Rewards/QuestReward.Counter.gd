extends QuestReward
## Counter rewards participate in the enclosing Alchemy transaction.
@export var counter := "seeds"
@export var amount := 1

func apply_reward() -> void:
	apply_to(AlchemyManager.homestead.state)

func apply_to(progress: Dictionary) -> void:
	progress[counter] = progress.get(counter, 0) + amount
