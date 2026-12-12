extends Node
@export var output: SpawnOutput
@export var shell: Sprite2D
@export var reveal_dialog: DialogResource
@export var emergence_offset := Vector2.ZERO
var _animation: Tween

func _ready() -> void:
	output.spawned.connect(_present)

func _present(actor: Node2D, fresh: bool) -> void:
	if shell != null:
		shell.frame = 1

	if not fresh:
		return

	if _animation != null:
		_animation.kill()

	actor.position += emergence_offset
	actor.scale = Vector2.ONE * 0.08
	_animation = create_tween().set_parallel().set_trans(Tween.TRANS_BACK)
	_animation.tween_property(actor, "position", actor.position - emergence_offset, 0.48)
	_animation.tween_property(actor, "scale", Vector2.ONE, 0.42)
	_animation.finished.connect(_show_dialog)

func _show_dialog() -> void:
	if reveal_dialog != null and not InteractionHandler.is_blocked():
		DialogManager.show_resource(reveal_dialog)
