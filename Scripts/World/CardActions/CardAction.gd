class_name WorldCardAction
extends Resource
@export var action_id := ""
@export var priority := 0

func supports(_item: String, _manager: Node) -> bool:
	return false

func available(_context: RefCounted) -> bool:
	return false

func perform(_context: RefCounted) -> Dictionary:
	return {"ok": false}
