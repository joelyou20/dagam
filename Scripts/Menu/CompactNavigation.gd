extends HBoxContainer
const Appearance = preload("res://Scripts/Inventory/CompactStyle.gd")
var buttons: Dictionary = {}
var selected := "Inventory"

func _ready() -> void:
	add_theme_constant_override("separation", 5)

	for entry in [
		["Inventory", "bag", MenuTabs.Tab.INVENTORY],
		["Collection", "cards", MenuTabs.Tab.COLLECTION],
		["Quests", "quests", MenuTabs.Tab.JOURNAL],
		["Settings", "settings", MenuTabs.Tab.OPTIONS]
	]:
		var button := Button.new()

		Appearance.button(button)
		button.icon = load("res://Assets/UI/Compact/%s.svg" % entry[1])
		button.expand_icon = true
		button.custom_minimum_size = Vector2(44, 36)
		button.tooltip_text = entry[0]
		button.toggle_mode = true
		button.set_pressed_no_signal(selected == entry[0])
		button.pressed.connect(func(): MenuManager.menu_ui.open_root(entry[2]))
		buttons[entry[0]] = button
		add_child(button)

func position_above(panel: Control) -> void:
	reset_size()
	position = panel.position + Vector2(panel.size.x - size.x, -size.y - 6)
	position.y = maxf(6, position.y)
