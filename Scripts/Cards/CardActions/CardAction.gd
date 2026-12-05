class_name CardAction
extends Resource
@export var action_id := ""
@export var priority := 0

## Whether this action is defined for this kind of card, independent of the world.

func applies_to_card(_card: CardResource) -> bool:
	return false


## Whether the current target/state permits the action, without changing anything.

func can_execute(_context: CardActionContext) -> bool:
	return false

func execute(_context: CardActionContext) -> Dictionary:
	return {"ok": false}
