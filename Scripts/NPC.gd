class_name NPC
extends Interactable

@export var id: String = ""
@export var display_name: String = ""

@export var dialogue: DialogResource

var open_npc_dialogue: Callable

func _ready():
	super._ready()

func _on_interact():
	var open_dialogue := (
		open_npc_dialogue if open_npc_dialogue.is_valid() else DialogManager.show_dialog_by_npc_id
	)

	open_dialogue.call(dialogue.npc_id if dialogue != null else name)
