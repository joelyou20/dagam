class_name CompactMenuUI
extends UIBase
## Each compact sheet manages its own input blocking.
const TAB_TO_KEY := {
	MenuTabs.Tab.COLLECTION: "Collection",
	MenuTabs.Tab.JOURNAL: "Journal",
	MenuTabs.Tab.OPTIONS: "Options"
}
var content_uis: Dictionary = {}
var switching := false
var _menu_stack: Array[String] = []

func _ready() -> void:
	participates_in_ui_stack = false
	should_block_interaction = false
	visible = false
	content_uis = {"Collection": $CollectionUI, "Journal": $QuestsUI, "Options": $SettingsUI}

	for key in content_uis:
		content_uis[key].ui_closed.connect(_sheet_closed.bind(key))

func open_root(tab: MenuTabs.Tab) -> void:
	if BattleSessionManager.is_battle_open() or ShopManager.is_open():
		return

	var canonical := tab
	var key: String = TAB_TO_KEY[canonical]

	switching = true

	for ui in content_uis.values():
		ui.hide_ui()

	_menu_stack.assign([key])
	content_uis[key].show_ui()
	switching = false
	MenuManager.current_tab = canonical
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
