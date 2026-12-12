extends Node

const COMPACT_UI_SCENE = preload("res://Scenes/UI/Menus/CompactMenuUI.tscn")

var menu_ui: CompactMenuUI = null
var current_tab: MenuTabs.Tab = MenuTabs.Tab.UNSET

func hide_menu(force: bool = false):
	if BattleSessionManager.is_encounter() and not force:
		return

	if menu_ui != null:
		menu_ui.close_menu()

func set_menu(state: bool, tab: MenuTabs.Tab = MenuTabs.Tab.UNSET):
	if BattleSessionManager.is_battle_open() or ShopManager.is_open():
		return

	if tab == MenuTabs.Tab.UNSET:
		if menu_ui == null:
			current_tab = MenuTabs.Tab.UNSET

			return

		menu_ui.close_menu(tab)

		return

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
		var scene = COMPACT_UI_SCENE

		menu_ui = scene.instantiate()
		menu_ui.visible = false
		get_tree().get_root().add_child(menu_ui)
		menu_ui.tree_exited.connect(func(): menu_ui = null)
		menu_ui.ui_closed.connect(func(): current_tab = MenuTabs.Tab.UNSET)
