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
	var factory = load("res://Scripts/World/Sprites/WorldSpriteFactory.gd")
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
