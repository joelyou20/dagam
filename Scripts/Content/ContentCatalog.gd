extends RefCounted
const MANIFEST := "res://Resources/Content/catalog.tres"
const CARD_FIELDS := [
	"id",
	"name",
	"rarity",
	"card_type",
	"subtype",
	"rules",
	"item_id",
	"battle_behavior",
	"attack",
	"hp",
	"unit_types",
	"keywords"
]
const ITEM_FIELDS := [
	"id",
	"name",
	"card_id",
	"sprite",
	"height",
	"footprint",
	"solid",
	"collision_size",
	"ground_sprite",
	"interaction_priority",
	"interaction_bias"
]
var errors: Array[String] = []
var _cards: Dictionary = {}
var _items: Dictionary = {}
var _sprites: Array[ItemSpriteDefinition] = []

func load_catalog(path := MANIFEST) -> bool:
	var manifest = load(path)

	if not manifest is AlchemyCatalogDefinition:
		errors.assign(["Expected AlchemyCatalogDefinition at " + path])

		return false

	return install(manifest)

func install(manifest: AlchemyCatalogDefinition) -> bool:
	var cards := {}
	var items := {}

	errors.clear()

	for card in manifest.cards:
		if card == null or not _valid_card(card.snapshot()) or cards.has(card.id):
			errors.append("Missing or duplicate card ID")
		else:
			cards[card.id] = card.duplicate(true)

	for item in manifest.items:
		if item == null or item.id.is_empty() or items.has(item.id):
			errors.append("Missing or duplicate item ID")
		elif (
			not _valid_item(item.snapshot(), manifest.sprites.size())
			or not cards.has(item.card_id)
			or item.visual == null
			or item.visual.atlas == null
		):
			errors.append("Invalid card or visual reference for " + item.id)
		elif cards[item.card_id].item_id != item.id:
			errors.append("Card/item mapping mismatch for " + item.id)
		else:
			items[item.id] = _copy_item(item)

	if not errors.is_empty() or cards.size() != items.size():
		if errors.is_empty():
			errors.append("Every card must have exactly one world item")

		return false

	_cards = cards
	_items = items
	_sprites.assign(manifest.sprites.map(func(value): return value.copy()))

	return true

func card_snapshots() -> Dictionary:
	var result := {}

	for id in _cards:
		result[id] = _cards[id].snapshot()

	return result

func item_snapshots() -> Dictionary:
	var result := {}

	for id in _items:
		result[id] = _items[id].snapshot()

	return result

func card_for_item(id: String) -> Dictionary:
	return _cards[_items[id].card_id].snapshot() if _items.has(id) else {}

func item_definition(id: String) -> AlchemyWorldItemDefinition:
	return _copy_item(_items[id]) if _items.has(id) else null

func sprite_definition(id: String) -> ItemSpriteDefinition:
	return _items[id].visual.copy() if _items.has(id) else null

func sprite_at(index: int) -> ItemSpriteDefinition:
	return _sprites[index].copy() if index >= 0 and index < _sprites.size() else null

func sprite(id: String) -> AtlasTexture:
	var definition := sprite_definition(id)

	return definition.texture() if definition != null else null

func import_data(data: Variant, atlas: Texture2D) -> AlchemyCatalogDefinition:
	errors.clear()

	if (
		not data is Dictionary
		or not data.get("cards") is Array
		or not data.get("items") is Array
		or atlas == null
	):
		errors.append("Catalog requires cards, items and a sprite atlas")

		return null

	var result := AlchemyCatalogDefinition.new()
	var atlas_image := atlas.get_image()
	var cell := atlas.get_width() / 4

	for index in range((atlas.get_height() / cell) * 4):
		var visual := ItemSpriteDefinition.new()

		visual.resource_scene_unique_id = "Sprite_%03d" % index
		visual.atlas = atlas
		visual.region = Rect2((index % 4) * cell, (index / 4) * cell, cell, cell)
		visual.used_rect = atlas_image.get_region(visual.region).get_used_rect()
		result.sprites.append(visual)

	for source in data.cards:
		if not _valid_card(source):
			errors.append("Invalid card definition: " + str(source))

			return null

		result.cards.append(_import_card(source))

	for source in data.items:
		if not _valid_item(source, result.sprites.size()):
			errors.append("Invalid item definition: " + str(source))

			return null

		result.items.append(_import_item(source, result.sprites))

	return result if install(result) else null

