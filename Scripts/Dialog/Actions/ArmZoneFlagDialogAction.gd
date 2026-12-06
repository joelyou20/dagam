class_name ArmZoneFlagDialogAction
extends DialogAction

@export var zone_flag: ZoneFlag

func execute() -> void:
	if zone_flag != null:
		FlagManager.arm_zone_flag(zone_flag)
