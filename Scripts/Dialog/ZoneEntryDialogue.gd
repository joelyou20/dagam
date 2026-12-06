extends Node
## Opens a scene-authored introduction once per playthrough.

@export var dialog: DialogResource
@export var starts_quest: QuestResource

func _ready() -> void:
	_offer_dialogue.call_deferred()

func _offer_dialogue() -> void:
	while SceneManager.is_loading:
		await SceneManager.transition_finished

	while _is_current_zone() and InteractionHandler.is_blocked():
		await get_tree().process_frame

	if not _is_current_zone() or dialog == null or starts_quest == null:
		return

	var quest := QuestManager.get_quest_by_id(starts_quest.id)

	if quest != null and quest.state == QuestResource.QuestState.OPEN:
		DialogManager.show_resource(dialog)

func _is_current_zone() -> bool:
	return (
		is_inside_tree()
		and get_parent() == SceneManager.current_scene
		and is_instance_valid(PlayerManager.get_player_node())
	)
