extends SceneTree
var game
var checks := 0
var played: Dictionary = {}
var node: Node3D

func _initialize():
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)

		return false

	checks += 1

	return true

func frames():
	await process_frame
	await process_frame

func run():
	root.get_node("AlchemyManager").legacy_catalog_enabled = true
	game = load("res://Scenes/Hex/HexBattle.tscn").instantiate()
	root.add_child(game)
	await frames()
	game.set_battle_active(true)
	game.paused = false
	game._command({"op": "new", "seed": 42})
	game._command({"op": "coin", "call": "heads"})
	game._command({"op": "first", "side": 0 if game.engine.state.coin.winner == 0 else 1})
	await frames()

	for phase in [
		check_geometry,
		check_piles,
		check_draw,
		check_placement,
		check_portrait,
		check_mesh,
		check_hover,
		check_effects,
		check_resize,
		check_removal
	]:
		if not await phase.call():
			return

	game.set_battle_active(false)

	if not check(
		game.stage.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"Hidden arena must stop rendering"
	):
		return

	print("3D board, draw, placement, targeting and effect checks passed: ", checks)
	game.queue_free()
	await create_timer(0.5).timeout
	quit()

func check_geometry() -> bool:
	if not check(
		(
			game.stage.viewport.size.x >= game.stage.size.x * 1.49
			and game.stage.viewport.size.y >= game.stage.size.y * 1.49
		),
		"3D viewport must supersample the displayed resolution"
	):
		return false

	if not check(
		game.stage.position == Vector2.ZERO and game.stage.size == game.size,
		"Battlefield must fill the window behind the hand"
	):
		return false

	if not check(
		game.stage.camera.position.y > 0 and game.stage.camera.position.z > 0,
		"Camera must be angled above the board"
	):
		return false

	return true

func check_piles() -> bool:
	for pile in game.pile_controls.values():
		if not check(
			not pile.get_global_rect().intersects(game.controls.get_parent().get_global_rect()),
			"Turn button covers a pile"
		):
			return false

		if not check(
			is_equal_approx(pile.size.y / pile.size.x, 1.5), "Piles must keep portrait proportions"
		):
			return false

		var count = pile.get_children().filter(func(n): return n is Label)

		if not check(
			count.size() == 1 and count[0].text.is_valid_int(),
			"Pile label must show only the count"
		):
			return false

		var edge = game.stage.project(
			Vector3(6.95, 0.4, -2.8 if pile.get_meta("side") == 1 else 2.8)
		)

		if not check(pile.position.x > edge.x, "Pile is still inside the stone battlefield"):
			return false

	return true

func check_draw() -> bool:
	game.pile_controls["0-deck"].pressed.emit()

	if not check(is_instance_valid(game.card_picker), "Relocated deck does not open its viewer"):
		return false

	game._close()
	var draws = game.visual_effects.overlay.get_children().filter(
		func(n): return n is TextureRect and n != game.inspection
	)

	if not check(draws.size() == 5, "Opening hand must animate five cards from deck"):
		return false

	await create_timer(0.7).timeout

	if not check(
		draws.all(func(n): return not is_instance_valid(n)), "Draw ghosts were not cleaned up"
	):
		return false

	for side in [0, 1]:
		for slot in range(6):
			var rect = game.stage.slot_rect(side, slot)

			if not check(
				Rect2(Vector2.ZERO, game.stage.size).encloses(rect),
				"A creature slot lies outside the camera frame"
			):
				return false

	return true

func check_placement() -> bool:
	game._command({"op": "keep"})
	(
		game
		. engine
		. runtime
		. evaluate(
			"""(()=>{const g=Hex.dispatch({op:'save'}).game;
for(const p of g.players){p.planes=Array.from({length:6},()=>hexPlane(HEX_TERRAINS,0));}})()"""
		)
	)
	game.engine.request({"op": "view"})
	game._refresh()

	for i in range(50):
		if not game._ai_can_act():
			break

		game.ai_timer.stop()
		game._ai_tick()

	(
		game
		. engine
		. runtime
		. evaluate(
			"""(()=>{const g=Hex.dispatch({op:'save'}).game;
g.active=0;g.phase='pre';g.choice=null;g.stack=[];g.tasks=[];
for(const p of g.players){p.planes=Array.from({length:6},()=>hexPlane(HEX_TERRAINS,0));}})()"""
		)
	)
	game.engine.request({"op": "view"})
	game._refresh()
	played = {}

	for card in game.engine.state.players[0].hand:
		var options: Array = game.engine.state.handOptions.get(card.uid, [])

		if game._def(card.id).card_type == "Creature" and not options.is_empty():
			played = card
			game._drop(
				{"kind": "hand", "uid": card.uid},
				{"zone": "board", "side": 0, "slot": options[0].slot}
			)
			break

	if not check(not played.is_empty(), "No creature could be placed by drag destination"):
		return false

	node = game.stage.find_piece(played.uid)

	if not check(
		node != null and node.get_node("Visual/Art").mesh is ArrayMesh,
		"Played creature must become a textured 3D card"
	):
		return false

	await create_timer(0.6).timeout

	if not check(
		node.position.is_equal_approx(node.get_meta("home")),
		"Card placement did not settle on its slot"
	):
		return false

	return true