func _import_card(source: Dictionary) -> AlchemyCardDefinition:
	var card := AlchemyCardDefinition.new()

	card.resource_scene_unique_id = "Card_" + source.id.replace("-", "_")
	card.id = source.id
	card.display_name = source.name
	card.rarity = source.rarity
	card.card_type = source.card_type
	card.subtype = source.subtype
	card.rules_text = source.rules
	card.item_id = source.item_id
	card.battle_behavior = source.get("battle_behavior", "")
	card.attack = source.get("attack", 0)
	card.health = source.get("hp", 0)
	card.unit_types.assign(source.unit_types)
	card.keywords.assign(source.keywords.duplicate(true))
	card.properties = source.duplicate(true)

	for field in CARD_FIELDS:
		card.properties.erase(field)

	return card

func _import_item(
	source: Dictionary, sprites: Array[ItemSpriteDefinition]
) -> AlchemyWorldItemDefinition:
	var item := AlchemyWorldItemDefinition.new()

	item.resource_scene_unique_id = "Item_" + source.id.replace("-", "_")
	item.id = source.id
	item.display_name = source.name
	item.card_id = source.card_id
	item.sprite_index = source.sprite
	item.visual = sprites[source.sprite]
	item.height = source.height
	item.footprint = Vector2i(source.footprint[0], source.footprint[1])
	item.solid = source.get("solid", false)
	item.ground_sprite = source.get("ground_sprite", false)
	item.interaction_priority = source.get("interaction_priority", 3)
	item.interaction_bias = source.get("interaction_bias", 0.1)

	if source.has("collision_size"):
		item.collision_size = Vector3(
			source.collision_size[0], source.collision_size[1], source.collision_size[2]
		)

	item.properties = source.duplicate(true)

	for field in ITEM_FIELDS:
		item.properties.erase(field)

	return item

func _valid_card(source: Variant) -> bool:
	if not source is Dictionary:
		return false

	for field in ["id", "name", "rarity", "card_type", "subtype", "rules", "item_id"]:
		if not source.get(field) is String:
			return false

	if (
		source.id.is_empty()
		or source.name.is_empty()
		or not source.get("unit_types") is Array
		or not source.get("keywords") is Array
	):
		return false

	if (
		not source.unit_types.all(func(value): return value is String)
		or not source.keywords.all(
			func(value): return value is Dictionary and value.get("id") is String
		)
	):
		return false

	return (
		source.card_type != "Unit"
		or (_integer(source.get("attack"), 0) and _integer(source.get("hp"), 1))
	)

func _valid_item(source: Variant, sprite_count: int) -> bool:
	if not source is Dictionary:
		return false

	for field in ["id", "name", "card_id"]:
		if not source.get(field) is String or source[field].is_empty():
			return false

	if (
		not _integer(source.get("sprite"), 0)
		or source.sprite >= sprite_count
		or not _number(source.get("height"))
		or source.height <= 0
	):
		return false

	var size = source.get("footprint")

	if (
		not size is Array
		or size.size() != 2
		or not size.all(func(value): return _integer(value, 1))
	):
		return false

	var collision = source.get("collision_size", [1, 1, 1])

	return (
		_valid_item_options(source)
		and collision is Array
		and collision.size() == 3
		and collision.all(func(value): return _number(value) and value > 0)
	)

func _integer(value: Variant, minimum: int) -> bool:
	return _number(value) and value >= minimum and float(value) == floorf(float(value))

func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))

func _copy_item(source: AlchemyWorldItemDefinition) -> AlchemyWorldItemDefinition:
	var result: AlchemyWorldItemDefinition = source.duplicate(false)

	result.visual = source.visual.copy()
	result.properties = source.properties.duplicate(true)

	return result

func _valid_card_options(source: Dictionary) -> bool:
	return (
		source.card_type in ["Unit", "Spell", "Trinket", "Gear", "Battlefield"]
		and source.rarity in ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
		and source.get("battle_behavior", "") is String
	)

func _valid_item_options(source: Dictionary) -> bool:
	return (
		["solid", "ground_sprite", "blocks_placement"].all(
			func(key): return source.get(key, false) is bool
		)
		and source.get("tool", "") in ["", "till"]
		and _integer(source.get("interaction_priority", 3), 0)
		and _number(source.get("interaction_bias", 0.1))
		and _integer(source.get("stamina_restore", 0), 0)
	)

func _valid_sprite(value: Variant) -> bool:
	return (
		value is ItemSpriteDefinition
		and value.atlas != null
		and value.region.size.x > 0
		and value.region.size.y > 0
		and Rect2(Vector2.ZERO, value.atlas.get_size()).encloses(value.region)
		and value.used_rect.size.x >= 0
		and value.used_rect.size.y >= 0
	)
