extends QuestObjective

func is_complete() -> bool:
	return AlchemyManager.progress.state.flags.get(
		AlchemyManager.region.delivery.completion_key, false
	)
