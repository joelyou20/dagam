extends RefCounted
const LILY_CHANCE := 0.02
const BUTTERFLY_CHANCE := 0.35
const WORM_CHANCE := 0.40

static func key(manager: Node, source: String, kind: String) -> String:
	return "%s/%s/day-%d" % [kind, source, manager.homestead.state.day]

static func needs_seed(manager: Node) -> bool:
	return manager.ledger.objects.values().any(
		func(object):
			return (
				object.state == "physical"
				and object.item in ["flower", "lily"]
				and not manager.wildlife.rolls.has(key(manager, object.id, "butterfly"))
			)
	)

static func seed(manager: Node, scene: String) -> Dictionary:
	var spawned := 0

	for source in manager.ledger.objects.values().duplicate():
		if (
			source.state != "physical"
			or source.item not in ["flower", "lily"]
			or source.scene != scene
		):
			continue

		spawned += attempt(manager, source, "butterfly", BUTTERFLY_CHANCE)

		if source.item == "lily":
			spawned += attempt(manager, source, "lily-sprite", LILY_CHANCE)

	return {"ok": true, "spawned": spawned}

static func pickup(manager: Node, source: Dictionary) -> void:
	if source.get("item") == "rock" and source.get("position", []).size() == 3:
		attempt(manager, source, "worm", WORM_CHANCE)

static func valid_point(point: Vector3) -> bool:
	var player = PlayerManager.get_player_node()

	return (
		is_instance_valid(player)
		and absf(point.x) <= 2.875
		and absf(point.z) <= 2.375
		and not WorldGrid.occupied(point, Vector2i.ONE)
		and WorldGrid.supported(point, player)
	)

static func attempt(manager: Node, source: Dictionary, kind: String, chance: float) -> int:
	var roll_key := key(manager, source.id, kind)

	if manager.wildlife.rolls.has(roll_key):
		return 0

	var roll: float = manager.random.randf()

	manager.wildlife.rolls[roll_key] = roll

	if roll >= chance:
		return 0

	var anchor := WorldGrid.position_of(source.position)
	var offsets: Array[Vector2i] = []

	if kind == "worm":
		offsets.append(Vector2i.ZERO)

	for radius in [1, 2, 3]:
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			offsets.append(direction * radius)

	for offset in offsets:
		var point := WorldGrid.snap(anchor + Vector3(offset.x, 0, offset.y) * WorldGrid.CELL_SIZE)

		if not valid_point(point):
			continue

		var id := "wildlife/" + roll_key

		manager.ledger.objects[id] = {
			"id": id,
			"item": kind,
			"state": "physical",
			"card": "",
			"position": [point.x, point.y, point.z],
			"scene": source.scene,
			"wildlife": true,
			"anchor": source.position.duplicate()
		}

		return 1

	return 0
