extends RefCounted

const Decks = preload("res://Scripts/Battle/CollectionDeck.gd")

static func snapshot(max_stamina: int, card_for_item: Callable) -> Dictionary:
	var defaults = Decks.new()

	var data := {
		"version": 8,
		"decks": defaults.save(),
		"quick_slots": ["", "IT-010", "", "", "", "", "", "", "", ""],
		"progress": {"day": 1, "serial": 0, "stamina": max_stamina, "food_restored": 0},
		"sprite_spawn_history": {"rolls": {}},
		"collection": {},
		"blank_cards": {},
		"inscribed_item_types": {},
		"consumed": {},
		"discoveries": {},
		"seen_items": {},
		"objects": {}
	}

	var seed_card: Dictionary = card_for_item.call("carrot-seeds")

	for index in range(6):
		var id := "starter/seed/%d" % index

		data.objects[id] = {
			"id": id,
			"item": "carrot-seeds",
			"state": "card",
			"card": seed_card.id,
			"position": [],
			"scene": ""
		}

	data.collection[seed_card.id] = 6
	data.discoveries["carrot-seeds"] = [seed_card.id]

	return data
