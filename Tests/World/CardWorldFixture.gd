extends Node
var checks := 0
var world: Node
var player: CharacterBody2D

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func pause(seconds := 0.12) -> void:
	await get_tree().create_timer(seconds).timeout

func grant(item: String, count := 1) -> void:
	AlchemyManager.transact(
		func():
			AlchemyManager.grant_cards_for_object(item, count)

			return {"ok": true}
	)

func aim(point: Vector2, direction := Vector2.UP) -> void:
	player.global_position = (point - direction * WorldGrid.CELL_SIZE)
	player.velocity = Vector2.ZERO
	player.get_node("Movement").facing_direction = direction
	player.get_node("Interact").update_last_input(direction)
	await pause(0.2)

func press_interact() -> void:
	Input.action_press("Interact")
	await pause(0.06)
	Input.action_release("Interact")
	await pause(0.1)

func free_point() -> Vector2:
	for x in range(2, 20):
		for y in range(2, 30):
			var point := (Vector2(x, y) + Vector2.ONE * 0.5) * WorldGrid.CELL_SIZE

			if (
				WorldGrid.is_ground_walkable_at(point)
				and not WorldGrid.has_placement_obstacle_in_cells(point, Vector2i.ONE)
				and not WorldGrid.has_placement_obstacle_in_cells(
					point + Vector2.DOWN * WorldGrid.CELL_SIZE, Vector2i.ONE
				)
			):
				return point

	return Vector2.INF

func physical(item_id: String) -> Dictionary:
	for object in AlchemyManager.world_objects.records.values():
		if object.item == item_id and object.state == "physical":
			return object

	return {}

func run() -> void:
	pass
