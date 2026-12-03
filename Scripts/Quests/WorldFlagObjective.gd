extends QuestObjective
@export var flag_key := ""

func is_complete() -> bool:
	return AlchemyManager.progress.state.flags.get(flag_key, false)
