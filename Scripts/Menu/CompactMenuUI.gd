extends MenuUI
## Owns only the two compact sheets; each sheet manages its own input blocking.
var switching := false

func _ready() -> void:
	participates_in_ui_stack = false
	should_block_interaction = false
	visible = false
	content_uis = {"Inventory": $InventoryMenuUI, "Collection": $CollectionUI}

	for key in content_uis:
		content_uis[key].ui_closed.connect(_sheet_closed.bind(key))

func open_root(tab: MenuTabs.Tab) -> void:
	if HexManager.is_battle_open() or ShopManager.is_open():
		return

	var collection := (
		tab
		in [
			MenuTabs.Tab.COLLECTION,
			MenuTabs.Tab.HEX,
			MenuTabs.Tab.EQUIPMENT,
			MenuTabs.Tab.SKILLS,
			MenuTabs.Tab.FORMATION
		]
	)
	var key := "Collection" if collection else "Inventory"

	switching = true

	for ui in content_uis.values():
		ui.hide_ui()

	_menu_stack.assign([key])
	content_uis[key].show_ui()
	switching = false
	MenuManager.current_tab = MenuTabs.Tab.COLLECTION if collection else MenuTabs.Tab.INVENTORY
	show_ui()

func show_menu(tab: MenuTabs.Tab) -> void:
	open_root(tab)

func close_menu(_tab: MenuTabs.Tab = MenuTabs.Tab.UNSET) -> void:
	switching = true
	_menu_stack.clear()

	for ui in content_uis.values():
		ui.hide_ui()

	switching = false
	hide_ui()
	MenuManager.current_tab = MenuTabs.Tab.UNSET

func _sheet_closed(_key: String) -> void:
	if not switching:
		close_menu()

func on_cancel() -> bool:
	close_menu()

	return true
