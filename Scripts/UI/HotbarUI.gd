extends CanvasLayer
const Slot = preload("res://Scripts/UI/HotbarSlot.gd")
const UNLOCK_FLAG := "cards/hotbar-unlocked"
var actions = preload("res://Scripts/Managers/CardActionManager.gd").new()
var row: HBoxContainer
var panel: PanelContainer
var selected := -1
var stamina_hud: Control

func _ready() -> void:
	layer = 4
	panel = PanelContainer.new()
	var paper := StyleBoxFlat.new()

	paper.bg_color = Color("f3dfb4")
	paper.border_color = Color("84603e")
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(7)
	paper.set_content_margin_all(7)
	paper.shadow_color = Color(0, 0, 0, 0.3)
	paper.shadow_size = 6
	panel.add_theme_stylebox_override("panel", paper)
	panel.hide()
	add_child(panel)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)
	CardManager.changed.connect(refresh)
	get_viewport().size_changed.connect(_resize)
	stamina_hud = load("res://Scripts/UI/StaminaHUD.gd").new()
	add_child(stamina_hud)
	refresh()

func collection_ui() -> Node:
	return (
		MenuManager.menu_ui.content_uis.get("Collection")
		if is_instance_valid(MenuManager.menu_ui)
		else null
	)

func _process(_delta: float) -> void:
	var collection := collection_ui()

	panel.visible = is_unlocked()
	visible = (
		is_instance_valid(PlayerManager.get_player_node())
		and not BattleSessionManager.is_battle_open()
		and (not UIManager.has_open_ui() or UIManager.top() == collection)
	)

func refresh() -> void:
	if row == null:
		return

	if is_instance_valid(stamina_hud):
		stamina_hud.refresh()

	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()

	for index in range(10):
		var slot := Slot.new()

		slot.index = index
		slot.entry = resolve(CardManager.quick_slots[index])
		slot.chosen.connect(select)
		slot.pinned.connect(pin)
		slot.cleared.connect(func(i): pin(i, ""))
		row.add_child(slot)
		slot.set_pressed_no_signal(index == selected)

	_resize()

func _resize() -> void:
	var screen := get_viewport().get_visible_rect().size

	if is_instance_valid(stamina_hud):
		stamina_hud.position = Vector2(screen.x - 72, screen.y - 155)

	var size := minf(48, (screen.x - 35) / 10.0 - 4)

	for slot in row.get_children():
		slot.custom_minimum_size = Vector2(size, size)

	panel.reset_size()
	panel.position = Vector2((screen.x - panel.size.x) * 0.5, screen.y - panel.size.y - 10)

static func is_unlocked() -> bool:
	return FlagManager.is_flag_set(UNLOCK_FLAG)

func accepts(data: Variant) -> bool:
	var collection := collection_ui()

	return (
		visible
		and is_unlocked()
		and collection != null
		and UIManager.top() == collection
		and collection.visible
		and data is Dictionary
		and data.get("collection") == collection.get_instance_id()
		and data.get("card") is String
		and CardManager.quantity(data.card) > 0
	)

func pin(index: int, card_id: String) -> void:
	CardManager.pin_quick_slot(index, card_id)

func resolve(card_id: String) -> Dictionary:
	var card: Dictionary = CardManager.cards.get(card_id, {})

	if card.is_empty():
		return {}

	return {
		"card": card_id,
		"name": card.name,
		"quantity": CardManager.quantity(card_id),
		"texture": CardManager.sprite(card.item_id)
	}

func select(index: int) -> void:
	if not is_unlocked() or index < 0 or index >= 10 or UIManager.has_open_ui():
		return

	selected = -1 if selected == index else index
	refresh()

func held_card() -> Dictionary:
	if (
		not is_unlocked()
		or selected < 0
		or BattleSessionManager.is_battle_open()
		or UIManager.has_open_ui()
	):
		return {}

	var id: String = CardManager.quick_slots[selected]

	return CardManager.cards.get(id, {}) if CardManager.quantity(id) > 0 else {}

func use_facing(player: CharacterBody2D) -> bool:
	var card := held_card()

	return not card.is_empty() and actions.use_card(card.id, player)

func equip_card(card_id: String) -> void:
	if not is_unlocked():
		return

	var index := CardManager.quick_slots.find(card_id)

	if index < 0:
		index = CardManager.quick_slots.find("")

	if index < 0:
		index = maxi(0, selected)

	if CardManager.pin_quick_slot(index, card_id):
		MenuManager.hide_menu(true)
		selected = index
		refresh()

func stow() -> void:
	if selected >= 0:
		selected = -1
		refresh()

func _input(event: InputEvent) -> void:
	if (
		not visible
		or not is_unlocked()
		or not event is InputEventKey
		or not event.pressed
		or event.echo
	):
		return

	if (
		get_viewport().gui_get_focus_owner() is LineEdit
		or get_viewport().gui_get_focus_owner() is TextEdit
	):
		return

	var code: int = event.physical_keycode if event.physical_keycode else event.keycode
	var collection := collection_ui()

	var index := 9 if code == KEY_0 else int(code - KEY_1)

	if index < 0 or index >= 10:
		return

	if collection != null and collection.visible:
		var card: Dictionary = CardManager.card_for_item(collection.hovered_item)

		if not card.is_empty() and CardManager.quantity(card.id) > 0:
			pin(index, card.id)
	else:
		select(index)

	get_viewport().set_input_as_handled()
