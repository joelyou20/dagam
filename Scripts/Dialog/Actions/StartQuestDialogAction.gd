class_name StartQuestDialogAction
extends DialogAction
@export var quest_id := ""
@export var quest_name: QuestData.QuestName

func execute() -> void:
	if not quest_id.is_empty():
		QuestManager.accept_quest_id(quest_id)
	elif quest_name != QuestData.QuestName.UNSET:
		QuestManager.accept_quest(quest_name)
