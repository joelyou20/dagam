extends RefCounted
var actions: Array[WorldCardAction] = []

func _init() -> void:
	for file in ResourceLoader.list_directory("res://Resources/WorldActions/"):
		if file.ends_with(".tres"):
			actions.append(load("res://Resources/WorldActions/" + file))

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
