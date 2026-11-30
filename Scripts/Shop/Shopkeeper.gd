class_name Shopkeeper
extends Interactable

func _on_interact() -> void:
	if AlchemyManager.legacy_catalog_enabled:
		ShopManager.open_shop()
	else:
		load("res://Scripts/World/WorldConversations.gd").request()
