extends Node
signal write_failed(message: String)
@export var trigger: TriggerArea
@export var flag_key := ""
@export var latch := false

func _ready() -> void:
	if trigger != null:
		trigger.condition_changed.connect(_update_flag)

func _update_flag(active: bool) -> void:
	if flag_key.is_empty() or (latch and not active) or FlagManager.is_flag_set(flag_key) == active:
		return

	var result: Dictionary = AlchemyManager.transact(
		func():
			FlagManager.set_flag(flag_key, active)

			return {"ok": true},
		false
	)

	if not result.ok:
		write_failed.emit(result.get("message", "Could not update flag"))
