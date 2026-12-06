class_name CardActionManager
extends RefCounted

func resolve(context: CardActionContext) -> CardAction:
	if context.card == null:
		return null

	for action in context.card.card_actions:
		if action != null and action.can_execute(context):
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

	if card == null or card.card_actions.is_empty():
		return false

	var zone_manager := ZoneGrid.zone_manager()

	if zone_manager.scene_path.is_empty():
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
				"id": source.id,
				"cuttable": source.get("cuttable", false),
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
	context.evoke = AlchemyManager.evoke_card
	context.cut = _cut_and_spend
	var direction: Vector2 = player.get_node("Movement").facing_direction
	var ahead := ZoneGrid.snap(player.global_position + direction * ZoneGrid.CELL_SIZE)

	if zone_manager.is_ground_walkable_at(ahead):
		context.point = ahead

	return context


## The action runner commits or rolls back both changes together.

func _cut_and_spend(card_id: String, target_id: String, scene: String) -> Dictionary:
	if not AlchemyManager.world_objects.cut(target_id, scene):
		return {"ok": false}

	return {"ok": AlchemyManager.spend_cards(card_id), "object": target_id}
