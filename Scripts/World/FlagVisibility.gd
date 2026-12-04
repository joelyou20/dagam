extends Node
## Presentation follows a flag; the scene chooses the object and visibility polarity.
@export var target: CanvasItem
@export var flag_key := ""
@export var visible_when_set := true

func _ready() -> void:
	FlagManager.changed.connect(_flag_changed)
	FlagManager.restored.connect(_refresh)
	_refresh()

func _flag_changed(key: String, _value: bool) -> void:
	if key == flag_key:
		_refresh()

func _refresh() -> void:
	if target != null and not flag_key.is_empty():
		target.visible = FlagManager.is_flag_set(flag_key) == visible_when_set
