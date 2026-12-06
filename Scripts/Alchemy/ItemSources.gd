extends Node2D
## Owns source registration and reconciles dynamic actors, never authors map geometry.
const ITEM = preload("res://Scenes/Items/AlchemyItem.tscn")
const SPRITE_FACTORY = preload("res://Scripts/Sprites/WorldSpriteFactory.gd")
@export var authored: Node2D
@export var renewable_items: Array[String] = []
var _sources: Array[AlchemyItem] = []
var _dynamic: Dictionary = {}
var _registered_day := 0

func _enter_tree() -> void:
	if Engine.is_editor_hint():
		return

	_sources.clear()

	if authored == null:
		return

	for child in authored.find_children("*", "Node2D", true, false):
		if child is AlchemyItem:
			_sources.append(child)

	if PlayerManager.player != null:
		_register_sources()
	elif not PlayerManager.ready.is_connected(_refresh_after_change):
		PlayerManager.ready.connect(_refresh_after_change, CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	AlchemyManager.state_restored.connect(_restore_sources)
	AlchemyManager.world_changed.connect(_refresh_after_change)
	call_deferred("_refresh_after_change")

func _register_sources() -> void:
	var day := PlayerManager.player.day
	var scene := get_parent().scene_file_path

	_registered_day = day

	for actor in _sources:
		if actor.source_id.is_empty():
			push_error("Missing authored source ID: " + str(actor.get_path()))
			continue

		if actor is WorldSpriteController:
			actor.zone_manager = _zone_manager()

		var renewable := actor.item_id in renewable_items
		var suffix := "/day-%d" % day if renewable and day > 1 else ""
		var dimensions := actor.size_in_grid_cells()
		var size := Vector2i((Vector2(dimensions) * actor.global_scale.abs()).ceil())

		actor.instance_id = scene + "::" + actor.source_id + suffix
		AlchemyManager.world_objects.register_source(
			actor.instance_id,
			actor.source_id,
			actor.item_id,
			scene,
			actor.global_position,
			Vector2i(maxi(1, size.x), maxi(1, size.y)),
			day if renewable else 0,
			actor.cuttable
		)

func _restore_sources() -> void:
	if not is_inside_tree() or PlayerManager.player == null:
		return

	_register_sources()
	refresh()

func _refresh_after_change() -> void:
	if not is_inside_tree() or PlayerManager.player == null:
		return

	if _registered_day != PlayerManager.player.day:
		_register_sources()

	refresh()

func refresh() -> void:
	var scene := get_parent().scene_file_path
	var natural := {}

	for actor in _sources:
		if not AlchemyManager.world_objects.records.has(actor.instance_id):
			continue

		natural[actor.instance_id] = true
		var object: Dictionary = AlchemyManager.world_objects.records[actor.instance_id]

		actor.set_source_available(object.state == "physical")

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
				actor.zone_manager = _zone_manager()

			actor.instance_id = id
			actor.item_id = object.item
			actor.position = to_local(ZoneGrid.position_of(object.position))
			add_child(actor)
			_dynamic[id] = actor

	var zone := get_parent() as ZoneController

	if zone != null:
		zone.refresh_sprite_spawns.call_deferred()

func _zone_manager() -> ZoneManager:
	var zone := get_parent() as ZoneController

	return zone.zone_manager() if zone != null else null
