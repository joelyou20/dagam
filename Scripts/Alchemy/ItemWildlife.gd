extends RefCounted
const Factory = preload("res://Scripts/Wildlife/WildlifeFactory.gd")
const LILY_CHANCE := 0.02
const BUTTERFLY_CHANCE := 0.35
const WORM_CHANCE := 0.40

static func key(manager: Node, source: String, kind: String) -> String:
	return "%s/%s/day-%d" % [kind, source, manager.progress.state.day]

static func needs_seed(manager: Node, scene := "") -> bool:
	for object in manager.ledger.objects.values():
		if object.state != "physical" or (not scene.is_empty() and object.scene != scene):
			continue

		for entry in Factory.definitions():
			if (
				entry.trigger == "nearby"
				and object.item in entry.source_items
				and not manager.wildlife.rolls.has(key(manager, object.id, entry.item_id))
			):
				return true

	return false

static func seed(manager: Node, scene: String) -> Dictionary:
	var spawned := 0

	for source in manager.ledger.objects.values().duplicate():
		if source.state != "physical" or source.scene != scene:
			continue

		spawned += trigger(manager, source, "nearby")

	return {"ok": true, "spawned": spawned}

static func pickup(manager: Node, source: Dictionary) -> void:
	if source.get("position", []).size() == 3:
		trigger(manager, source, "pickup")

static func trigger(manager: Node, source: Dictionary, event: String) -> int:
	var spawned := 0

	for entry in Factory.definitions():
		if entry.trigger == event and source.item in entry.source_items:
			spawned += attempt(manager, source, entry.item_id, entry.chance)

	return spawned

static func valid_point(point: Vector3) -> bool:
	var player = PlayerManager.get_player_node()

	return (
		is_instance_valid(player)
		and WorldGrid.contains(point)
		and not WorldGrid.occupied(point, Vector2i.ONE)
		and WorldGrid.supported(point, player)
	)

static func attempt(manager: Node, source: Dictionary, kind: String, chance: float) -> int:
	var definition := Factory.definition(kind)

	if definition == null:
		return 0

	var roll_key := key(manager, source.id, kind)

	if manager.wildlife.rolls.has(roll_key):
		return 0

	var roll: float = manager.random.randf()

	manager.wildlife.rolls[roll_key] = roll

	if roll >= chance:
		return 0

	var anchor := WorldGrid.position_of(source.position)
	var offsets: Array[Vector2i] = []

	if definition.allow_source_cell:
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
			"anchor": source.position.duplicate(),
			"generation_day": manager.progress.state.day
		}

		return 1

	return 0
