class_name CardActionManager
extends RefCounted
var actions: Array[CardAction] = []

var validation_errors: Array[String] = []

func _init(configured_actions: Array = []) -> void:
	if configured_actions.is_empty():
		var files := ResourceLoader.list_directory("res://Resources/WorldActions/")

		files.sort()

		for file in files:
			if file.ends_with(".tres"):
				configured_actions.append(load("res://Resources/WorldActions/" + file))

	var ids := {}

	for action in configured_actions:
		if not action is CardAction:
			validation_errors.append("Configured actions must extend CardAction.")
		elif action.action_id.is_empty() or ids.has(action.action_id):
			validation_errors.append("World actions require unique nonempty IDs.")
		else:
			ids[action.action_id] = true
			actions.append(action)

	if not validation_errors.is_empty():
		actions.clear()
		push_error("Invalid card actions: " + "; ".join(validation_errors))

	actions.sort_custom(
		func(a, b):
			return (
				a.priority > b.priority if a.priority != b.priority else a.action_id < b.action_id
			)
	)

func resolve(context: CardActionContext) -> CardAction:
	for action in actions:
		if action.applies_to_card(context.card) and action.can_execute(context):
			return action

	return null

func use_card(card_id: String, player: CharacterBody2D) -> bool:
	if (
		AlchemyManager.quantity(card_id) <= 0
		or InteractionHandler.is_blocked()
		or HexManager.is_battle_open()
	):
		return false

	var card: CardResource = AlchemyManager.catalog.card_resource(card_id)

	var zone_manager := ZoneGrid.zone_manager()

	if card == null or zone_manager.scene_path.is_empty():
		return false

	var context := _context(player, card, zone_manager)
	var action := resolve(context)

	if action == null:
		return false

	var result: Dictionary = AlchemyManager.apply_and_save(func(): return action.execute(context))

	if result.ok:
		player.get_node("Animation").play_action("carry", 0.18)

	return result.ok

func _context(
	player: CharacterBody2D, card: CardResource, zone_manager: ZoneManager
) -> CardActionContext:
	var context := CardActionContext.new()

	context.card = card
	context.scene = zone_manager.scene_path

	for source in zone_manager.get_zone_object_records():
		context.sources.append(
			{
				"item": source.item,
				"state": source.state,
				"position": source.position.duplicate(),
				"size_in_cells": zone_manager.object_size_in_cells(source)
			}
		)

	context.owned_copies = AlchemyManager.card_collection.owned_copies(card.id)
	context.stamina = PlayerManager.player.stamina
	context.food_restored = PlayerManager.player.food_restored
	context.max_stamina = PlayerManager.player.max_stamina
	context.food_daily_cap = PlayerManager.player.food_daily_cap
	context.can_place = func(point, size, ignore = ""):
		return zone_manager.can_place_from(player.global_position, point, size, ignore)
	context.eat = PlayerManager.consume_food_during_card_action.bind(card)
	context.materialize = AlchemyManager.materialize_card
	var direction: Vector2 = player.get_node("Movement").facing_direction
	var ahead := ZoneGrid.snap(player.global_position + direction * ZoneGrid.CELL_SIZE)

	if zone_manager.is_ground_walkable_at(ahead):
		context.point = ahead

	return context
