class_name WorldCardAction
extends Resource
@export var action_id := ""
@export var priority := 0

func supports(_card: CardResource) -> bool:
	return false

func available(_context: WorldCardUseContext) -> bool:
	return false

func execute(_context: WorldCardUseContext) -> Dictionary:
	return {"ok": false}
