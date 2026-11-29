class_name Shopkeeper
extends Interactable

func _on_interact() -> void:
	if AlchemyManager.legacy_catalog_enabled:
		ShopManager.open_shop()
	else:
		FarmUI.open("request")
