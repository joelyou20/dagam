class_name InventorySlot
extends Control
signal slot_clicked(inventory_slot: InventorySlot)

@export var _item: ItemResource
@export var _quantity: int = 1

@onready var texture_rect: TextureRect = $HBoxContainer/TextureRect
@onready var item_name: Label = $HBoxContainer/Label
@onready var item_quantity: Label = $Label
@onready var hover_border: Panel = $HoverBorder

func _ready():
	hover_border.visible = false

	# Connect signals
	mouse_entered.connect(_on_hover)
	mouse_exited.connect(_on_unhover)

	# Set mouse filter
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Prevent children from intercepting mouse input
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_name.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Wait a frame to ensure layout is calculated
	await get_tree().process_frame

func get_item() -> ItemResource:
	return _item

func set_item(item: ItemResource, quantity: int):
	_item = item
	_quantity = quantity

	if not texture_rect:
		call_deferred("_update_ui")
	else:
		_update_ui()

func _update_ui():
	texture_rect.texture = _item.icon
	item_quantity.text = str(_quantity) if _quantity > 1 else ""
	item_name.text = _item.name

func _on_hover():
	hover_border.visible = true

func _on_unhover():
	hover_border.visible = false


# Alternative input detection method

func _input(event):
	if event is InputEventMouseButton and event.pressed:
		var global_rect = get_global_rect()

		if global_rect.has_point(event.global_position):
			if event.button_index == MOUSE_BUTTON_LEFT:
				slot_clicked.emit(self)
