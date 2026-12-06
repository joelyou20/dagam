extends SceneTree
const Fixture = preload("res://Tests/Hex/Native/support/BattleFixture.gd")
const SourceCatalog = preload("res://Scripts/Content/CardCatalog.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var source := SourceCatalog.new()

	check(source.load_catalog(), "Authored cards validate")
	var cards: Array = source.card_snapshots().values()
	var stack_source: Dictionary = source.card_snapshots()["IT-054"].duplicate(true)

	stack_source.id = "TEST-STACK"
	stack_source.item_id = "custom-stack-source"
	stack_source.name = "Independent stack observer"
	stack_source.card_type = "Trinket"
	stack_source.effects = [_effect(CardEffect.Kind.HEAL_ON_STACK, 2, "charge")]
	cards.append(stack_source)
	var ambusher: Dictionary = source.card_snapshots()["IT-008"].duplicate(true)

	ambusher.id = "TEST-AMBUSH"
	ambusher.item_id = "custom-ambusher"
	ambusher.name = "Independent ambusher"
	ambusher.effects = [_effect(CardEffect.Kind.AMBUSH)]
	cards.append(ambusher)
	var spell: Dictionary = source.card_snapshots()["IT-001"].duplicate(true)

	spell.id = "TEST-SPELL"
	spell.item_id = "custom-spell"
	spell.name = "Damage then draw"
	spell.effects = [_effect(CardEffect.Kind.DAMAGE, 2), _effect(CardEffect.Kind.DRAW, 1)]
	cards.append(spell)
	# An old source loses the behavior when its Resource no longer declares it.

	for card in cards:
		if card.id == "IT-054":
			card.effects = []

	var catalog := HexBattleCardCatalog.new()

	check(catalog.install(cards), "Custom effect assignments install")
	var table := Fixture.empty()

	check(
		table.initialize(table.match_state.snapshot(), catalog), "Table composes custom cards_by_id"
	)
	var ally := Fixture.unit(table, "oak")
	var enemy := Fixture.unit(table, "oak", 1)

	ally.hp = 1
	enemy.hp = 1
	var original := Fixture.card(table, "turnip-seeds")

	table.match_state.data.players[0].artifacts[0] = original
	table.resolution.notify("add_stack", {"unit": ally, "name": "hearty"})
	check(ally.hp == 1, "Card identity does not supply a removed effect")
	var observer := Fixture.card(table, "custom-stack-source")

	table.match_state.data.players[0].artifacts[0] = observer
	table.resolution.notify("add_stack", {"unit": ally, "name": "charge"})
	check(ally.hp == 3, "Assigned effect responds to configured stack")
	table.resolution.notify("add_stack", {"unit": ally, "name": "charge"})
	check(ally.hp == 6, "Healing scales with the current stack count and respects max HP")
	table.resolution.notify("add_stack", {"unit": enemy, "name": "charge"})
	check(enemy.hp == 1, "Observer applies only to its owner's units")
	var response := {"event": {"kind": "combatStart", "actor": 1}}

	check(
		(
			(
				table
				. legality
				. ambush_options(Fixture.card(table, "custom-ambusher"), 0, response)
				. size()
			)
			== 5
		),
		"Ambush comes from assigned effect"
	)
	check(
		table.legality.ambush_options(Fixture.card(table, "oak"), 0, response).is_empty(),
		"Units without Ambush do not react"
	)
	var played := Fixture.card(table, "custom-spell")

	table.match_state.data.players[0].hand.append(played)
	table.match_state.data.players[0].deck.append(Fixture.card(table, "rock"))
	enemy.hp = 6
	var options := table.actions.play_options(0, played)

	check(
		options.size() == 1 and options[0].target == enemy.uid,
		"Composed spell retains valid targeted options"
	)
	check(table.actions.play(0, played.uid, 0), "Composed spell plays")
	check(enemy.hp == 4, "First effect deals configured damage")
	check(table.match_state.data.players[0].hand.size() == 1, "Second effect draws a card")
	check(table.resolution.error.is_empty(), "Composed resolution has no unhandled tasks")
	var invalid := cards.duplicate(true)

	invalid[0].effects = [_effect(-1)]
	check(not catalog.install(invalid), "Invalid effect enum is rejected")
	check(catalog.contains("TEST-SPELL"), "Rejected cards_by_id preserve the usable catalog")
	check(
		not CardEffect.valid_data(_effect(CardEffect.Kind.HEAL_ON_STACK)),
		"Missing required stack configuration is rejected"
	)

	_check_axe()
	_check_ladder()

	for failure in failures:
		push_error(failure)

	print("Resource effect composition: %d checks; %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _check_axe() -> void:
	var table := Fixture.empty("combat")
	var ally := Fixture.unit(table, "oak")
	var enemy := Fixture.unit(table, "oak", 1)

	ally.itemGear = [Fixture.card(table, "axe")]
	enemy.shield = 6
	enemy.tempShield = 2
	enemy.tempShieldUntil = table.match_state.data.turn
	var enemy_hp: int = enemy.hp

	table.damage.damage([{"source": ally, "target": enemy.uid, "amount": 1}])
	check(enemy.hp == enemy_hp and enemy.shield == 5, "Axe leaves spell damage to Shield")
	table.damage.damage([{"source": ally, "target": enemy.uid, "amount": 0, "combat": true}])
	check(enemy.hp == enemy_hp and enemy.shield == 5, "Axe needs a damaging combat hit")
	table.damage.damage([{"source": ally, "target": enemy.uid, "amount": 2, "combat": true}])
	check(enemy.hp == enemy_hp - 2 and enemy.shield == 0, "Axe strips all Shield before damage")
	check(not enemy.has("tempShield"), "Stripping Shield also clears temporary Shield bookkeeping")

func _check_ladder() -> void:
	for hit_kind in ["none", "spell", "absorbed", "dealt", "taken"]:
		var table := Fixture.empty("post")
		var ally := Fixture.unit(table, "oak")
		var enemy := Fixture.unit(table, "oak", 1)
		var player: Dictionary = table.match_state.data.players[0]

		player.artifacts[0] = Fixture.card(table, "ladder")
		player.deck.append(Fixture.card(table, "rock"))
		table.match_state.data.players[1].artifacts[0] = Fixture.card(table, "ladder", 1)
		table.match_state.data.players[1].deck.append(Fixture.card(table, "rock", 1))

		if hit_kind != "none":
			if hit_kind == "absorbed":
				enemy.shield = 2

			var source: Dictionary = enemy if hit_kind == "taken" else ally
			var target: Dictionary = ally if hit_kind == "taken" else enemy

			table.damage.damage(
				[
					{
						"source": source,
						"target": target.uid,
						"amount": 1,
						"combat": hit_kind != "spell"
					}
				]
			)

		var loaded := HexBattleTable.new()

		check(loaded.initialize(table.match_state.snapshot()), "Resume a turn with Ladder")
		check(loaded.turns.next_phase(0), "Ladder resolves through the normal end-turn phase")
		var players: Array = loaded.match_state.data.players

		check(
			players[0].hand.size() == int(hit_kind in ["none", "spell", "absorbed"]),
			"Ladder end-turn draw for " + hit_kind
		)
		check(players[1].hand.size() == 1, "Opponent draws only their normal turn card")

func _effect(kind: int, amount := 1, stack := "") -> Dictionary:
	return {"kind": kind, "amount": amount, "stack_name": stack, "unit_type": "", "card_id": ""}

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures.append(message)
