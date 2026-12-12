class_name DistinctInscriptionsTask
extends Task

@export_range(1, 100, 1, "or_greater") var required_types := 3

func validate_task() -> bool:
	return CardManager.inscribed_item_types.size() >= required_types

func display_description() -> String:
	var count := mini(CardManager.inscribed_item_types.size(), required_types)

	return "%s (%d/%d)" % [description, count, required_types]
