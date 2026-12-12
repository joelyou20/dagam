class_name TriggerInteract
extends Interactable
signal activated

func _on_interact() -> void:
	if is_interactable():
		activated.emit()
