extends VBoxContainer
const Appearance = preload("res://Scripts/Inventory/CompactStyle.gd")
var count: Label
var selection: HBoxContainer

func _ready() -> void:
	custom_minimum_size.y = 112
	count = Label.new()
	count.add_theme_color_override("font_color", Color("4a3526"))
	add_child(count)
	var scroll := ScrollContainer.new()

	scroll.custom_minimum_size.y = 80
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	selection = HBoxContainer.new()
	scroll.add_child(selection)

	refresh()

func refresh() -> void:
	count.text = "Deck · %d / 20" % AlchemyManager.deck.cards.size()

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
			1.0 if AlchemyManager.deck.available(id, AlchemyManager) >= counts[id] else 0.5
		)
		button.pressed.connect(remove_card.bind(id))
		selection.add_child(button)

func add_card(id: String) -> void:
	AlchemyManager.transact(
		func(): return {"ok": AlchemyManager.deck.add(id, AlchemyManager)}, false
	)
	refresh()

func remove_card(id: String) -> void:
	AlchemyManager.transact(
		func():
			AlchemyManager.deck.cards.erase(id)

			return {"ok": true},
		false
	)
	refresh()
