class_name HexBattleCardStatuses
extends RefCounted
## Presentation-only status descriptions; this service never changes battle state.
const TIMED := {
	"stunUntil": ["stun", "Stunned", "Cannot attack while stunned."],
	"tauntUntil": ["taunt", "Taunt", "Enemies must attack a creature with Taunt."],
	"reflectUntil":
	["reflect", "Reflect", "Reflects damage absorbed by Shield back to its source."],
	"noShieldUntil": ["no-shield", "Shield blocked", "Cannot gain Shield."],
	"zeroAttackUntil": ["zero-attack", "Attack suppressed", "Attack is reduced to zero."]
}
const STACK_DESCRIPTIONS := {
	"hearty": "Increases Turnip Shield and Turnip Seeds healing.",
	"scratch": "Cat Tree can consume a stack to ignore an enemy Spell targeting a friendly Cat.",
	"berry": "Sacrifice Redberry Bush to grant its lane partner this much Attack.",
	"inevitable": "Spend 3 to destroy Snail’s marked enemy."
}
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _keywords: Dictionary

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	keywords: Dictionary
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_keywords = keywords

func core(card: Dictionary) -> Array:
	if card.get("hp") == null:
		return []

	var result := []
	var turn: int = _match.data.turn

	if card.get("shield", 0) > 0:
		result.append(_status("shield", "Shield", "Absorbs incoming damage.", card.shield))

	var ward := _queries.ward_remaining(card)

	if ward > 0:
		result.append(
			_status("ward", "Ward", "Blocks this many hostile effects; does not refresh.", ward)
		)

	for property in TIMED:
		if card.get(property, -1) >= turn:
			var entry: Array = TIMED[property]

			result.append(_status(entry[0], entry[1], entry[2]))

	if card.get("burn") != null:
		result.append(
			_status("burn", "Burning", "Takes 2 damage at the start of its next owner turn.")
		)

	if card.get("invisibleUntil") != null:
		result.append(
			_status("invisible", "Invisible", "Cannot be directly targeted by attacks or effects.")
		)

	if card.get("amberUntil", -1) >= turn and card.get("stunUntil", -1) >= turn:
		result.append(_status("amber", "Amber protection", "Takes 1 less damage while stunned."))

	if card.get("control") != null:
		result.append(
			_status("control", "Controlled", "Temporarily controlled by the opposing player.")
		)

	if card.get("sacrificeAtEnd") != null:
		result.append(_status("sacrifice", "Doomed", "Will be sacrificed at the end of the turn."))

	if card.get("enraptureDue") != null:
		result.append(
			_status(
				"delayed-stun", "Enraptured", "Will be stunned at the start of its next owner turn."
			)
		)

	if card.get("scars", 0) > 0:
		result.append(_status("scars", "Scarred", "Maximum HP reduced.", card.scars))

	var attack: int = card.get("attackBonus", 0)
	var health := 0

	for modifier in card.get("mods", []):
		if modifier.until >= turn:
			attack += int(modifier.get("attack", 0))
			health += int(modifier.get("maxHp", 0))

	if attack != 0:
		result.append(
			_status("attack", "Attack modifier", "Current bonus or penalty to Attack.", attack)
		)

	if health != 0:
		result.append(
			_status("health", "Health modifier", "Current bonus or penalty to maximum HP.", health)
		)

	var grants := {}

	for grant in card.get("grants", []):
		if grant.until >= turn:
			grants[grant.id] = maxi(int(grants.get(grant.id, 0)), int(grant.get("value", 1)))

	for id in grants:
		var name: String = id.replace("-", " ").capitalize()
		var description: String = _keywords.get(id, {}).get(
			"description", "Temporarily granted ability."
		)

		result.append(
			_status("grant-" + id, name, description, grants[id] if grants[id] > 1 else 0)
		)

	return result

func active(card: Dictionary, statuses: Array) -> void:
	if _catalog.is_type(card, "Creature"):
		_unit_statuses(card, statuses)

	for name in card.get("itemStacks", {}):
		var value: int = card.itemStacks[name]

		if value > 0:
			statuses.append(
				{
					"id": "stack-" + name,
					"name": "RIP" if name == "rip" else name.capitalize(),
					"value": value,
					"description":
					STACK_DESCRIPTIONS.get(name, "Consume three stacks to draw a card.")
				}
			)

	if card.get("townCatnipDue") != null:
		statuses.append(
			{
				"id": "catnip",
				"name": "Catnip",
				"value": 0,
				"description": "Will gain Stun at end of turn."
			}
		)

	_append_mark(card, statuses)

func _unit_statuses(card: Dictionary, statuses: Array) -> void:
	var sleep := _queries.sleep_remaining(card)

	if sleep > 0:
		statuses.append(
			{
				"id": "sleep",
				"name": "Sleep",
				"value": sleep,
				"description": "Cannot attack; wakes on HP damage."
			}
		)

	var webbed := _queries.units(1 - int(card.owner)).any(
		func(unit):
			return (
				_catalog.has_behavior(unit, "orb-weaver")
				and _queries.lane(unit.slot) == _queries.lane(card.slot)
			)
	)

	if webbed:
		statuses.append(
			{
				"id": "web",
				"name": "Webbed lane",
				"value": 0,
				"description": "Can attack only the opposing lane."
			}
		)

	var gear := _queries.gear(card)

	if not gear.is_empty():
		statuses.append(
			{
				"id": "gear",
				"name": "Gear",
				"value": gear.size(),
				"description": ", ".join(gear.map(_queries.name_of))
			}
		)

	if card.get("itemRecycled", false):
		statuses.append(
			{
				"id": "recycle",
				"name": "Recycled",
				"value": 0,
				"description": "Removed from the game when this unit leaves play."
			}
		)

	if _catalog.has_behavior(card, "tarantula"):
		statuses.append(
			{
				"id": "large",
				"name": "Large",
				"value": 0,
				"description": "Occupies its friendly lane."
			}
		)

	if _catalog.has_behavior(card, "black-fly"):
		statuses.append(
			{
				"id": "expendable",
				"name": "Expendable",
				"value": 0,
				"description": "Does not count as a Loss."
			}
		)

func _append_mark(card: Dictionary, statuses: Array) -> void:
	if _catalog.has_behavior(card, "snail"):
		var marked = _queries.unit(card.get("shoreMark", ""))

		if marked != null:
			statuses.append(
				{
					"id": "shore-mark",
					"name": "Marked: " + _queries.name_of(marked),
					"value": 0,
					"description": "This is Snail’s selected enemy for its Inevitable ability."
				}
			)

func _status(id: String, name: String, description: String, amount := 0) -> Dictionary:
	return {"id": id, "name": name, "description": description, "amount": amount}
