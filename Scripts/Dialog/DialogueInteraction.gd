class_name DialogueInteraction
extends Interactable
signal inspected

@export var dialog: DialogResource

func _on_interact() -> void:
	if dialog == null or dialog.entries.is_empty():
		return

	DialogManager.show_resource(dialog)
	inspected.emit()
