extends VBoxContainer
signal inspected(card_id: String)
signal preview_exited
const Appearance = preload("res://Scripts/UI/CompactStyle.gd")
var picker: OptionButton
var actions: MenuButton
var rename_dialog: ConfirmationDialog
var name_input: LineEdit
var delete_dialog: ConfirmationDialog
var count: Label
var selection: HBoxContainer

func _ready() -> void:
	custom_minimum_size.y = 112
	var header := HBoxContainer.new()

	add_child(header)
	picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Appearance.button(picker)
	picker.item_selected.connect(select_deck)
	header.add_child(picker)
	actions = MenuButton.new()
	actions.text = "⋮"
	Appearance.button(actions)
	actions.tooltip_text = "Deck actions"
	header.add_child(actions)

	for text in ["New deck", "Rename", "Delete"]:
		actions.get_popup().add_item(text)

	actions.get_popup().id_pressed.connect(deck_action)
	_build_dialogs()
	count = Label.new()
	count.add_theme_color_override("font_color", Color("4a3526"))
	header.add_child(count)
	var scroll := ScrollContainer.new()

	scroll.custom_minimum_size.y = 80
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	selection = HBoxContainer.new()
	scroll.add_child(selection)

	refresh()

func refresh() -> void:
	picker.clear()

	for entry in AlchemyManager.deck.entries:
		picker.add_item(entry.name)
		picker.set_item_metadata(picker.item_count - 1, entry.id)

		if entry.id == AlchemyManager.deck.active:
			picker.select(picker.item_count - 1)

	actions.get_popup().set_item_disabled(2, AlchemyManager.deck.entries.size() == 1)
	count.text = "%d / 20" % AlchemyManager.deck.cards.size()

	for child in selection.get_children():
		selection.remove_child(child)
		child.queue_free()

	var counts := {}

	for id in AlchemyManager.deck.cards:
		counts[id] = counts.get(id, 0) + 1

	for id in counts:
		var button := Button.new()

		Appearance.button(button)
		button.icon = AlchemyManager.sprite(AlchemyManager.cards[id].item_id)
		button.expand_icon = true
		button.custom_minimum_size = Vector2(58, 60)
		button.text = str(counts[id])
		button.tooltip_text = AlchemyManager.cards[id].name + " · Remove"
		button.modulate.a = (
			1.0 if AlchemyManager.deck.available(id, AlchemyManager.quantity) >= counts[id] else 0.5
		)
		button.pressed.connect(remove_card.bind(id))
		button.mouse_entered.connect(func(): inspected.emit(id))
		button.focus_entered.connect(func(): inspected.emit(id))
		button.mouse_exited.connect(func(): preview_exited.emit())
		selection.add_child(button)

func add_card(id: String) -> void:
	AlchemyManager.apply_and_save(
		func():
			return {
				"ok": AlchemyManager.deck.add(id, AlchemyManager.has_card, AlchemyManager.quantity)
			},
		false
	)
	refresh()

func remove_card(id: String) -> void:
	AlchemyManager.apply_and_save(
		func():
			AlchemyManager.deck.cards.erase(id)

			return {"ok": true},
		false
	)
	refresh()

func _build_dialogs() -> void:
	rename_dialog = ConfirmationDialog.new()
	rename_dialog.title = "Name deck"
	name_input = LineEdit.new()
	name_input.max_length = 32
	name_input.custom_minimum_size.x = 260
	rename_dialog.add_child(name_input)
	rename_dialog.confirmed.connect(rename_deck)
	name_input.text_submitted.connect(
		func(_text):
			rename_dialog.hide()
			rename_deck()
	)
	add_child(rename_dialog)
	delete_dialog = ConfirmationDialog.new()
	delete_dialog.title = "Delete deck"
	delete_dialog.confirmed.connect(func(): mutate(AlchemyManager.deck.delete))
	add_child(delete_dialog)

func select_deck(index: int) -> void:
	var id: String = picker.get_item_metadata(index)

	mutate(func(): return AlchemyManager.deck.select(id))

func deck_action(action: int) -> void:
	match action:
		0:
			mutate(AlchemyManager.deck.create)
		1:
			name_input.text = AlchemyManager.deck.current().name
			rename_dialog.popup_centered(Vector2i(300, 100))
			name_input.grab_focus()
			name_input.select_all()
		2:
			delete_dialog.dialog_text = 'Delete "%s"?' % AlchemyManager.deck.current().name
			delete_dialog.popup_centered()

func rename_deck() -> void:
	mutate(func(): return AlchemyManager.deck.rename(name_input.text))

func mutate(action: Callable) -> void:
	AlchemyManager.apply_and_save(func(): return {"ok": action.call()}, false)
	refresh()
