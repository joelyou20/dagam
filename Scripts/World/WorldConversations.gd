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

static func request() -> void:
	var state: Dictionary = AlchemyManager.progress.state.flags

	if state.get(AlchemyManager.region.delivery.completion_key, false):
		show("Mara", "That soup was a triumph. Thank you, Collector.")
	elif not state.get(AlchemyManager.region.delivery.accepted_key, false):
		show(
			"Mara",
			(
				"I promised everyone carrot soup. Three carrot cards would save my evening. "
				+ "Could you collect some for the kitchen?"
			),
			[
				{
					"text": "I'll bring them.",
					"action": func(): AlchemyManager.world_action("accept")
				},
				{"text": "Maybe later.", "action": func(): pass}
			]
		)
	else:
		show(
			"Mara",
			"Have you brought the carrots for the kitchen?",
			[
				{"text": "Here are the carrots.", "action": deliver},
				{"text": "I'm still looking for them.", "action": func(): pass}
			]
		)

static func deliver() -> void:
	var result := AlchemyManager.world_action("deliver")

	show("Mara", result.get("message", "Thank you."))

static func rival() -> void:
	show(
		"Rival",
		"Ready to see what your collecting has taught you? I'll lend any cards you're missing.",
		[
			{"text": "Let's play.", "action": func(): HexManager.training.start()},
			{"text": "Not yet.", "action": func(): pass}
		]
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

static func chest() -> void:
	var result := AlchemyManager.world_action("puzzle")

	show("", result.get("message", "The chest is empty."))
