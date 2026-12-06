class_name CardAction
extends Resource

## Whether the current target/state permits the action, without changing anything.

func can_execute(_context: CardActionContext) -> bool:
	return false

func execute(_context: CardActionContext) -> Dictionary:
	return {"ok": false}
