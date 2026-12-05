class_name NPC
extends Interactable

@export var id: String = ""
@export var display_name: String = ""

@export var dialogue: DialogResource

var dialog_manager := DialogManager  # Defaults to the singleton

func _ready():
	super._ready()

func _on_interact():
	dialog_manager.show_dialog_by_npc_id(dialogue.npc_id if dialogue != null else name)
