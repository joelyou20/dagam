extends RefCounted
const CallbackAction = preload("res://Scripts/Dialog/Actions/CallbackDialogAction.gd")

static func show(speaker: String, text: String, choices: Array = []) -> void:
	DialogManager.ensure_dialog_ui()
	var options: Array[DialogOption] = []

	for choice in choices:
		var option := DialogOption.new()
		var action := CallbackAction.new()

		option.text = choice.text
		action.callback = choice.action
		option.actions.append(action)
		options.append(option)

	DialogManager.dialog_ui.show_dialog("world-conversation", [text], speaker, options)

static func show_text(passage: WorldText) -> void:
	if passage == null or passage.lines.is_empty():
		return

	DialogManager.ensure_dialog_ui()
	DialogManager.dialog_ui.show_dialog(
		passage.resource_path,
		passage.lines,
		passage.speaker,
		[],
		passage.portraits,
		passage.line_expressions
	)

static func sleep() -> void:
	show(
		"",
		"Rest until tomorrow?",
		[
			{"text": "Sleep.", "action": func(): AlchemyManager.world_action("sleep")},
			{"text": "Stay up.", "action": func(): pass}
		]
	)
