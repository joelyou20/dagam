extends Node
const Query = preload("res://Scripts/World/SceneWorldQuery.gd")
const History = preload("res://Scripts/World/WorldHistory.gd")
const Puzzle = preload("res://Scripts/Puzzles/PressurePlateReward.gd")
var checks := 0

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)

func run() -> void:
	var manager = get_tree().root.get_node("AlchemyManager")

	manager.save_path = "user://world-architecture.json"
	manager.load_collection({}, false)
	var first = load("res://Tests/World/Fixtures/AuthoredLowlands.tscn").instantiate()
	var second = load("res://Tests/World/Fixtures/AuthoredHighlands.tscn").instantiate()

	get_tree().root.add_child(first)
	get_tree().root.add_child(second)
	await get_tree().process_frame
	var a: AlchemyItem = first.get_node("Objects").get_child(0)
	var b: AlchemyItem = second.get_node("Objects").get_child(0)

	check(a.instance_id != b.instance_id, "Authored scenes namespace identical placement IDs")
	check(
		(
			first.has_node("TreeKeeps")
			and first.has_node("RockKeeps")
			and first.has_node("SupplyCrate")
		),
		"Runtime preserves authored scenery names"
	)
	manager.world_changed.emit()
	await get_tree().process_frame
	check(
		first.get_node("Objects").get_child(0) == a,
		"Unchanged actor identity survives committed world reconciliation"
	)
	var query := Query.new(first, manager.ledger.objects, manager.items)

	check(
		query.objects().all(func(object): return object.scene == first.scene_file_path),
		"Occupancy query reads only its scene"
	)
	var point := Vector2(16, 16)
	var puzzle := Puzzle.new()

	manager.ledger.objects["other/plate"] = {
		"id": "other/plate",
		"item": "pressure-plate",
		"state": "physical",
		"scene": second.scene_file_path,
		"position": [point.x, point.y]
	}
	manager.ledger.objects["other/weight"] = {
		"id": "other/weight",
		"item": "rock",
		"state": "physical",
		"scene": second.scene_file_path,
		"position": [point.x, point.y],
		"placed": true
	}
	check(
		not puzzle.pressed(manager, first.scene_file_path),
		"Another scene's weight cannot satisfy this puzzle"
	)
	check(
		puzzle.pressed(manager, second.scene_file_path),
		"Puzzle accepts a pressed plate in its own scene"
	)
	check(first.contains_point(Vector2(16, 16)), "Painted terrain owns level bounds")
	check(not first.contains_point(Vector2(-16, -16)), "Empty space outside the map is unsupported")
	_check_history()
	first.queue_free()
	second.queue_free()
	await get_tree().process_frame
	print("World architecture checks passed: ", checks)
	get_tree().quit()

func _check_history() -> void:
	var objects := {
		"old": {"state": "spent", "generation_day": 1},
		"owned": {"state": "card", "generation_day": 1},
		"studied": {"state": "spent", "generation_day": 1, "studied": true},
		"permanent-study": {"state": "physical", "generation_day": 0, "studied": true},
		"placed": {"state": "spent", "generation_day": 1, "placed": true},
		"permanent": {"state": "spent"}
	}
	var rolls := {"source/day-1": 0.5, "source/day-2": 0.1}

	History.compact(objects, rolls, 2)
	check(
		not objects.has("old") and objects.size() == 4,
		"Compaction preserves ownership, placed objects and permanent study history"
	)
	check(
		rolls.size() == 1 and rolls.has("source/day-2"),
		"Compaction retires previous-day wildlife rolls"
	)
