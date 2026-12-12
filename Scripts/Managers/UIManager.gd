extends Node

var _stack: Array[UIBase] = []

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return

	if handle_cancel():
		get_viewport().set_input_as_handled()

		return

	if not is_instance_valid(PlayerManager.get_player_node()):
		return

	HotbarUI.stow()
	MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)
	get_viewport().set_input_as_handled()

func _ready() -> void:
	var theme: Theme = preload("res://Scripts/Content/GameThemeLoader.gd").load_theme()

	ThemeDB.get_default_theme().default_font = theme.default_font
	ThemeDB.get_default_theme().default_font_size = theme.default_font_size
	var quest_hud: CanvasLayer = load("res://Scripts/UI/QuestHUD.gd").new()

	quest_hud.name = "QuestHUD"
	add_child(quest_hud)

func push(ui: UIBase) -> void:
	if _stack.has(ui):
		return

	_stack.append(ui)

func pop(ui: UIBase = null) -> void:
	if _stack.is_empty():
		return

	if ui == null:
		_stack.pop_back()

		return
	# Pop if it's the top, otherwise remove by value

	if _stack.back() == ui:
		_stack.pop_back()
	else:
		_stack.erase(ui)

func top() -> UIBase:
	return _stack.back() if not _stack.is_empty() else null

func has_open_ui() -> bool:
	return not _stack.is_empty()

func handle_cancel() -> bool:
	if _stack.is_empty():
		return false

	var t: UIBase = _stack.back()

	if t and t.on_cancel():
		return true
	# Fallback: close the top if it didn’t handle cancel

	if t:
		t.hide_ui()

	return true
