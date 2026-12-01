extends Node
var checks := 0
var world: Node
var player: CharacterBody3D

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
			AlchemyManager.ledger.grant(item, count, AlchemyManager)

			return {"ok": true}
	)

func aim(point: Vector3, direction := Vector2.UP) -> void:
	player.global_position = (
		point - Vector3(direction.x, 0, direction.y) * WorldGrid.CELL_SIZE + Vector3.UP * 0.12
	)
	player.velocity = Vector3.ZERO
	player.get_node("Movement").facing_direction = direction
	player.get_node("Interact").update_last_input(direction)
	await pause(0.2)

func press_interact() -> void:
	Input.action_press("Interact")
	await pause(0.06)
	Input.action_release("Interact")
	await pause(0.1)

func free_point() -> Vector3:
	for x in range(-16, 17):
		for z in range(4, 12):
			var point := Vector3((x + .5) * .25, .02, (z + .5) * .25)

			if (
				not WorldGrid.occupied(point, Vector2i.ONE)
				and not WorldGrid.occupied(point + Vector3.BACK * .25, Vector2i.ONE)
				and not AlchemyManager.farming.plots.has(
					AlchemyManager.farming.key(point, SceneManager.current_scene.scene_file_path)
				)
			):
				return point

	return Vector3.INF

func physical(item_id: String) -> Dictionary:
	for object in AlchemyManager.ledger.objects.values():
		if object.item == item_id and object.state == "physical":
			return object

	return {}

func run() -> void:
	pass
