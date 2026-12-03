@tool
extends StaticBody2D
## Door behavior depends only on an authored flag and its own safety volume.
@export var flag_key := ""
@export var safety: Area2D
var _opened := false
@onready var collision: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	FlagManager.changed.connect(func(_key, _value): _refresh())
	FlagManager.restored.connect(_refresh)
	_refresh()

func _physics_process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		_refresh()

func _refresh() -> void:
	var occupied := safety != null and not safety.get_overlapping_bodies().is_empty()
	var opened := FlagManager.is_flag_set(flag_key) or (_opened and occupied)

	_opened = opened

	$Visual.visible = not opened
	collision.set_deferred("disabled", opened)
