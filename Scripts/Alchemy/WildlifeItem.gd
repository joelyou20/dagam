extends AlchemyItem
var destination: Variant = null
var pause_time := 0.0
var age := 0.0

func _process(delta: float) -> void:
	var player = PlayerManager.get_player_node()

	if (
		not is_instance_valid(player)
		or converting
		or InteractionHandler.is_blocked()
		or player.get_node("Interact").held_target == self
	):
		return

	age += delta

	if item_id == "butterfly":
		var texture := visual.texture as AtlasTexture

		texture.region.position = Vector2(0, 320) if int(age * 6) % 2 == 0 else Vector2(192, 320)

	if item_id == "worm":
		return

	if destination != null:
		var speed := 0.20 if global_position.distance_to(player.global_position) < 0.9 else 0.12

		global_position = global_position.move_toward(destination, speed * delta)

		if global_position.distance_to(destination) < 0.001:
			global_position = destination
			destination = null
			var record: Dictionary = AlchemyManager.ledger.objects.get(instance_id, {})

			if not record.is_empty():
				record.position = [global_position.x, global_position.y, global_position.z]

		return

	pause_time -= delta

	if pause_time > 0:
		return

	pause_time = 0.8
	var record: Dictionary = AlchemyManager.ledger.objects.get(instance_id, {})
	var anchor := WorldGrid.position_of(record.get("anchor", record.get("position", [0, 0, 0])))
	var away: Vector3 = global_position - player.global_position
	var fleeing: bool = away.length() < 0.9
	var candidates: Array[Vector3] = []

	for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var point := WorldGrid.snap(global_position + direction * WorldGrid.CELL_SIZE)

		if (
			(fleeing or point.distance_to(anchor) <= WorldGrid.CELL_SIZE * 3)
			and load("res://Scripts/Alchemy/ItemWildlife.gd").valid_point(point)
		):
			candidates.append(point)

	if candidates.is_empty():
		return

	if fleeing:
		candidates.sort_custom(
			func(a, b):
				return (
					a.distance_squared_to(player.global_position)
					> b.distance_squared_to(player.global_position)
				)
		)
		destination = candidates[0]
	else:
		destination = candidates[int(age * 13 + instance_id.hash()) % candidates.size()]
