extends Resource
const CardReward = preload("res://Scripts/Quests/Rewards/QuestReward.Cards.gd")
@export var position := Vector3.ZERO
@export var plate_item := "pressure-plate"
@export var completion_key := "puzzle_done"
@export var reward: CardReward
@export_multiline var success_message := "The puzzle is complete."
@export_multiline var claimed_message := "There is nothing more to collect."
@export_multiline var failure_message := "The pressure plate needs a weight."

func claim(manager: Node, progress: Dictionary) -> Dictionary:
	if progress.get(completion_key, false):
		return {"ok": false, "message": claimed_message}

	if not pressed(manager):
		return {"ok": false, "message": failure_message}

	progress[completion_key] = true

	if reward != null:
		var granted: Dictionary = reward.grant(manager)

		if not granted.ok:
			return granted

	return {"ok": true, "message": success_message}

func pressed(manager: Node, scene_path := "") -> bool:
	if scene_path.is_empty():
		var scene = SceneManager.current_scene

		if not is_instance_valid(scene):
			return false

		scene_path = scene.scene_file_path

	for plate in manager.ledger.objects.values():
		if (
			plate.scene != scene_path
			or plate.state != "physical"
			or plate.item != plate_item
			or plate.position.size() != 3
			or WorldGrid.position_of(plate.position).distance_to(position) > WorldGrid.CELL_SIZE
		):
			continue

		for object in manager.ledger.objects.values():
			if (
				object.id == plate.id
				or object.state != "physical"
				or not object.get("placed", false)
				or object.scene != plate.scene
				or object.position.size() != 3
			):
				continue

			if WorldGrid.overlap(
				WorldGrid.position_of(plate.position),
				WorldGrid.footprint(plate.item),
				WorldGrid.position_of(object.position),
				WorldGrid.footprint(object.item)
			):
				return true

	return false