func check_portrait() -> bool:
	if not check(
		node.get_children().all(func(n): return not n is Label3D),
		"Card names/stats must not be rasterized as world-space labels"
	):
		return false

	if not check(game.stat_badges.has(played.uid), "Crisp combat stats missing"):
		return false

	var badges = game.stat_badges[played.uid]

	if not check(
		badges.get_node("Attack") is PanelContainer and badges.get_node("Health") is PanelContainer,
		"Attack/health circles missing"
	):
		return false

	if not check(
		node.get_node("Shadow").material_override is ShaderMaterial, "Card contact shadow missing"
	):
		return false

	var hit = game.positions[played.uid]

	if not check(
		hit._has_point(hit.size / 2) and not hit._has_point(Vector2(1, 1)),
		"Hex targeting includes rectangular corners"
	):
		return false

	return true

func check_mesh() -> bool:
	var vertices = node.get_node("Visual/Art").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

	if not check(
		(vertices[1] - vertices[0]).cross(vertices[2] - vertices[0]).y < 0,
		"Hex art must use Godot clockwise front faces"
	):
		return false

	return true

func check_hover() -> bool:
	var saved_home = node.position

	node.set_meta("ready", true)
	game.stage._process(0.2)
	var first_height = node.get_node("Visual").position.y

	game.stage._process(0.4)

	if not check(
		node.get_node("Visual").position.y != first_height and node.position == saved_home,
		"Hover must animate independently of placement/attack position"
	):
		return false

	node.set_meta("ready", false)
	game.stage._process(1.0)

	if not check(
		is_zero_approx(node.get_node("Visual").position.y), "Spent creature did not settle"
	):
		return false

	game._inspect(played)

	if not check(
		game.inspection is TextureRect and not game.inspection.explanation.visible,
		"Hover shows only the card until an effect tag is inspected"
	):
		return false

	if not check(
		game.inspection.texture.get_width() == 1024 and game.inspection.size.y >= game.size.y * 0.7,
		"Hover card must be large and use HD artwork"
	):
		return false

	game.inspection.visible = false

	if DisplayServer.get_name() != "headless":
		await create_timer(1.2).timeout
		root.get_texture().get_image().save_png("user://hex-3d-board.png")

	return true

func check_effects() -> bool:
	var serial = game.engine.state.players[0].board.filter(func(c): return c != null).size()

	game.stage.effects(
		[
			{"kind": "damage", "uid": played.uid, "amount": 2},
			{"kind": "heal", "uid": played.uid, "amount": 1}
		]
	)

	if not check(
		(
			(
				game
				. visual_effects
				. overlay
				. get_children()
				. filter(func(n): return n.has_meta("damage_number"))
				. size()
			)
			== 2
		),
		"Damage and healing should display together"
	):
		return false

	await create_timer(0.9).timeout

	if not check(
		(
			game
			. visual_effects
			. overlay
			. get_children()
			. filter(func(n): return n.has_meta("damage_number"))
			. is_empty()
		),
		"Floating damage labels leaked"
	):
		return false

	if not check(
		game.engine.state.players[0].board.filter(func(c): return c != null).size() == serial,
		"Presentation changed authoritative game state"
	):
		return false

	return true

func check_resize() -> bool:
	var old_size = root.size

	for dimensions in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = dimensions
		await frames()

		if not check(
			game.stage.size == game.size, "Resizing introduced a reserved battlefield gap"
		):
			return false

		if not check(
			game.stage.viewport.size.x >= game.stage.size.x * 1.49,
			"Resizing reduced render quality"
		):
			return false

		game._inspect(played)

		if not check(
			Rect2(Vector2.ZERO, game.size).encloses(game.inspection.get_rect()),
			"Hover card leaves resized window"
		):
			return false

	root.size = old_size
	await frames()

	return true

func check_removal() -> bool:
	var image_state = game.engine.state.duplicate(true)

	for slot in range(6):
		if (
			image_state.players[0].board[slot] != null
			and image_state.players[0].board[slot].uid == played.uid
		):
			image_state.players[0].board[slot] = null

	var retiring = game.stage.find_piece(played.uid)

	game.stage.sync(image_state)
	await create_timer(0.83).timeout

	if not check(
		is_instance_valid(retiring) and retiring.get_node("Visual/Art").transparency > 0,
		"Nested hex art did not fade on removal"
	):
		return false

	await create_timer(0.3).timeout

	if not check(not is_instance_valid(retiring), "Removed hex portrait leaked"):
		return false

	return true
