extends Interactable
@export var released_flag := ""
@export var reveal_dialog: DialogResource
var _reveal: Tween
@onready var _crystal: Sprite2D = $Crystal
@onready var _companion: AnimatedSprite2D = $Companion
@onready var _resting_position: Vector2 = _companion.position

func _ready() -> void:
	super._ready()
	FlagManager.restored.connect(_refresh)
	_refresh()

func _on_interact() -> void:
	if released_flag.is_empty() or FlagManager.is_flag_set(released_flag):
		return

	var result := CardManager.apply_and_save(_release)

	if not result.ok:
		return

	is_enabled = false
	_crystal.frame = 1
	_companion.position = Vector2(0, -12)
	_companion.scale = Vector2.ONE * 0.08
	_companion.modulate = Color(2, 2, 2)
	_companion.show()
	_companion.play("hover")
	_reveal = create_tween().set_parallel()
	_reveal.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_reveal.tween_property(_companion, "position", _resting_position, 0.48)
	_reveal.tween_property(_companion, "scale", Vector2.ONE, 0.42)
	_reveal.tween_property(_companion, "modulate", Color.WHITE, 0.28)
	_reveal.tween_property(_crystal, "modulate", Color("a298b7"), 0.4)
	_reveal.finished.connect(_show_reveal)

func _release() -> Dictionary:
	FlagManager.set_flag(released_flag)

	return {"ok": true}

func _refresh() -> void:
	if _reveal != null:
		_reveal.kill()

	var released := FlagManager.is_flag_set(released_flag)

	is_enabled = not released
	_crystal.frame = int(released)
	_companion.position = _resting_position
	_companion.scale = Vector2.ONE
	_companion.modulate = Color.WHITE
	_companion.visible = released
	_crystal.modulate = Color("a298b7") if released else Color.WHITE

	if released:
		_companion.play("hover")

func _show_reveal() -> void:
	if reveal_dialog != null and is_visible_in_tree() and not InteractionHandler.is_blocked():
		DialogManager.show_resource(reveal_dialog)
