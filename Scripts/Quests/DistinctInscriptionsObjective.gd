class_name DistinctInscriptionsObjective
extends QuestObjective

@export_range(1, 100, 1, "or_greater") var required_types := 3

func is_complete() -> bool:
	return AlchemyManager.inscribed_item_types.size() >= required_types

func display_description() -> String:
	var count := mini(AlchemyManager.inscribed_item_types.size(), required_types)

	return "%s (%d/%d)" % [description, count, required_types]
