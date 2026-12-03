extends QuestObjective
@export var flag_key := ""

func is_complete() -> bool:
	return FlagManager.is_flag_set(flag_key)
