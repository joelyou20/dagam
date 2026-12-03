extends RefCounted
const VISIBLE_FIELDS := [
	"uid",
	"id",
	"owner",
	"originalOwner",
	"slot",
	"hp",
	"maxHp",
	"shield",
	"attackBonus",
	"mods",
	"spent",
	"summoned",
	"itemRecycled",
	"wardRemaining",
	"townWardGear",
	"itemSleep",
	"grants",
	"scars",
	"stunUntil",
	"eq",
	"itemGear",
	"itemStacks",
	"shoreMark",
	"shoreMarkPending",
	"sacrificeAtEnd",
	"itemFlowerCount",
	"townCatnipDue",
	"townCountedTurn",
	"itemGarbageTurn",
	"shoreUsed",
	"burn",
	"reflectUntil",
	"tauntUntil",
	"noShieldUntil",
	"tempShield",
	"tempShieldUntil",
	"invisibleUntil",
	"lastSource",
]

static func project(game: Dictionary) -> Dictionary:
	return {
		"seed": game.seed,
		"serial": game.serial,
		"pressurePlates": game.get("itemPlates", [[], []]),
		"lilyPads": game.get("shoreLilyPads", [[], []]),
		"townSpells": game.get("townSpells"),
		"phase": game.phase,
		"winner": game.winner,
		"active": game.active,
		"turn": game.turn,
		"players": game.players.map(_project_player),
		"fx": game.fx,
		"log": game.log,
		"choice": _project_choice(game.choice),
		"tasks": game.tasks.map(func(task): return task.kind),
		"stack": game.stack.map(_project_frame)
	}

static func _project_player(player: Dictionary) -> Dictionary:
	var result := {"losses": player.losses, "exposure": player.exposure, "turns": player.turns}

	for zone in ["hand", "deck", "board", "artifacts", "discard", "exile"]:
		result[zone] = player.get(zone, []).map(_project_card)

	return result

static func _project_card(card: Variant) -> Variant:
	if card == null:
		return null

	var result := {}

	for key in VISIBLE_FIELDS:
		if card.has(key):
			result[key] = card[key]

	if card.get("eq") != null:
		result.eq = _project_card(card.eq)

	if card.has("itemGear"):
		result.itemGear = card.itemGear.map(_project_card)

	return result

static func differences(actual: Dictionary, expected: Dictionary) -> String:
	var keys := actual.keys()

	for key in expected:
		if not keys.has(key):
			keys.append(key)

	return str(keys.filter(func(key): return actual.get(key) != expected.get(key)))

static func _project_frame(frame: Dictionary) -> Dictionary:
	return {"event": frame.event, "priority": frame.priority, "passes": frame.passes}

static func _project_choice(choice: Variant) -> Variant:
	if choice == null:
		return null

	return {
		"player": choice.player,
		"required": choice.required,
		"options": choice.options.map(_project_option)
	}

static func _project_option(option: Dictionary) -> Dictionary:
	var task: Dictionary = option.get("task", option)

	return {
		"preview": option.get("preview"),
		"kind": task.kind,
		"op": task.get("op"),
		"target": task.get("target", task.get("uid", task.get("take", task.get("discard")))),
		"slot": task.get("slot")
	}

static func recorded_projection(value: Dictionary) -> Dictionary:
	var result: Dictionary = value.duplicate(true)

	if result.choice != null:
		result.choice.erase("label")

		for option in result.choice.options:
			option.erase("label")

	result.tasks = result.tasks.map(
		func(kind): return "effect" if kind in ["item", "town", "shore"] else kind
	)

	return result
