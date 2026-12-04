extends Interactable
## Presents an authored observation through the shared dialogue UI.
signal inspected
@export var passage: WorldText

func _on_interact() -> void:
	if passage == null or passage.lines.is_empty():
		return

	load("res://Scripts/World/WorldConversations.gd").show_text(passage)
	inspected.emit()
