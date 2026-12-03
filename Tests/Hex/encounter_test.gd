extends Node
var checks := 0

var world
var practice
var player
var original_position: Vector2
var original_scale: int
var xp: int
var enemy
var hex: HexBattleUI
var other
var encounter

func check(value: bool, message: String) -> bool:
	if not value:
		push_error(message)
		get_tree().quit(1)

		return false

	checks += 1

	return true

func frames():
	await get_tree().process_frame
	await get_tree().process_frame

func fixture(id: String) -> Enemy:
	var enemy := Enemy.new()

	enemy.id = id
	enemy.fled_reactivate_cooldown = 0.001
	enemy.encounter = EncounterData.new()
	var resource := EnemyResource.new()

	resource.name = "Encounter test"
	resource.xp_reward = 7
	enemy.encounter.enemies.append(resource)
	SceneManager.current_scene.add_child(enemy)
	BattleManager.last_battle_time = -100

	return enemy

func finish(winner: int):
	var saved: Dictionary = HexManager.session.request({"op": "save"}).game

	saved.winner = winner
	saved.phase = "over"
	check(
		HexManager.request({"op": "load", "game": saved}).get("ok", false), "Result fixture loads"
	)
	BattleManager.end_battle()
	await frames()

func _ready():
	AlchemyManager.legacy_catalog_enabled = true
	call_deferred("run")

func run() -> void:
	for phase in [start_encounter, verify_rendering, guard_active_encounter, resolve_victory]:
		if not await phase.call():
			return

func start_encounter() -> bool:
	world = load("res://Scenes/Root.tscn").instantiate()

	get_tree().root.add_child(world)
	get_tree().current_scene = world

	for i in range(12):
		await get_tree().process_frame

	HexManager.ensure_match()
	HexManager.session.request({"op": "new", "seed": 123})
	practice = HexManager.save_hex()
	var original_scene = SceneManager.current_scene

	player = PlayerManager.get_player_node()
	original_position = player.global_position
	original_scale = get_window().content_scale_mode
	xp = PlayerManager.player.experience
	enemy = fixture("hex-victory-test")

	enemy._on_body_entered(player)
	await frames()
	hex = HexManager.battle_ui

	if not check(
		HexManager.is_encounter() and BattleManager.hex_encounter_active,
		"World collision did not start Hex"
	):
		return false

	if not check(
		SceneManager.current_scene == original_scene and BattleManager.battle_ui == null,
		"Encounter changed world or opened legacy battle UI"
	):
		return false

	if not check(
		not player.visible and not player.is_physics_processing() and player.collision_layer == 0,
		"World player not frozen"
	):
		return false

	await frames()

	if not check(
		hex.battle.board.size.x <= hex.battle.board.get_parent().size.x + 1,
		"Battlefield overflows horizontally"
	):
		return false

	var image = hex.battle.Card.art("IT-001").get_image()

	if not check(
		image.get_width() == 1024 and image.has_mipmaps(),
		"Full-size mipmapped card texture missing"
	):
		return false

	return true

func verify_rendering() -> bool:
	if not check(
		hex.visible and hex.battle.get_viewport() == get_viewport(),
		"Battle must use main viewport at native resolution"
	):
		return false

	if not check(
		get_window().content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"Hex should render UI at window resolution"
	):
		return false

	HexManager.request({"op": "new", "seed": 99})
	MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)
	MenuManager.hide_menu()

	if not check(
		hex.visible and HexManager.is_encounter(), "Menu/new-game bypassed active encounter"
	):
		return false

	if not check(
		UIManager.handle_cancel() and hex.battle.modal != null, "Escape must confirm encounter exit"
	):
		return false

	UIManager.handle_cancel()
	other = fixture("hex-other-test")

	EnemyManager.start_battle_from_enemy(other)

	if not check(
		EnemyManager.active_enemy_id == enemy.id and other.active,
		"Second enemy overwrote active encounter"
	):
		return false

	await finish(0)

	return true

func guard_active_encounter() -> bool:
	if not check(not is_instance_valid(enemy), "Victory did not remove defeated world enemy"):
		return false

	if not check(PlayerManager.player.experience == xp + 7, "Victory XP missing or duplicated"):
		return false

	if not check(
		not HexManager.is_encounter() and HexManager.save_hex().game.serial == practice.game.serial,
		"Practice match not restored"
	):
		return false

	if not check(
		(
			player.visible
			and player.is_physics_processing()
			and player.global_position == original_position
			and not InteractionHandler.is_blocked()
		),
		"World controls or position not restored"
	):
		return false

	if not check(
		get_window().content_scale_mode == original_scale, "RPG rendering mode not restored"
	):
		return false

	BattleManager.end_battle()

	return true

func resolve_victory() -> bool:
	if not check(PlayerManager.player.experience == xp + 7, "Repeated completion granted XP"):
		return false

	other.queue_free()

	for result in [1, -1]:
		var loser := fixture("hex-loss-test" + str(result))

		EnemyManager.start_battle_from_enemy(loser)
		await frames()
		await finish(result)
		await get_tree().create_timer(0.02).timeout

		if not check(
			is_instance_valid(loser) and loser.active and PlayerManager.player.experience == xp + 7,
			"Defeat/draw must keep enemy without XP"
		):
			return false

		loser.queue_free()

	var resumed = fixture("hex-save-test")

	EnemyManager.start_battle_from_enemy(resumed)
	await frames()
	encounter = HexManager.save_hex()

	HexManager.load_hex(practice)
	await frames()

	if not check(
		not BattleManager.hex_encounter_active, "Practice load retained encounter binding"
	):
		return false

	HexManager.load_hex(encounter)
	await frames()

	if not check(
		(
			HexManager.is_encounter()
			and EnemyManager.active_enemy_id == resumed.id
			and not player.visible
		),
		"Saved encounter did not rebind world enemy"
	):
		return false

	HexManager.load_hex({})
	await frames()

	if not check(
		not HexManager.is_encounter() and not BattleManager.hex_encounter_active,
		"Legacy save kept old encounter"
	):
		return false

	resumed.queue_free()
	print("Hex encounter and rendering checks passed: ", checks)

	if is_instance_valid(MenuManager.menu_ui):
		MenuManager.menu_ui.queue_free()

	HexManager.battle_ui.queue_free()
	world.queue_free()
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()

	return true
