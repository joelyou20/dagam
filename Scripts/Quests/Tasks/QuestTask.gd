class_name QuestTask
extends Task

@export var quest_id := ""
@export var quest_name: QuestData.QuestName
@export var quest_state: QuestResource.QuestState

var quest_manager: QuestManager

func validate_task() -> bool:
	if quest_manager == null:
		quest_manager = QuestManager

	var quest = (
		quest_manager.get_quest_by_id(quest_id)
		if not quest_id.is_empty()
		else quest_manager.get_quest(quest_name)
	)

	return quest != null and quest.state == quest_state
