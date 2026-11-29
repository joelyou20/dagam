# InventorySlotData.gd
class_name InventorySlotData
extends Resource

@export var item: ItemResource = null
@export var quantity: int = 0

func is_empty() -> bool:
	var result = item == null or quantity <= 0

	return result

func can_stack(new_item: ItemResource) -> bool:
	return (
		new_item != null
		and item == new_item
		and not is_empty()
		and quantity < Inventory.stack_limit(new_item)
	)
