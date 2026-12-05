class_name CardActionManager
extends RefCounted
var actions: Array[WorldCardAction] = []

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
		if not action is WorldCardAction:
			validation_errors.append("Configured actions must extend WorldCardAction.")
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

func resolve(context: WorldCardUseContext) -> WorldCardAction:
	for action in actions:
		if action.applies_to_card(context.card) and action.can_execute(context):
			return action

	return null

func use_card(card_id: String, player: CharacterBody2D, manager: Node = AlchemyManager) -> bool:
	if (
		manager.quantity(card_id) <= 0
		or InteractionHandler.is_blocked()
		or HexManager.is_battle_open()
	):
		return false

	var card: CardResource = manager.catalog.card_resource(card_id)

	var zone_query := ZoneGrid.zone_query()

	if card == null or not is_instance_valid(zone_query.scene):
		return false

	var context := _context(player, card, manager, zone_query)
	var action := resolve(context)

	if action == null:
		return false

	var result: Dictionary = manager.transact(func(): return action.execute(context))

	if result.ok:
		player.get_node("Animation").play_action("carry", 0.18)

	return result.ok

func _context(
	player: CharacterBody2D, card: CardResource, manager: Node, zone_query: ZoneManager
) -> WorldCardUseContext:
	var context := WorldCardUseContext.new()

	context.card = card
	context.scene = zone_query.scene.scene_file_path
	context.sources = manager.world_objects.records.values().filter(
		func(source): return source.scene == context.scene
	)
	context.owned_copies = manager.card_collection.owned_copies(card.id)
	context.stamina = PlayerManager.player.stamina
	context.food_restored = PlayerManager.player.food_restored
	context.max_stamina = PlayerManager.player.max_stamina
	context.food_daily_cap = PlayerManager.player.food_daily_cap
	context.can_place = func(point, size, ignore = ""):
		return zone_query.can_place_from(player.global_position, point, size, ignore)
	context.footprint = func(object):
		return ZoneManager.get_placed_object_size_in_cells(object, zone_query.cards_by_world_key)
	context.eat = manager.consume_food.bind(card)
	context.materialize = manager.materialize_card
	var direction: Vector2 = player.get_node("Movement").facing_direction
	var ahead := ZoneGrid.snap(player.global_position + direction * ZoneGrid.CELL_SIZE)

	if zone_query.is_ground_walkable_at(ahead):
		context.point = ahead

	return context
