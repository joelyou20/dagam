@tool
class_name CardPickup
extends Interactable
@export var card_resource: CardResource
@export var claim_flag := ""

func _ready() -> void:
	if card_resource != null:
		var height: float = $Visual.configure(card_resource, GridMath.CELL_SIZE)

		$Visual.scale *= 13.0 / height

	if Engine.is_editor_hint():
		return

	super._ready()
	AlchemyManager.changed.connect(_refresh)
	AlchemyManager.state_restored.connect(_refresh)
	_refresh()

func _on_interact() -> void:
	if not is_interactable() or card_resource == null or claim_flag.is_empty():
		return

	var result: Dictionary = AlchemyManager.apply_and_save(_claim, false)

	if result.ok:
		DialogManager.show_prompt(claim_flag, ["You found the %s card." % card_resource.name])

func _claim() -> Dictionary:
	if FlagManager.is_flag_set(claim_flag):
		return {"ok": false}

	if not AlchemyManager.grant_cards_for_object(card_resource.world_key, 1):
		return {"ok": false}

	FlagManager.set_flag(claim_flag)

	return {"ok": true}

func _refresh() -> void:
	visible = not FlagManager.is_flag_set(claim_flag)
