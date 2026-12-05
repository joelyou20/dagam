class_name CardData
extends RefCounted
## Dictionary conversion is confined to battle/tool/save boundaries.

static func rules(card: CardResource) -> Dictionary:
	var result := {
		"id": card.id,
		"name": card.name,
		"number": card.number,
		"rarity": card.rarity,
		"card_type": card.card_type,
		"subtype": " · ".join(card.unit_types) if card.card_type == "Unit" else card.card_type,
		"rules": card.rules_text,
		"item_id": card.world_key,
		"unit_types": card.unit_types.duplicate(),
		"keywords": keywords(card),
		"effects": card.effects.map(func(effect): return effect.snapshot()),
		"set": card.set_id,
		"set_name": card.set_name
	}

	if card.card_type == "Unit":
		result.attack = card.attack
		result.hp = card.health

	return result

static func world(card: CardResource) -> Dictionary:
	var result := {
		"id": card.world_key,
		"name": card.name,
		"card_id": card.id,
		"sprite": card.sprite_index,
		"height": card.height,
		"size_in_cells": [card.size_in_cells.x, card.size_in_cells.y],
		"types": card.world_types.duplicate(),
		"flavour_text": card.description
	}

	if card.solid:
		result.solid = true

	if card.ground_sprite:
		result.ground_sprite = true

	if not card.blocks_placement:
		result.blocks_placement = false

	if card.collision_size != Vector2.ZERO:
		result.collision_size = [card.collision_size.x, card.collision_size.y]

	if card.interaction_priority != 3:
		result.interaction_priority = card.interaction_priority

	if not is_equal_approx(card.interaction_bias, 0.1):
		result.interaction_bias = card.interaction_bias

	if card.stamina_restore > 0:
		result.stamina_restore = card.stamina_restore

	return result

static func keywords(card: CardResource) -> Array:
	var result := []

	for effect in card.effects:
		var key := effect.keyword_id()

		if not key.is_empty():
			result.append({"id": key, "value": effect.amount})

	return result
