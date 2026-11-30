extends Node3D
## Placements are data, so reloads can reconcile consumed objects without respawning loot.
const ITEM = preload("res://Scripts/Alchemy/AlchemyItem.gd")
const WILDLIFE = preload("res://Scripts/Wildlife/WildlifeFactory.gd")
@export var region: Resource = preload("res://Resources/Alchemy/meadow_region.tres")

func _ready() -> void:
	if AlchemyManager.legacy_catalog_enabled:
		return

	for child in get_parent().get_children():
		if (
			child.name.begins_with("Tree")
			or child.name.begins_with("Rock")
			or child.name == "SupplyCrate"
		):
			child.queue_free()

	get_parent().set_meta("grid_region", region)
	AlchemyManager.region = region
	AlchemyManager.state_restored.connect(refresh)
	InventoryManager.changed.connect(refresh)
	refresh()

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var data = JSON.parse_string(FileAccess.get_file_as_string(region.placements))

	for entry in data:
		if AlchemyManager.farming.covers(
			WorldGrid.position_of(entry.position),
			WorldGrid.footprint(entry.item),
			get_parent().scene_file_path
		):
			continue

		var id: String = AlchemyManager.progress.natural_id(
			entry, AlchemyManager.region.renewable_items
		)

		if not AlchemyManager.ledger.objects.has(id):
			AlchemyManager.ledger.objects[id] = {
				"id": id,
				"item": entry.item,
				"state": "physical",
				"card": "",
				"position": entry.position,
				"scene": get_parent().scene_file_path
			}

		var object: Dictionary = AlchemyManager.ledger.objects[id]

		if object.state == "physical" and not object.get("placed", false):
			object.position = entry.position

		_align(object)

		if (
			not AlchemyManager.consumed.has(id)
			and object.state == "physical"
			and not object.get("placed", false)
			and not _blocked_natural(object)
		):
			spawn(object)

	for object in AlchemyManager.ledger.objects.values():
		if (
			object.state == "physical"
			and (object.get("placed", false) or object.get("wildlife", false))
			and not object.get("farm_obstacle", false)
			and object.scene == get_parent().scene_file_path
		):
			_align(object)
			spawn(object)

	call_deferred("_seed_wildlife")

func _seed_wildlife() -> void:
	AlchemyManager.seed_wildlife(get_parent().scene_file_path)

func _align(object: Dictionary) -> void:
	var position := WorldGrid.snap(
		WorldGrid.position_of(object.position), WorldGrid.footprint(object.item)
	)

	position.y = (
		snappedf(position.y - WorldGrid.SURFACE_OFFSET, WorldGrid.CELL_SIZE)
		+ WorldGrid.SURFACE_OFFSET
	)
	object.position = [position.x, position.y, position.z]

func spawn(object: Dictionary) -> void:
	var item = WILDLIFE.create(object.item) if object.get("wildlife", false) else ITEM.new()

	item.name = object.id.replace("/", "_")
	item.item_id = object.item
	item.instance_id = object.id
	item.position = Vector3(object.position[0], object.position[1], object.position[2])
	add_child(item)

func _blocked_natural(object: Dictionary) -> bool:
	if not AlchemyManager.items[object.item].get("blocks_placement", true):
		return false

	var point := WorldGrid.position_of(object.position)
	var size := WorldGrid.footprint(object.item)

	for other in AlchemyManager.ledger.objects.values():
		if (
			other.id != object.id
			and other.state == "physical"
			and other.get("placed", false)
			and other.scene == get_parent().scene_file_path
			and other.position.size() == 3
			and WorldGrid.overlap(
				point, size, WorldGrid.position_of(other.position), WorldGrid.footprint(other.item)
			)
		):
			return true

	return InventoryManager.world_items.values().any(
		func(other):
			return (
				other.scene == get_parent().scene_file_path
				and WorldGrid.overlap(
					point, size, WorldGrid.position_of(other.position), Vector2i.ONE
				)
			)
	)
