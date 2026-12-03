extends SceneTree
const Catalog = preload("res://Scripts/Content/CardCatalog.gd")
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

	check(catalog.load_catalog(), "Authored card Resources load")
	var library: CardLibrary = load("res://Resources/Cards/library.tres")

	check(library.cards.size() == 79, "Every active card has one reusable Resource")
	var rock: CardResource = load("res://Resources/Cards/rock.tres")

	check(catalog.source_card("rock") == rock, "World source resolves the authored card itself")
	check(catalog.card_resource("IT-001") == rock, "Battle and world refer to the same Resource")
	check(
		rock.name == "Rock" and rock.icon != null,
		"Card follows the original name/icon Resource design"
	)
	var rules := catalog.card_snapshots()

	rules[rock.id].rules = "Caller mutation"
	check(
		rock.rules_text != rules[rock.id].rules,
		"Boundary dictionaries cannot mutate authored content"
	)
	var first := catalog.sprite("butterfly")
	var second := catalog.sprite("butterfly")
	var position := second.region.position

	first.region.position += Vector2(64, 0)
	check(second.region.position == position, "Animated actors own independent atlas regions")
	check(first.atlas == second.atlas, "The immutable atlas remains shared")
	check(Assets.texture(rock.id) != null, "Card artwork loads independently of UI")
	var cached := Assets.texture(rock.id)

	check(cached == Assets.texture(rock.id), "Card artwork is cached")
	var candidate: CardResource = library.cards[3].duplicate(true)

	candidate.health += 2
	var edited := CardLibrary.new()

	edited.cards.assign([candidate])
	var editable := Catalog.new()

	check(editable.install(edited), "A new catalog can be authored entirely with Resources")
	check(
		editable.card_snapshots()[candidate.id].hp == candidate.health,
		"Resource stat edits reach battle data without JSON import"
	)
	check(
		library.cards[3].health != candidate.health,
		"Scene-local edits do not mutate shared content"
	)
	var invalid := CardLibrary.new()

	invalid.cards.assign([rock, rock])
	var before := catalog.card_snapshots()

	check(not catalog.install(invalid), "Duplicate card IDs are rejected")
	check(catalog.card_snapshots() == before, "Rejected catalogs preserve installed content")
	candidate = rock.duplicate(true)
	candidate.collision_size = Vector2(1, -1)
	invalid.cards.assign([candidate])
	check(not catalog.install(invalid), "Invalid collision dimensions are rejected")
	candidate = rock.duplicate(true)
	candidate.rarity = "invalid"
	invalid.cards.assign([candidate])
	check(not catalog.install(invalid), "Unsupported card rarities are rejected")
	candidate = rock.duplicate(true)
	candidate.visual.region.position = Vector2(99999, 99999)
	invalid.cards.assign([candidate])
	check(not catalog.install(invalid), "Sprite regions outside the atlas are rejected")
	var actor = load("res://Scenes/World/Items/Rock.tscn").instantiate()

	actor.instance_id = "content/test/rock"
	root.add_child(actor)
	await process_frame
	check(actor.card_resource == rock, "World scene directly references the card Resource")
	check(actor.visual.texture != null, "Reusable actor binds its sprite")
	check(
		actor.get_node("Body/CollisionShape2D").shape.size == rock.collision_dimensions(32.0),
		"Actor collision follows the same Resource"
	)
	actor.show_action_bubble()
	check(
		actor.charge_feedback.icon != null and actor.progress_ring != null,
		"Charge feedback remains reusable"
	)
	actor.queue_free()
	await process_frame
	print("Card Resource, asset and actor checks passed: ", checks)
	quit()
