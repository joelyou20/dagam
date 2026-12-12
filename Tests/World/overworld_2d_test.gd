extends Node
var world: Node2D
var player: CharacterBody2D
var checks := 0

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func frames() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

func run() -> void:
	CardManager.save_path = "user://overworld-2d.json"
	check(CardManager.load_collection({}, false), "Fresh 2D collection initializes")
	check(CardManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	world = load("res://Tests/World/Fixtures/MeadowTestWorld.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(1.2).timeout
	player = PlayerManager.get_player_node()
	var map: ZoneController = SceneManager.current_scene

	check(player != null, "Player uses CharacterBody2D")
	check(map.terrain is TileMapLayer, "Terrain is an editable TileMapLayer")
	check(map.terrain.get_used_cells().size() == 48 * 36, "Authored ground survives scene loading")
	check(
		map.find_children("*", "Node3D", true, false).is_empty(),
		"The overworld has no hidden 3D geometry"
	)
	check(
		map.get_node("Scenery/Pond/Bank/CollisionPolygon2D") is CollisionPolygon2D,
		"Pond collision is editable geometry"
	)
	check(
		map.get_node("GardenPuzzle/Wall_13_10") is StaticBody2D, "Walls are reusable saved scenes"
	)
	check(not map.can_enter(Vector2(1056, 560)), "Pond water blocks traversal")
	var rock: InscribableItem

	for child in map.get_node("Objects").get_children():
		if child.item_id == "rock":
			rock = child
			break

	check(
		rock != null and rock.visual.texture != null,
		"Authored objects resolve their sprite Resources"
	)
	var initial := CardManager.quantity("IT-001")
	var actor_id := rock.get_instance_id()
	var stamina: int = PlayerManager.player.stamina

	check(
		CardManager.inscribe(rock.instance_id, "rock").ok, "Studying a scene object grants its card"
	)
	check(CardManager.quantity("IT-001") == initial + 1, "Study grants exactly one card")
	check(
		rock.get_instance_id() == actor_id and rock.visible,
		"Studying preserves the authored source actor"
	)
	check(PlayerManager.player.stamina == stamina - 10, "Study spends stamina")
	check(
		not CardManager.inscribe(rock.instance_id, "rock").ok, "Studying a source twice is rejected"
	)
	var saved: Dictionary = GameStateManager.snapshot()

	check(saved.player_position is Vector2, "Save uses 2D player coordinates")
	check(
		GameStateManager.save_game_to_file("user://overworld-2d.dat"),
		"2D world snapshot validates and saves"
	)
	var original := player.global_position

	player.global_position += Vector2(32, 0)
	check(
		await GameStateManager.load_game_from_file("user://overworld-2d.dat"),
		"2D world snapshot loads"
	)
	check(player.global_position.is_equal_approx(original), "Load restores the player position")
	check(CardManager.quantity("IT-001") == initial + 1, "Load preserves collection state")
	check(
		await SceneManager.load_scene(
			"res://Scenes/Environments/PlayerHome.tscn", false, false, "PlayerSpawn"
		),
		"The authored house loads as a second 2D zone"
	)
	await frames()
	var house: ZoneController = SceneManager.current_scene

	check(house.can_enter(player.global_position), "House spawn is on walkable painted ground")
	check(
		house.get_node("Objects/HomeBed") is InscribableItem,
		"The house contains an editable bed instance"
	)
	check(
		await SceneManager.load_scene(
			"res://Scenes/Environments/MeadowTest.tscn", false, false, "HomeExit"
		),
		"Returning home restores the meadow zone"
	)
	await frames()
	check(
		player.global_position.is_equal_approx(
			SceneManager.current_scene.get_node("HomeExit").global_position
		),
		"A named return marker positions the player"
	)
	check(
		BattleManager.start_encounter(
			load("res://Resources/Encounters/meadow_rival.tres"), "overworld-test", 42
		),
		"2D world can enter the existing Battle battle"
	)
	await frames()
	check(
		not player.visible and BattleSessionManager.battle_ui.battle.stage.viewport != null,
		"Battle freezes the 2D world and retains the 3D board"
	)
	BattleSessionManager.session.request({"op": "concede"})
	BattleManager.end_battle()
	await frames()

	if is_instance_valid(DialogManager.dialog_ui):
		DialogManager.dialog_ui.hide_ui()

	check(player.visible and player.is_physics_processing(), "Battle return restores 2D controls")

	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://overworld-2d.png")

	if is_instance_valid(BattleSessionManager.battle_ui):
		BattleSessionManager.battle_ui.queue_free()

	world.queue_free()
	await get_tree().create_timer(0.5).timeout
	print("2D overworld integration checks passed: ", checks)
	get_tree().quit()
