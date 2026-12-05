class_name QuestTask
extends Task

@export var quest_id := ""
@export var quest_name: QuestData.QuestName
@export var quest_state: QuestResource.QuestState

var get_quest_by_id: Callable
var get_quest_by_name: Callable

func validate_task() -> bool:
	var by_id := get_quest_by_id if get_quest_by_id.is_valid() else QuestManager.get_quest_by_id
	var by_name := get_quest_by_name if get_quest_by_name.is_valid() else QuestManager.get_quest

	var quest: QuestResource = (
		by_id.call(quest_id) if not quest_id.is_empty() else by_name.call(quest_name)
	)

	return quest != null and quest.state == quest_state
