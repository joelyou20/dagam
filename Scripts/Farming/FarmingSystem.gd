extends RefCounted
var plots: Dictionary = {}
var definitions: Array[Resource] = []

func _init() -> void:
	for file in ResourceLoader.list_directory("res://Resources/Farming/"):
		if file.ends_with(".tres"):
			definitions.append(load("res://Resources/Farming/" + file))

func key(point: Vector3, scene: String) -> String:
	var cell := WorldGrid.cell(point)

	return "%s/%d/%d/%d" % [scene, cell.x, cell.y, roundi(point.y / WorldGrid.CELL_SIZE)]

func crop_for_seed(seed: String) -> Resource:
	for definition in definitions:
		if definition.seed_item_id == seed:
			return definition

	return null

func can_till(point: Vector3, scene: String, manager: Node) -> bool:
	return (
		not manager.ledger.bag("mattock").is_empty()
		and not plots.has(key(point, scene))
		and WorldGrid.can_place(point)
		and WorldGrid.farmable(point)
	)

func till(point: Vector3, scene: String, manager: Node) -> Dictionary:
	if not can_till(point, scene, manager):
		return {"ok": false, "message": "Choose clear ground nearby."}

	plots[key(point, scene)] = {"position": [point.x, point.y, point.z], "scene": scene}

	return {"ok": true}

func can_plant(point: Vector3, scene: String, seed: String, manager: Node) -> bool:
	var plot: Dictionary = plots.get(key(point, scene), {})
	var crop := crop_for_seed(seed)

	if crop == null or plot.is_empty() or plot.has("planted") or not WorldGrid.can_place(point):
		return false

	return (
		manager.progress.state.get(crop.inventory_counter, 0) > 0
		if not crop.inventory_counter.is_empty()
		else not manager.ledger.bag(seed).is_empty()
	)

func plant(point: Vector3, scene: String, seed: String, manager: Node) -> Dictionary:
	if not can_plant(point, scene, seed, manager):
		return {"ok": false, "message": "Seeds need empty tilled soil."}

	var crop := crop_for_seed(seed)
	var state: Dictionary = manager.progress.state

	if crop.inventory_counter.is_empty():
		manager.ledger.bag(seed)[0].state = "spent"
	else:
		state[crop.inventory_counter] -= 1

	state.serial += 1
	var plot: Dictionary = plots[key(point, scene)]

	plot.merge(
		{"planted": state.day, "seed": seed, "crop": "crop/%s/%d" % [crop.item_id, state.serial]},
		true
	)

	return {"ok": true}

func ready(id: String, day: int) -> bool:
	var plot: Dictionary = plots.get(id, {})
	var crop := crop_for_seed(plot.get("seed", ""))

	return crop != null and plot.has("planted") and day >= plot.planted + crop.growth_days

func crop_key(instance: String) -> String:
	for id in plots:
		if plots[id].get("crop") == instance:
			return id

	return ""

func harvest(id: String, as_card: bool, manager: Node) -> Dictionary:
	if not ready(id, manager.progress.state.day):
		return {"ok": false, "message": "This crop is still growing."}

	var plot: Dictionary = plots[id]
	var crop := crop_for_seed(plot.seed)
	var instance: String = plot.crop
	var result: Dictionary = (
		manager.ledger.capture(instance, crop.item_id, manager)
		if as_card
		else manager.ledger.take(instance, crop.item_id, manager)
	)

	if not result.ok:
		return result

	for field in ["planted", "seed", "crop"]:
		plot.erase(field)

	if not crop.inventory_counter.is_empty():
		manager.progress.state[crop.inventory_counter] += crop.returned_seeds
	else:
		for index in crop.returned_seeds:
			manager.ledger.take(instance + "/seed/%d" % index, crop.seed_item_id, manager)

	return result

func valid(data: Variant, day: int) -> bool:
	if not data is Dictionary:
		return false

	for id in data:
		var plot = data[id]

		if (
			not plot is Dictionary
			or not plot.get("scene") is String
			or not plot.get("position") is Array
			or plot.position.size() != 3
		):
			return false

		for value in plot.position:
			if not (value is int or value is float) or not is_finite(float(value)):
				return false

		if key(WorldGrid.position_of(plot.position), plot.scene) != id:
			return false

		if plot.has("planted"):
			var number = plot.planted

			if (
				not (number is int or number is float)
				or not is_finite(float(number))
				or number != int(number)
				or number < 1
				or number > day
				or crop_for_seed(plot.get("seed", "")) == null
				or not plot.get("crop") is String
			):
				return false

	return true

func covers(point: Vector3, size: Vector2i, scene: String) -> bool:
	for plot in plots.values():
		if (
			plot.scene == scene
			and WorldGrid.overlap(point, size, WorldGrid.position_of(plot.position), Vector2i.ONE)
		):
			return true

	return false
