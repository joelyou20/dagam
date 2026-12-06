class_name CardValidation
extends RefCounted

static func errors_for(card: CardResource) -> Array[String]:
	var errors: Array[String] = []

	if card == null:
		return ["Missing card Resource"]

	if card.id.is_empty() or card.name.is_empty() or card.world_key.is_empty():
		errors.append("Card requires an ID, name and world key")

	if not card.card_type in ["Unit", "Spell", "Trinket", "Gear", "Battlefield"]:
		errors.append("Unsupported card type: " + card.card_type)

	if not card.rarity in ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]:
		errors.append("Unsupported rarity: " + card.rarity)

	if card.attack < 0 or (card.card_type == "Unit" and card.health < 1):
		errors.append("Invalid printed stats")

	if card.icon == null or card.visual == null or card.visual.atlas == null:
		errors.append("Card requires an icon and world sprite")
	elif not Rect2(Vector2.ZERO, card.visual.atlas.get_size()).encloses(card.visual.region):
		errors.append("World sprite region lies outside its atlas")

	if (
		not is_finite(card.height)
		or card.height <= 0
		or card.size_in_cells.x < 1
		or card.size_in_cells.y < 1
	):
		errors.append("Invalid world height or size_in_cells")

	if (
		not card.collision_size.is_finite()
		or card.collision_size.x < 0
		or card.collision_size.y < 0
	):
		errors.append("Invalid collision size")

	if (
		card.stamina_restore < 0
		or card.interaction_priority < 0
		or not is_finite(card.interaction_bias)
	):
		errors.append("Invalid interaction or food values")

	for effect in card.effects:
		if effect == null or not CardEffect.valid_data(effect.snapshot()):
			errors.append("Invalid card effect Resource")

	for action in card.card_actions:
		if action == null:
			errors.append("Missing world action Resource on " + card.id)

	return errors
