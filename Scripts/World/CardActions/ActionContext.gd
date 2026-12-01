extends RefCounted
var manager: Node
var player: CharacterBody3D
var item_id := ""
var card_id := ""
var point := Vector3.INF
var scene := ""

static func facing(actor: CharacterBody3D, card: Dictionary, owner: Node) -> RefCounted:
	var context = load("res://Scripts/World/CardActions/ActionContext.gd").new()

	context.manager = owner
	context.player = actor
	context.card_id = card.id
	context.item_id = card.item_id
	context.scene = SceneManager.current_scene.scene_file_path
	var direction: Vector2 = actor.get_node("Movement").facing_direction
	var ahead := WorldGrid.snap(
		actor.global_position + Vector3(direction.x, 0, direction.y) * WorldGrid.CELL_SIZE
	)
	var ray := PhysicsRayQueryParameters3D.create(
		ahead + Vector3.UP * 0.2, ahead - Vector3.UP * 0.35, 1
	)

	ray.exclude = [actor.get_rid()]
	var hit: Dictionary = actor.get_world_3d().direct_space_state.intersect_ray(ray)

	if not hit.is_empty() and hit.collider.is_in_group("grid_floor") and hit.normal.y > 0.995:
		context.point = Vector3(ahead.x, hit.position.y + WorldGrid.SURFACE_OFFSET, ahead.z)

	return context
