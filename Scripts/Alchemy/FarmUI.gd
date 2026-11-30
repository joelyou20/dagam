extends UIBase
var layout: VBoxContainer
var kind := ""
var index := 0
var object_id := ""
var placement: UIBase

func _ready() -> void:
	super._ready()
	var panel := PanelContainer.new()

	panel.name = "Panel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -280
	panel.offset_right = 280
	panel.offset_top = -300
	panel.offset_bottom = -25
	var style := StyleBoxFlat.new()

	style.bg_color = Color(0.05, 0.10, 0.08, 0.96)
	style.set_content_margin_all(22)
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	placement = load("res://Scripts/Alchemy/PlacementUI.gd").new()
	placement.name = "Placement"
	get_tree().root.add_child.call_deferred(placement)

func open(action: String, plot := 0, id := "") -> void:
	kind = action
	index = plot
	object_id = id
	refresh()
	show_ui()

func refresh(message := "") -> void:
	for child in layout.get_children():
		layout.remove_child(child)
		child.queue_free()

	if not message.is_empty():
		text(message)

	var farm: Dictionary = AlchemyManager.homestead.state

	match kind:
		"plot":
			plot_options(farm)
		"sleep":
			text("Your little farmhouse\nRest until tomorrow? Carrots take two nights to grow.")
			button("Sleep · Day %d → %d" % [farm.day, farm.day + 1], func(): act("sleep", true))
		"request":
			text(
				(
					"Mara · The town kitchen\nI promised everyone carrot soup. "
					+ "Three real carrots would save my evening. "
					+ "Please don't hand me cards—I can't put those in the pot!"
				)
			)

			if farm.request_done:
				text("That soup was a triumph. Thank you, farmer.")
			elif not farm.request_accepted:
				button("I'll bring three carrots · Reward: 3 seeds", func(): act("accept"))
			else:
				text(
					(
						"Physical carrots in your bag: %d / 3"
						% AlchemyManager.ledger.bag("carrot").size()
					)
				)
				button("Deliver three carrots", func(): act("deliver"))
		"carrot":
			text("A carrot\nKeep it for the kitchen, or discover its card definition?")
			button("Keep the physical carrot", take_carrot)
			button("Turn it into a card", capture_carrot)
		"plate":
			text(
				(
					"The gardener's gate\nThe gate closes when you step away. "
					+ "Materialize a rock onto the plate to hold it open."
				)
			)
			rock_options()
		"chest":
			text("An old gardener's chest")
			button("Open the chest", func(): act("puzzle"))
		"rival":
			text(
				(
					"Your rival\nLet's see what your collecting has taught you. "
					+ "I'll lend the cards you're missing for a practice duel. Your own cards stay yours."
				)
			)
			button("Practice with my collection and loaned cards", begin_duel)

	button("Leave", hide_ui)

func plot_options(farm: Dictionary) -> void:
	text("Carrot plot · %d seeds in your satchel" % farm.seeds)
	var plot: Dictionary = farm.plots[index]

	if plot.is_empty():
		button("Prepare the soil", func(): act("prepare"))
	elif not plot.has("planted"):
		button("Plant carrot · 1 seed", func(): act("plant"))
	elif AlchemyManager.homestead.ready(index):
		text("Ready to harvest. You will recover one seed to plant again.")
		button("Harvest a physical carrot", func(): act("harvest"))
		button("Harvest as a card", func(): act("harvest_card"))
	else:
		text("Growing · ready on day %d" % (plot.planted + 2))

func rock_options() -> void:
	var rocks: Array = AlchemyManager.ledger.objects.values().filter(
		func(object): return object.item == "rock" and object.state == "card"
	)

	if rocks.is_empty():
		text("Collect a rock, then materialize its card onto this plate.")

	for rock in rocks:
		button(
			"Place " + AlchemyManager.cards[rock.card].name + " as a Rock", func(): place(rock.id)
		)

func place(id: String) -> void:
	hide_ui()
	placement.begin(id)

func take_carrot() -> void:
	var result := AlchemyManager.take_physical(object_id, "carrot")

	if result.ok:
		hide_ui()
	else:
		refresh(result.message)

func capture_carrot() -> void:
	hide_ui()
	var result := AlchemyManager.transform(object_id, "carrot")

	if result.ok:
		AlchemyManager.state_restored.emit()
	else:
		open("carrot", 0, object_id)
		refresh(result.message)

func begin_duel() -> void:
	hide_ui()

	if not HexManager.training.start():
		open("rival")
		refresh("The practice table could not be opened. Your cards were kept.")

func act(action: String, close := false) -> void:
	var result := AlchemyManager.farm_action(action, index)

	if result.ok and close:
		hide_ui()
	else:
		refresh(result.get("message", "Done." if result.ok else "Try again."))

func text(value: String) -> void:
	var label := Label.new()

	label.text = value
	label.custom_minimum_size.x = 510
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(label)

func button(title: String, action: Callable) -> void:
	var control := Button.new()

	control.text = title
	control.custom_minimum_size.y = 32
	control.pressed.connect(action)
	layout.add_child(control)
