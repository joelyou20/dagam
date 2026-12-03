extends Area2D
@export var encounter: BattleEncounterResource
@export var cooldown := 15.0
var _available := true

func _ready() -> void:
	body_entered.connect(_entered)
	BattleManager.battle_ended.connect(_finished)
	AlchemyManager.state_restored.connect(_refresh)
	_refresh()

func _refresh() -> void:
	visible = encounter.repeatable or not FlagManager.is_flag_set(encounter.completion_flag)
	set_deferred("monitoring", visible)

func _entered(body: Node2D) -> void:
	if _available and body.is_in_group("Player"):
		BattleManager.start_encounter.call_deferred(encounter, str(get_path()))

func _finished(_outcome: String, source: String) -> void:
	if source != str(get_path()):
		return

	_refresh()
	_available = false
	await get_tree().create_timer(cooldown).timeout
	_available = true
