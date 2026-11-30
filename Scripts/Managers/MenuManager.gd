extends Node

const COMPACT_UI_SCENE = preload("res://Scenes/UI/Menus/CompactMenuUI.tscn")
const MENU_UI_SCENE = preload("res://Scenes/UI/Menus/MenuUI.tscn")

var menu_ui: MenuUI = null
var current_tab: MenuTabs.Tab = MenuTabs.Tab.UNSET
var current_party_member_menu_index: int = 0

func hide_menu(force: bool = false):
	if HexManager.is_encounter() and not force:
		return

	if menu_ui != null:
		menu_ui.close_menu()

func set_current_party_member_menu_index(index: int):
	current_party_member_menu_index = index

func set_menu(state: bool, tab: MenuTabs.Tab = MenuTabs.Tab.UNSET):
	if HexManager.is_battle_open() or ShopManager.is_open():
		return

	if tab == MenuTabs.Tab.UNSET:
		if menu_ui == null:
			current_tab = MenuTabs.Tab.UNSET

			return

		menu_ui.close_menu(tab)

		return

	if not AlchemyManager.legacy_catalog_enabled:
		tab = (
			MenuTabs.Tab.COLLECTION
			if (
				tab
				in [
					MenuTabs.Tab.COLLECTION,
					MenuTabs.Tab.HEX,
					MenuTabs.Tab.EQUIPMENT,
					MenuTabs.Tab.SKILLS,
					MenuTabs.Tab.FORMATION
				]
			)
			else MenuTabs.Tab.INVENTORY
		)

	ensure_menu_ui()
	var change_tab = current_tab == MenuTabs.Tab.UNSET or current_tab != tab

	if state and change_tab:
		menu_ui.show_menu(tab)
		current_tab = tab
	else:
		current_tab = MenuTabs.Tab.UNSET
		menu_ui.close_menu(tab)

func ensure_menu_ui():
	if menu_ui == null:
		var scene = MENU_UI_SCENE if AlchemyManager.legacy_catalog_enabled else COMPACT_UI_SCENE

		menu_ui = scene.instantiate()
		menu_ui.visible = false
		get_tree().get_root().add_child(menu_ui)
		menu_ui.tree_exited.connect(func(): menu_ui = null)
		menu_ui.ui_closed.connect(func(): current_tab = MenuTabs.Tab.UNSET)
