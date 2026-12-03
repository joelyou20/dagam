extends Interactable
@export_enum("rival", "chest") var conversation := "rival"

func _on_interact() -> void:
	var dialogue = load("res://Scripts/World/WorldConversations.gd")

	if conversation == "rival":
		dialogue.rival()
	else:
		dialogue.chest()
