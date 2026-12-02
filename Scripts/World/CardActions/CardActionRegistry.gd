extends RefCounted
var actions: Array[WorldCardAction] = []

var validation_errors: Array[String] = []

func _init(definitions: Array = []) -> void:
	if definitions.is_empty():
		var files := ResourceLoader.list_directory("res://Resources/WorldActions/")

		files.sort()

		for file in files:
			if file.ends_with(".tres"):
				definitions.append(load("res://Resources/WorldActions/" + file))

	var ids := {}

	for definition in definitions:
		if not definition is WorldCardAction:
			validation_errors.append("World action definitions must extend WorldCardAction.")
		elif definition.action_id.is_empty() or ids.has(definition.action_id):
			validation_errors.append("World actions require unique nonempty IDs.")
		else:
			ids[definition.action_id] = true
			actions.append(definition)

	if not validation_errors.is_empty():
		actions.clear()
		push_error("Invalid world action registry: " + "; ".join(validation_errors))

	actions.sort_custom(
		func(a, b):
			return (
				a.priority > b.priority if a.priority != b.priority else a.action_id < b.action_id
			)
	)

func resolve(context: RefCounted) -> WorldCardAction:
	for action in actions:
		if action.supports(context.item_id, context.manager) and action.available(context):
			return action

	return null

func use_card(card_id: String, player: CharacterBody3D, manager: Node = AlchemyManager) -> bool:
	if (
		manager.quantity(card_id) <= 0
		or InteractionHandler.is_blocked()
		or HexManager.is_battle_open()
		or not player.is_on_floor()
	):
		return false

	var context = load("res://Scripts/World/CardActions/ActionContext.gd").facing(
		player, manager.cards[card_id], manager
	)
	var action := resolve(context)

	if action == null:
		return false

	var result: Dictionary = manager.transact(func(): return action.perform(context))

	if result.ok:
		player.get_node("Animation").play_action("carry", 0.18)

	return true
