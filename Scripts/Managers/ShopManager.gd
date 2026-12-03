extends Node
## Testing stock uses the current card library and the collection's transaction owner.
signal changed
var shop_ui: UIBase

func card_data(id: String) -> Dictionary:
	return AlchemyManager.cards.get(id, {}).duplicate(true)

func quantity(id: String) -> int:
	return AlchemyManager.quantity(id)

func valid_print(id: String) -> bool:
	return AlchemyManager.cards.has(id)

func buy_single(id: String) -> Dictionary:
	var card: CardResource = AlchemyManager.catalog.card_resource(id)

	if card == null or HexManager.is_battle_open():
		return {"ok": false, "message": "This card is unavailable."}

	var ok: bool = AlchemyManager.grant_resource(card)

	if ok:
		changed.emit()

	return {"ok": ok}

func return_card(id: String) -> Dictionary:
	return AlchemyManager.transact(
		func(): return {"ok": AlchemyManager.ledger.spend(id, AlchemyManager)}
	)

func is_open() -> bool:
	return is_instance_valid(shop_ui) and shop_ui.visible

func open_shop() -> bool:
	if HexManager.is_battle_open() or UIManager.has_open_ui():
		return false

	if not is_instance_valid(shop_ui):
		shop_ui = load("res://Scenes/UI/ShopUI.tscn").instantiate()
		get_tree().root.add_child(shop_ui)

	shop_ui.show_ui()

	return true

func close_shop() -> void:
	if is_open():
		shop_ui.hide_ui()
