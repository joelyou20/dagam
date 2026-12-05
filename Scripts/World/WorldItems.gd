extends Node2D
## Owns source registration and reconciles dynamic actors, never authors map geometry.
const ITEM = preload("res://Scenes/World/AlchemyItem.tscn")
const SPRITE_FACTORY = preload("res://Scripts/World/Sprites/WorldSpriteFactory.gd")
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

		if actor is WorldSpriteController:
			actor.world_placement = _world_placement()

		var entry := {"id": actor.source_id, "item": actor.item_id}

		actor.instance_id = AlchemyManager.progress.natural_id(entry, region.renewable_items, scene)
		var point := actor.global_position

		if not AlchemyManager.world_objects.records.has(actor.instance_id):
			AlchemyManager.world_objects.records[actor.instance_id] = {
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
			AlchemyManager.world_objects.records[actor.instance_id].position = [point.x, point.y]

		var dimensions := actor.size_in_grid_cells()
		var size := Vector2i((Vector2(dimensions) * actor.global_scale.abs()).ceil())

		AlchemyManager.world_objects.records[actor.instance_id].footprint = [
			maxi(1, size.x), maxi(1, size.y)
		]

func refresh() -> void:
	_register_sources()
	var scene := get_parent().scene_file_path
	var natural := {}

	for actor in _sources:
		natural[actor.instance_id] = true
		var object: Dictionary = AlchemyManager.world_objects.records[actor.instance_id]

		actor.visible = object.state == "physical"
		actor.is_enabled = actor.visible

		if actor.has_node("Body"):
			actor.get_node("Body").collision_layer = 1 if actor.visible else 0

	var desired := {}

	for object in AlchemyManager.world_objects.records.values():
		if (
			object.scene == scene
			and object.state == "physical"
			and not natural.has(object.id)
			and (object.get("placed", false) or object.get("spawned_sprite", false))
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
				SPRITE_FACTORY.create(object.item)
				if object.get("spawned_sprite", false)
				else ITEM.instantiate()
			)

			if actor == null:
				continue

			if actor is WorldSpriteController:
				actor.world_placement = _world_placement()

			actor.instance_id = id
			actor.item_id = object.item
			actor.position = to_local(WorldGrid.position_of(object.position))
			add_child(actor)
			_dynamic[id] = actor

	var level := get_parent() as WorldLevelController

	if level != null:
		level.refresh_sprite_spawns.call_deferred()

func _world_placement() -> WorldPlacement:
	var query := WorldPlacement.new(
		get_parent(), AlchemyManager.world_objects.records, AlchemyManager.items
	)

	query.record_source = func(): return AlchemyManager.world_objects.records

	return query
