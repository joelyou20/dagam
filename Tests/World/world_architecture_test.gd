extends Node
const ObjectState = preload("res://Scripts/World/WorldObjectState.gd")
var checks := 0

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)

func run() -> void:
	var manager = get_tree().root.get_node("CardManager")

	manager.save_path = "user://world-architecture.json"
	manager.load_collection({}, false)
	var first = load("res://Tests/World/Fixtures/AuthoredLowlands.tscn").instantiate()
	var second = load("res://Tests/World/Fixtures/AuthoredHighlands.tscn").instantiate()

	var a: InscribableItem = first.get_node("Objects").get_child(0)
	var b: InscribableItem = second.get_node("Objects").get_child(0)
	var player_data := PlayerManager.player

	PlayerManager.player = null
	get_tree().root.add_child(first)
	await get_tree().process_frame
	check(a.instance_id.is_empty(), "An early zone waits for the player resource")
	PlayerManager.player = player_data
	PlayerManager.ready.emit()
	get_tree().root.add_child(second)
	await get_tree().process_frame
	check(
		not a.instance_id.is_empty() and manager.world_objects.records.has(a.instance_id),
		"An early zone registers its sources when the player resource is ready"
	)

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
	var placement: ZoneManager = first.zone_manager()

	check(
		placement.get_zone_object_records().all(
			func(object): return object.scene == first.scene_file_path
		),
		"Occupancy query reads only its scene"
	)
	check(first.contains_point(Vector2(16, 16)), "Painted terrain owns zone bounds")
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
		"inscribed": {"state": "spent", "generation_day": 1, "inscribed": true},
		"permanent-study": {"state": "physical", "generation_day": 0, "inscribed": true},
		"placed": {"state": "spent", "generation_day": 1, "placed": true},
		"permanent": {"state": "spent"}
	}
	var rolls := {"source/day-1": 0.5, "source/day-2": 0.1}

	var object_state := ObjectState.new()

	object_state.records = objects
	object_state.discard_expired_records(2)
	WorldSpriteSpawner.discard_expired_rolls(rolls, 2)
	check(
		not objects.has("old") and objects.size() == 4,
		"Compaction preserves ownership, placed objects and permanent study history"
	)
	check(
		rolls.size() == 1 and rolls.has("source/day-2"),
		"Compaction retires previous-day world sprites rolls"
	)
