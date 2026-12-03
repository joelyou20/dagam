extends RefCounted
var manager: Node
var player: CharacterBody2D
var item_id := ""
var card_id := ""
var point := Vector2.INF
var scene := ""

static func facing(actor: CharacterBody2D, card: Dictionary, owner: Node) -> RefCounted:
	var context = load("res://Scripts/World/CardActions/ActionContext.gd").new()

	context.manager = owner
	context.player = actor
	context.card_id = card.id
	context.item_id = card.item_id
	context.scene = SceneManager.current_scene.scene_file_path
	var direction: Vector2 = actor.get_node("Movement").facing_direction
	var ahead := WorldGrid.snap(actor.global_position + direction * WorldGrid.CELL_SIZE)

	if WorldGrid.supported(ahead, actor):
		context.point = ahead

	return context
