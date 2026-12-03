class_name HexBattleQueries
extends RefCounted
## Domain queries return live instance references; presentation must use snapshots.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _rules: HexStandardRules

func _init(
	match_state: HexBattleMatchState, catalog: HexBattleCardCatalog, rules: HexStandardRules
) -> void:
	_match = match_state
	_catalog = catalog
	_rules = rules

func units(side := -1) -> Array:
	var result := []

	for owner in range(2):
		if side < 0 or owner == side:
			for card in _match.data.players[owner].board:
				if card != null:
					result.append(card)

	return result

func unit(uid: String) -> Variant:
	for card in units():
		if card.uid == uid:
			return card

	return null

func artifact(uid: String) -> Variant:
	for player in _match.data.players:
		for card in player.artifacts:
			if card != null and card.uid == uid:
				return card

	return null

func card(uid: String) -> Variant:
	var active_unit = unit(uid)

	if active_unit != null:
		return active_unit

	var active_artifact = artifact(uid)

	if active_artifact != null:
		return active_artifact

	for player in _match.data.players:
		for zone in ["hand", "discard", "deck", "exile"]:
			for entry in player.get(zone, []):
				if entry.uid == uid:
					return entry

	return null

func effect_sources(side: int, key: String) -> Array:
	var sources: Array = units(side) + _match.data.players[side].artifacts

	for card in units(side):
		sources.append_array(gear(card))

	if _match.data.field != null:
		sources.append(_match.data.field)

	return sources.filter(func(card): return card != null and _catalog.has_effect(card, key))

func gear(card: Dictionary) -> Array:
	var result: Array = card.get("itemGear", []).duplicate()

	if card.get("eq") != null:
		result.push_front(card.eq)

	return result

func other_allies(card: Dictionary, type := "") -> Array:
	return units(card.owner).filter(
		func(other):
			return other.uid != card.uid and (type.is_empty() or _catalog.has_type(other, type))
	)

func alone_in_lane(card: Dictionary) -> bool:
	return not other_allies(card).any(func(other): return lane(other.slot) == lane(card.slot))

func lane(slot: int) -> int:
	return slot % _rules.columns

func field_has_effect(behavior: String) -> bool:
	return _catalog.has_effect(_match.data.field, behavior)

func original_owner(card: Dictionary) -> int:
	var owner = card.get("originalOwner")

	if owner == null:
		var control = card.get("control")

		owner = control.get("owner", card.owner) if control is Dictionary else card.owner

	return int(owner) if owner == 0 or owner == 1 else int(card.owner)

func ward_remaining(card: Dictionary) -> int:
	return maxi(
		0,
		int(
			card.get(
				"wardRemaining", _catalog.printed_keyword(card, "ward") - int(card.has("wardTurn"))
			)
		)
	)

func sleep_remaining(card: Dictionary) -> int:
	var sleep = card.get("itemSleep")
	var until: int = sleep.get("until", -1) if sleep is Dictionary else -1

	return clampi(until - int(_match.data.players[card.owner].turns) + 1, 0, 2)

func keyword(card: Dictionary, key: String) -> int:
	var value := _catalog.printed_keyword(card, key)

	for grant in card.get("grants", []):
		if grant.id == key and grant.until >= _match.data.turn:
			value = maxi(value, int(grant.get("value", 1)))

	if key == "ambush" and field_has_effect("field-ambush") and _catalog.is_type(card, "Creature"):
		value = maxi(value, 1)

	if (
		key == "reflect"
		and field_has_effect("field-shielded-reflect")
		and card.get("shield", 0) > 0
	):
		value = maxi(value, 1)

	if key == "resilient":
		for source in effect_sources(card.owner, "ally-type-resilient"):
			for effect in _catalog.matching_effects(source, "ally-type-resilient"):
				if _catalog.has_type(card, effect.unit_type):
					value = maxi(value, effect.amount)

	return value

func spell_targetable(card: Dictionary) -> bool:
	return card.get("invisibleUntil") == null

func visual_card(card: Variant) -> Variant:
	if card == null:
		return null

	return {"uid": card.uid, "id": card.id, "owner": card.owner, "slot": card.get("slot")}

func name_of(card: Dictionary) -> String:
	return _catalog.definition(card).name
