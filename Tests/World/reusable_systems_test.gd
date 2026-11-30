extends Node
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures += 1
		push_error(message)

func _ready() -> void:
	var region = load("res://Scripts/World/WorldRegion.gd").new()

	region.placement_bounds = Rect2(100, 100, 20, 20)
	check(region.contains(Vector3(105, 0, 105)), "World bounds support coordinates outside Meadow")
	check(not region.contains(Vector3.ZERO), "Each region supplies its own limits")
	var crop = load("res://Scripts/Farming/CropDefinition.gd").new()

	crop.item_id = "wheat"
	crop.growth_days = 5
	crop.returned_seeds = 2
	var data := {"day": 1, "serial": 0, "seeds": 3, "plots": [{"prepared": true}]}
	var positions: Array[Vector3] = [Vector3(105, 0.02, 105)]
	var farm = load("res://Scripts/Farming/FarmingSystem.gd").new(data, positions, crop)

	check(farm.plant(0).ok, "Farming accepts a non-carrot crop and one-plot layout")
	check(data.plots[0].crop == "crop/wheat/1", "Crop identities come from their resource")
	data.day = 5
	check(not farm.ready(0), "Configured crop growth is respected")
	data.day = 6
	check(farm.ready(0), "Configured crop matures after five days")
	check(not farm.plant(1).ok, "Plot bounds use the provided farm, not four hardcoded plots")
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
