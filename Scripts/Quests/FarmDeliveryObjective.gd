extends QuestObjective

func is_complete() -> bool:
	return AlchemyManager.homestead.state.request_done
