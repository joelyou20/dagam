extends QuestObjective

func is_complete() -> bool:
	return AlchemyManager.progress.state.request_done
