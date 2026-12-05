class_name SetFlagDialogAction
extends DialogAction

@export var flag_key := ""

func execute() -> void:
	if not flag_key.is_empty():
		FlagManager.set_flag(flag_key)
