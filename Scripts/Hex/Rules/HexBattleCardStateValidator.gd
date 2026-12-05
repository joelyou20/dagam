class_name HexBattleCardStateValidator
extends RefCounted
## Instance identity and attachments are validated independently from presentation.
const Schema = preload("res://Scripts/Hex/Rules/HexBattleValueSchema.gd")
const NUMBERS := [
	"hp",
	"baseHp",
	"maxHp",
	"shield",
	"attackBonus",
	"playedTurn",
	"playedOwnerTurn",
	"wardRemaining",
	"stunUntil",
	"scars",
	"sacrificeAtEnd",
	"townCatnipDue",
	"townCountedTurn",
	"shoreUsed",
	"itemGarbageTurn",
	"itemFlowerCount",
	"noShieldUntil",
	"reflectUntil",
	"tauntUntil",
	"zeroAttackUntil",
	"tempShield",
	"tempShieldUntil",
	"invisibleUntil",
	"enraptureDue"
]
var error := ""
var _catalog: HexBattleCardCatalog
var _serial: int
var _seen: Dictionary = {}

func _init(catalog: HexBattleCardCatalog, serial: int) -> void:
	_catalog = catalog
	_serial = serial

func validate(card: Variant, unique := false) -> bool:
	if not _identity(card):
		return false

	if unique:
		if not _check(not _seen.has(card.uid), "Duplicate card instance UID: " + card.uid):
			return false

		_seen[card.uid] = true

	return (
		_numbers(card)
		and _flags(card)
		and _modifiers(card)
		and _unit_snapshot(card)
		and _attachments(card, unique)
	)

func _unit_snapshot(card: Dictionary) -> bool:
	if not _catalog.is_type(card, "Creature") or not card.has("hp"):
		return true

	return _check(
		(
			Schema.slot(card.get("slot"))
			and Schema.integer(card.get("maxHp"), 0)
			and Schema.integer(card.get("playedTurn"), 0)
		),
		"Incomplete unit snapshot"
	)

func active_unit(card: Dictionary, side: int, slot: int) -> bool:
	return _check(
		(
			_catalog.is_type(card, "Creature")
			and card.owner == side
			and card.get("slot") == slot
			and Schema.integer(card.get("hp"), 1)
			and Schema.integer(card.get("maxHp"), 1)
			and card.hp <= card.maxHp
			and card.get("mods") is Array
			and card.get("spent") is Dictionary
			and Schema.integer(card.get("playedTurn"), 0)
			and Schema.integer(card.get("playedOwnerTurn"), 0)
		),
		"Invalid active unit state"
	)

func _identity(card: Variant) -> bool:
	if not _check(
		(
			card is Dictionary
			and card.get("id") is String
			and _catalog.contains(card.id)
			and card.get("uid") is String
			and not card.uid.is_empty()
			and Schema.side(card.get("owner"))
		),
		"Invalid card identity or owner"
	):
		return false

	if (
		card.has("originalOwner")
		and not _check(Schema.side(card.originalOwner), "Invalid original owner")
	):
		return false

	if card.uid.begins_with("hc-") and card.uid.trim_prefix("hc-").is_valid_int():
		if not _check(int(card.uid.trim_prefix("hc-")) <= _serial, "Card UID exceeds match serial"):
			return false

	return true

func _numbers(card: Dictionary) -> bool:
	for key in NUMBERS:
		if card.has(key) and not _check(Schema.integer(card[key]), "Invalid card number: " + key):
			return false

	for key in ["shield", "wardRemaining", "scars"]:
		if not _check(card.get(key, 0) >= 0, "Negative protection or scar counter"):
			return false

	for key in ["spent", "itemStacks", "townWardGear"]:
		if not card.has(key):
			continue

		if not _check(card[key] is Dictionary, "Invalid card map: " + key):
			return false

		for value in card[key].values():
			if not _check(
				value is bool if key == "spent" else Schema.integer(value, 0),
				"Invalid card counter: " + key
			):
				return false

	return true

func _flags(card: Dictionary) -> bool:
	for key in ["summoned", "itemRecycled", "shoreMarkPending"]:
		if card.has(key) and not _check(card[key] is bool, "Invalid card flag: " + key):
			return false

	for key in ["lastSource", "shoreMark"]:
		if card.get(key) != null and not _check(card[key] is String, "Invalid unit reference"):
			return false

	if card.get("control") != null:
		var control = card.control

		if not _check(
			(
				control is Dictionary
				and Schema.side(control.get("owner"))
				and Schema.slot(control.get("slot"))
				and Schema.integer(control.get("until"), 0)
			),
			"Invalid temporary control"
		):
			return false

	for key in ["itemSleep", "burn"]:
		if card.get(key) == null:
			continue

		var expiry := "until" if key == "itemSleep" else "due"

		if not _check(
			card[key] is Dictionary and Schema.integer(card[key].get(expiry), 0), "Invalid " + key
		):
			return false

	return true

func _modifiers(card: Dictionary) -> bool:
	for key in ["mods", "grants"]:
		if not card.has(key):
			continue

		if not _check(card[key] is Array, "Invalid modifier list"):
			return false

		for modifier in card[key]:
			if not _check(_modifier(modifier, key == "grants"), "Invalid modifier"):
				return false

	return true

func _modifier(modifier: Variant, grant: bool) -> bool:
	if not modifier is Dictionary or not Schema.integer(modifier.get("until"), 0):
		return false

	if grant:
		return (
			modifier.get("id") is String
			and not modifier.id.is_empty()
			and Schema.integer(modifier.get("value", 1), 1)
		)

	return Schema.integer(modifier.get("attack", 0)) and Schema.integer(modifier.get("maxHp", 0))

func _attachments(card: Dictionary, unique: bool) -> bool:
	if card.get("eq") != null and not _gear(card.eq, unique):
		return false

	if not card.has("itemGear"):
		return true

	if not _check(card.itemGear is Array, "Invalid additional Gear"):
		return false

	for gear in card.itemGear:
		if not _gear(gear, unique):
			return false

	return true

func _gear(card: Variant, unique: bool) -> bool:
	return (
		validate(card, unique)
		and _check(_catalog.card_data(card).subtype == "Equipment", "Expected a Gear card")
	)

func _check(condition: bool, message: String) -> bool:
	if not condition and error.is_empty():
		error = message

	return condition
