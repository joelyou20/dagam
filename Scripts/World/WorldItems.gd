extends Node2D
## Owns source registration and reconciles dynamic actors, never authors map geometry.
const ITEM = preload("res://Scenes/World/AlchemyItem.tscn")
const WILDLIFE = preload("res://Scripts/Wildlife/WildlifeFactory.gd")
@export var authored: Node2D
@export var region: WorldRegion
var _sources: Array[AlchemyItem] = []
var _dynamic: Dictionary = {}

func _enter_tree() -> void:
	_sources.clear()

	if authored == null or region == null:
		return

	for child in authored.find_children("*", "Node2D", true, false):
		if child is AlchemyItem:
			_sources.append(child)

	_register_sources()

func _ready() -> void:
	AlchemyManager.state_restored.connect(refresh)
	AlchemyManager.world_changed.connect(refresh)
	call_deferred("refresh")

func _register_sources() -> void:
	var scene := get_parent().scene_file_path

	for actor in _sources:
		if actor.source_id.is_empty():
			actor.source_id = str(authored.get_path_to(actor))

		if actor is WildlifeActor:
			actor.level_occupancy = _level_occupancy()

		var entry := {"id": actor.source_id, "item": actor.item_id}

		actor.instance_id = AlchemyManager.progress.natural_id(entry, region.renewable_items, scene)
		var point := actor.global_position

		if not AlchemyManager.ledger.objects.has(actor.instance_id):
			AlchemyManager.ledger.objects[actor.instance_id] = {
				"id": actor.instance_id,
				"source_id": actor.source_id,
				"item": actor.item_id,
				"state": "physical",
				"card": "",
				"position": [point.x, point.y],
				"scene": scene,
				"generation_day":
				AlchemyManager.progress.state.day if actor.item_id in region.renewable_items else 0
			}
		else:
			AlchemyManager.ledger.objects[actor.instance_id].position = [point.x, point.y]

		var dimensions := (
			actor.card_resource.footprint
			if actor.card_resource != null
			else WorldGrid.get_card_size_in_cells(actor.item_id)
		)
		var size := Vector2i((Vector2(dimensions) * actor.global_scale.abs()).ceil())

		AlchemyManager.ledger.objects[actor.instance_id].footprint = [
			maxi(1, size.x), maxi(1, size.y)
		]

func refresh() -> void:
	_register_sources()
	var scene := get_parent().scene_file_path
	var natural := {}

	for actor in _sources:
		natural[actor.instance_id] = true
		var object: Dictionary = AlchemyManager.ledger.objects[actor.instance_id]

		actor.visible = object.state == "physical"
		actor.is_enabled = actor.visible

		if actor.has_node("Body"):
			actor.get_node("Body").collision_layer = 1 if actor.visible else 0

	var desired := {}

	for object in AlchemyManager.ledger.objects.values():
		if (
			object.scene == scene
			and object.state == "physical"
			and not natural.has(object.id)
			and (object.get("placed", false) or object.get("wildlife", false))
		):
			desired[object.id] = object

	for id in _dynamic.keys():
		if not desired.has(id):
			_dynamic[id].queue_free()
			_dynamic.erase(id)

	for id in desired:
		var object: Dictionary = desired[id]

		if not _dynamic.has(id):
			var actor: AlchemyItem = (
				WILDLIFE.create(object.item)
				if object.get("wildlife", false)
				else ITEM.instantiate()
			)

			if actor == null:
				continue

			if actor is WildlifeActor:
				actor.level_occupancy = _level_occupancy()

			actor.instance_id = id
			actor.item_id = object.item
			actor.position = to_local(WorldGrid.position_of(object.position))
			add_child(actor)
			_dynamic[id] = actor

	call_deferred("_seed_wildlife")

func _seed_wildlife() -> void:
	AlchemyManager.seed_wildlife(get_parent())

func _level_occupancy() -> LevelGridOccupancy:
	var query := LevelGridOccupancy.new(
		get_parent(), AlchemyManager.ledger.objects, AlchemyManager.items
	)

	query.record_source = func(): return AlchemyManager.ledger.objects

	return query
