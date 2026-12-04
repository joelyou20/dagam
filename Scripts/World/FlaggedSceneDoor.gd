extends "res://Scripts/Utils/Door.gd"
## A scene transition can depend on any persistent flag, independently of its source.
@export var required_flag := ""
@export var locked_text: WorldText

func _transition() -> void:
	if required_flag.is_empty() or FlagManager.is_flag_set(required_flag):
		super._transition()

		return

	if locked_text != null:
		load("res://Scripts/World/WorldConversations.gd").show_text(locked_text)
