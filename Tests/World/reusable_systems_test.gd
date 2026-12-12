extends Node
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures += 1
		push_error(message)

func _ready() -> void:
	var zone = load("res://Scenes/Environments/MeadowTest.tscn").instantiate()

	zone.position = Vector2(2048, 2048)
	add_child(zone)
	check(
		zone.contains_point(Vector2(2064, 2064)),
		"Zone queries respect an authored transform outside Meadow coordinates"
	)
	check(not zone.contains_point(Vector2.ZERO), "Each painted map supplies its own limits")
	zone.free()
	_check_zone_flags()
	var factory = load("res://Scripts/Sprites/WorldSpriteFactory.gd")
	var worm = factory.create("worm")
	var butterfly = factory.create("butterfly")
	var sprite = factory.create("lily-sprite")

	check(not worm.can_roam(), "Worm remains stationary through its Resource configuration")
	check(
		butterfly.can_roam() and sprite.can_roam(),
		"Butterfly and Lily Sprite inherit shared movement"
	)
	check(
		(
			butterfly.sprite_resource != sprite.sprite_resource
			and butterfly.get_script() == sprite.get_script()
		),
		"Sprite resources configure a shared actor without empty subclasses"
	)
	worm.free()
	butterfly.free()
	sprite.free()
	var visual := Node3D.new()
	var piece := Node3D.new()

	visual.name = "Visual"
	piece.add_child(visual)
	piece.set_meta("zone", "board")
	var badges = load("res://Scripts/Battle/GearBadges.gd")

	badges.update(piece, {"eq": {"id": "IT-015"}, "itemGear": [{"id": "IT-034"}]})
	check(
		visual.get_node("GearBadges").get_child_count() == 2,
		"Multiple attached Gear each has a sprite badge"
	)
	badges.update(piece, {})
	check(
		visual.get_node("GearBadges").get_child_count() == 0,
		"Gear markers clear when equipment is removed"
	)
	piece.free()
	print("Reusable world system checks passed: ", checks)
	get_tree().quit(1 if failures else 0)

func _check_zone_flags() -> void:
	var forest := ZoneFlag.new()
	var cottage := ZoneFlag.new()

	forest.key = "test-entry"
	forest.zone_scene = "res://Scenes/Environments/ForestPath.tscn"
	cottage.key = forest.key
	cottage.zone_scene = "res://Scenes/Environments/PlayerHome.tscn"
	FlagManager.arm_zone_flag(forest)
	FlagManager.arm_zone_flag(cottage)
	var before := FlagManager.save_flags()

	FlagManager.load_flags(before)
	FlagManager.activate_zone_flags(forest.zone_scene)
	check(FlagManager.is_flag_set(forest.saved_key()), "Zone entry activates its pending flag")
	check(not FlagManager.is_flag_set(cottage.saved_key()), "Another zone keeps its flag pending")
	FlagManager.clear_zone_flag(forest)
	FlagManager.activate_zone_flags(forest.zone_scene)
	check(not FlagManager.save_flags().has(forest.saved_key()), "Consumed entry flags stay removed")
	check(FlagManager.save_flags().has(cottage.saved_key()), "Cleanup preserves the other queue")
