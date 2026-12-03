extends "res://Tests/World/CardWorldFixture.gd"

func run() -> void:
	AlchemyManager.save_path = "user://shop-current.json"
	check(AlchemyManager.load_collection({}, false), "Collection initializes")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.4)
	var original := AlchemyManager.save_collection()

	check(ShopManager.open_shop(), "Current shop opens")
	check(ShopManager.shop_ui.visible and InteractionHandler.is_blocked(), "Shop owns interaction")

	for id in AlchemyManager.cards:
		var quantity: int = AlchemyManager.quantity(id)

		check(ShopManager.buy_single(id).ok, "Every current card is free test stock: " + id)
		check(AlchemyManager.quantity(id) == quantity + 1, "Purchase uses the collection ledger")

	var after := AlchemyManager.save_collection()

	check(not ShopManager.buy_single("missing").ok, "Unknown cards are rejected")
	check(AlchemyManager.save_collection() == after, "Rejected purchase is a no-op")
	var path: String = AlchemyManager.save_path

	AlchemyManager.save_path = "user://missing/shop.json"
	check(not ShopManager.buy_single("IT-001").ok, "Failed persistence rejects purchase")
	check(AlchemyManager.save_collection() == after, "Failed purchase rolls back")
	AlchemyManager.save_path = path
	check(
		AlchemyManager.restore_snapshot(original), "Collection restores without a second shop store"
	)
	ShopManager.close_shop()
	check(not InteractionHandler.is_blocked(), "Closing shop restores interaction")
	ShopManager.shop_ui.queue_free()
	world.queue_free()
	await pause()
	print("Current shop checks passed: ", checks)
	get_tree().quit()
