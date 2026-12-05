extends "res://Tests/World/CardWorldFixture.gd"
const Output = preload("res://Scripts/Triggers/FlagOutput.gd")

func run() -> void:
	AlchemyManager.save_path = "user://trigger-flags.json"
	check(AlchemyManager.load_collection({}, false), "Collection initializes")
	var empty := TriggerArea.new()

	add_child(empty)
	FlagManager.set_flag("test/stale")
	var empty_output := Output.new()

	empty_output.trigger = empty
	empty_output.flag_key = "test/stale"
	add_child(empty_output)
	await pause(.25)
	check(
		not FlagManager.is_flag_set("test/stale"),
		"Empty initial condition clears a stale non-latched flag"
	)
	empty_output.queue_free()
	empty.queue_free()
	var first := TriggerArea.new()
	var second := TriggerArea.new()
	var first_shape := CollisionShape2D.new()

	first_shape.shape = RectangleShape2D.new()
	first_shape.shape.size = Vector2(64, 64)
	first.add_child(first_shape)
	first.minimum_count = 2
	add_child(first)
	second.position = Vector2(200, 0)
	add_child(second)
	var output := Output.new()

	output.trigger = first
	output.flag_key = "test/door"
	add_child(output)
	var bodies: Array[CharacterBody2D] = []

	for index in range(2):
		var body := CharacterBody2D.new()
		var shape := CollisionShape2D.new()

		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(8, 8)
		body.add_child(shape)
		body.position = Vector2(index * 16, 0)
		body.collision_mask = 0
		body.add_to_group("trigger_weight")
		add_child(body)
		bodies.append(body)
		await get_tree().physics_frame
		await get_tree().physics_frame
		check(first.active == (index == 1), "Trigger honors configured minimum count")

	check(not second.active, "A different area cannot satisfy the condition")
	check(FlagManager.is_flag_set(output.flag_key), "Output sets its configured flag")
	var door = load("res://Scenes/Interactions/FlagDoor.tscn").instantiate()

	door.flag_key = output.flag_key
	add_child(door)
	await pause(.25)
	check(door.collision.disabled, "Door opens from the flag without knowing its trigger")
	bodies[0].position = Vector2(400, 0)
	await pause(.25)
	check(
		not first.active and not FlagManager.is_flag_set(output.flag_key),
		"Exit clears a non-latched flag"
	)
	check(not door.collision.disabled, "Door closes independently")
	output.latch = true
	bodies[0].position = Vector2.ZERO
	await pause(.25)
	bodies[0].queue_free()
	await pause(.25)
	check(
		not first.active and FlagManager.is_flag_set(output.flag_key),
		"Latched output persists after body is removed"
	)
	var saved := AlchemyManager.save_collection()

	FlagManager.set_flag(output.flag_key, false)
	check(AlchemyManager.restore_snapshot(saved), "Flags restore with collection transactions")
	await pause(.25)
	check(door.collision.disabled, "Door responds to restored flag state")
	var occupant := CharacterBody2D.new()
	var occupant_shape := CollisionShape2D.new()

	occupant_shape.shape = RectangleShape2D.new()
	occupant_shape.shape.size = Vector2(8, 8)
	occupant.add_child(occupant_shape)
	occupant.collision_layer = 2
	occupant.collision_mask = 0
	add_child(occupant)
	await pause(.25)
	FlagManager.set_flag(output.flag_key, false)
	await pause(.25)
	check(door.collision.disabled, "Safety prevents an open door closing on an occupant")
	occupant.position = Vector2(400, 400)
	await pause(.25)
	check(not door.collision.disabled, "Door closes once its safety area is clear")
	occupant.position = Vector2.ZERO
	await pause(.25)
	check(
		not door.collision.disabled,
		"Approaching a locked door cannot open it through the safety area"
	)
	occupant.queue_free()
	first.queue_free()
	second.queue_free()
	output.queue_free()
	door.queue_free()
	bodies[1].queue_free()
	await pause(.25)
	print("Reusable trigger and flag door checks passed: ", checks)
	get_tree().quit()
