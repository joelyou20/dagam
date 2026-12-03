extends SceneTree
const Catalog = preload("res://Scripts/Content/ContentCatalog.gd")
const Assets = preload("res://Scripts/Content/CardAssets.gd")
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1

	if not condition:
		push_error(message)
		quit(1)
		assert(condition, message)

func run() -> void:
	var catalog := Catalog.new()

	check(catalog.load_catalog(), "Saved typed catalog loads")
	var manifest = load("res://Resources/Content/catalog.tres")

	check(manifest is AlchemyCatalogDefinition, "Catalog is an inspectable custom Resource")
	check(
		manifest.cards.size() == 79 and manifest.items.size() == 79,
		"All authored definitions are exported"
	)
	check(manifest.cards[0] is AlchemyCardDefinition, "Cards have a typed definition contract")
	var source = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Alchemy/catalog.json")
	)
	var importer := Catalog.new()

	check(
		importer.import_data(source, load("res://Assets/Sprites/MeadowPixel/items.png")) != null,
		"Authoritative source validates"
	)
	check(
		importer.card_snapshots() == catalog.card_snapshots(),
		"Exported card definitions match source"
	)
	check(
		importer.item_snapshots() == catalog.item_snapshots(),
		"Exported world definitions match source"
	)

	var cards := catalog.card_snapshots()

	cards["IT-001"].rules = "Mutated by caller"
	check(
		catalog.card_for_item("rock").rules != cards["IT-001"].rules,
		"Public snapshots cannot mutate definitions"
	)
	var item := catalog.item_definition("rock")

	item.display_name = "Changed"
	item.visual.region.position = Vector2(999, 999)
	check(
		catalog.item_definition("rock").display_name == "Rock",
		"Returned definitions are isolated copies"
	)
	check(
		catalog.sprite_definition("rock").region.position != Vector2(999, 999),
		"Sprite copies do not mutate catalog"
	)
	var first := catalog.sprite("butterfly")
	var second := catalog.sprite("butterfly")
	var position := second.region.position

	first.region.position += Vector2(64, 0)
	check(second.region.position == position, "Animated actors own independent atlas regions")
	check(first.atlas == second.atlas, "Immutable source texture stays shared")
	check(Assets.texture("IT-001") != null, "Asset service loads card art without a Button")
	var cached_card := Assets.texture("IT-001")

	check(cached_card == Assets.texture("IT-001"), "Asset service reuses decoded textures")

	var before := catalog.card_snapshots()
	var invalid: Dictionary = source.duplicate(true)

	invalid.cards[1].id = invalid.cards[0].id
	check(catalog.import_data(invalid, first.atlas) == null, "Duplicate card IDs are rejected")
	check(catalog.card_snapshots() == before, "Failed import preserves installed catalog")
	invalid = source.duplicate(true)
	invalid.items[0].sprite = 99999
	check(
		catalog.import_data(invalid, first.atlas) == null,
		"Out-of-range sprite references are rejected"
	)
	invalid = source.duplicate(true)
	invalid.items[0].card_id = "missing"
	check(
		catalog.import_data(invalid, first.atlas) == null,
		"Broken item/card references are rejected"
	)
	invalid = source.duplicate(true)
	invalid.items[0].collision_size = [1, -1]
	check(
		catalog.import_data(invalid, first.atlas) == null,
		"Invalid collider dimensions are rejected"
	)

	var actor = load("res://Scenes/World/AlchemyItem.tscn").instantiate()

	actor.instance_id = "content/test/rock"
	root.add_child(actor)
	await process_frame
	check(actor.visual.texture != null, "Reusable actor scene binds its visual component")
	check(
		actor.has_node("Area2D") and actor.has_node("Body/CollisionShape2D"),
		"Actor composes sensor and collider components"
	)
	check(
		(
			actor.get_node("Body/CollisionShape2D").shape.size
			== catalog.item_definition("rock").collision_dimensions(
				load("res://Scripts/World/WorldGrid.gd").CELL_SIZE
			)
		),
		"Actor collider follows definition"
	)
	actor.show_action_bubble()
	check(
		actor.charge_feedback.icon != null and actor.progress_ring != null,
		"Charge presentation component is reusable"
	)
	actor.queue_free()
	await process_frame
	print("Typed content, asset isolation and actor composition checks passed: ", checks)
	quit()
