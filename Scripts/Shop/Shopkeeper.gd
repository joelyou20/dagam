class_name Shopkeeper
extends Interactable
const CallbackAction = preload("res://Scripts/Dialog/Actions/CallbackDialogAction.gd")

@export var quest: QuestResource
@export var speaker_name := ""

func _on_interact() -> void:
	if quest == null or QuestManager.completed_quests.has(quest.id):
		ShopManager.open_shop()

		return

	var option := DialogOption.new()

	if QuestManager.active_quests.has(quest.id):
		option.text = "Turn in request"
		var turn_in := CallbackAction.new()

		turn_in.callback = _turn_in
		option.actions.append(turn_in)
	else:
		option.text = "Accept request"
		var accept := StartQuestDialogAction.new()

		accept.quest_id = quest.id
		option.actions.append(accept)

	var browse := DialogOption.new()
	var open_shop := CallbackAction.new()

	browse.text = "Browse shop"
	open_shop.callback = ShopManager.open_shop
	browse.actions.append(open_shop)
	DialogManager.show_prompt(quest.id, [quest.description], [option, browse], speaker_name)

func _turn_in() -> void:
	var line := "Thanks for your help."

	if not QuestManager.complete_quest(quest.id):
		line = "I couldn't take the cards. Check the request and try again."

	DialogManager.show_prompt(quest.id + "_result", [line], [], speaker_name)
