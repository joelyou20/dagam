extends Node
## Scene adapter: writes a condition into the flag service. Full saves own persistence.
@export var trigger: TriggerArea
@export var flag_key := ""
@export var required_flag := ""
@export var latch := false

func _ready() -> void:
	if trigger == null:
		return

	trigger.condition_changed.connect(_update_flag)
	_synchronize.call_deferred()

func activate() -> void:
	_update_flag(true)

func _synchronize() -> void:
	# Let authored/placed physics participants enter before synchronizing an empty area.
	await get_tree().physics_frame
	await get_tree().physics_frame

	if is_instance_valid(trigger):
		_update_flag(trigger.active)

func _update_flag(active: bool) -> void:
	if flag_key.is_empty() or (latch and not active):
		return

	if not required_flag.is_empty() and not FlagManager.is_flag_set(required_flag):
		return

	if FlagManager.is_flag_set(flag_key) != active:
		FlagManager.set_flag(flag_key, active)
