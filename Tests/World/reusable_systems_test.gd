extends Node
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures += 1
		push_error(message)

func _ready() -> void:
	var level = load("res://Scenes/Environments/MeadowTest.tscn").instantiate()

	level.position = Vector2(2048, 2048)
	add_child(level)
	check(
		level.contains_point(Vector2(2064, 2064)),
		"Level queries respect an authored transform outside Meadow coordinates"
	)
	check(not level.contains_point(Vector2.ZERO), "Each painted map supplies its own limits")
	level.free()
	var crop = load("res://Scripts/Farming/CropDefinition.gd").new()

	crop.item_id = "wheat"
	crop.growth_days = 5
	crop.returned_seeds = 2
	var farm = load("res://Scripts/Farming/FarmingSystem.gd").new()

	crop.seed_item_id = "test-seed"
	farm.definitions.append(crop)
	var point := Vector2(2064, 2064)
	var id: String = farm.key(point, "another-world")

	farm.plots[id] = {
		"position": [point.x, point.y],
		"scene": "another-world",
		"planted": 1,
		"seed": "test-seed",
		"crop": "crop/wheat/test"
	}
	check(not farm.ready(id, 5), "Configured crop growth is respected")
	check(farm.ready(id, 6), "Custom crop matures on an arbitrary cell outside Meadow")
	check(farm.valid(farm.plots, 6), "Farm state supports a custom crop and world location")
	check(not farm.ready("missing", 6), "An absent cell has no harvest")
	var factory = load("res://Scripts/Wildlife/WildlifeFactory.gd")
	var worm = factory.create("worm")
	var butterfly = factory.create("butterfly")
	var sprite = factory.create("lily-sprite")

	check(not worm.can_roam(), "Worm specializes shared wildlife without a central item switch")
	check(
		butterfly.can_roam() and sprite.can_roam(),
		"Butterfly and Lily Sprite inherit shared movement"
	)
	check(butterfly.get_script() != sprite.get_script(), "Species are distinct extensible scripts")
	worm.free()
	butterfly.free()
	sprite.free()
	var visual := Node3D.new()
	var piece := Node3D.new()

	visual.name = "Visual"
	piece.add_child(visual)
	piece.set_meta("zone", "board")
	var badges = load("res://Scripts/Hex/GearBadges.gd")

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
