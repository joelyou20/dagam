class_name HexItemStatusRules
extends RefCounted
## Pack-specific maintenance composes with common statuses through named triggers.
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution

func _init(
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	status: HexBattleStatusService,
	resolution: HexBattleResolution
) -> void:
	_catalog = catalog
	_queries = queries
	_status = status
	_resolution = resolution

func install() -> bool:
	return (
		_resolution.register_trigger("refresh", "ward-gear", 0, self, "_ward_gear")
		and _resolution.register_trigger("refresh", "flowers-sleep", 20, self, "_flowers_sleep")
		and _resolution.register_trigger("ward_spent", "gear-counters", 30, self, "_ward_spent")
		and _resolution.register_trigger("before_stun", "rooster", 40, self, "_rooster")
	)

func _ward_gear(_event: Dictionary) -> void:
	for card in _queries.units():
		var grants := {}

		for equipment in _queries.gear(card):
			var amount: int = _catalog.definition(equipment).get("ward_grant", 0)

			if amount > 0:
				grants[equipment.uid] = amount

		if not card.has("townWardGear"):
			card.townWardGear = {}

		for uid in card.townWardGear.keys():
			if not grants.has(uid):
				card.wardRemaining = maxi(
					0, _queries.ward_remaining(card) - int(card.townWardGear[uid])
				)
				card.townWardGear.erase(uid)

		for uid in grants:
			if not card.townWardGear.has(uid):
				card.wardRemaining = _queries.ward_remaining(card) + int(grants[uid])
				card.townWardGear[uid] = grants[uid]

func _flowers_sleep(_event: Dictionary) -> void:
	for card in _queries.units():
		if card.has("itemSleep") and _queries.sleep_remaining(card) == 0:
			card.erase("itemSleep")

		if not _catalog.has_behavior(card, "lily-sprite"):
			continue

		var count := _queries.other_allies(card, "Flower").size()
		var delta := count - int(card.get("itemFlowerCount", 0))

		card.itemFlowerCount = count

		if delta > 0:
			_status.shield(card, delta)
		elif delta < 0:
			card.shield = maxi(0, int(card.get("shield", 0)) + delta)

func _ward_spent(event: Dictionary) -> void:
	var card: Dictionary = event.target

	for uid in card.get("townWardGear", {}):
		if card.townWardGear[uid] > 0:
			card.townWardGear[uid] -= 1

			return

func _rooster(event: Dictionary) -> void:
	var card: Dictionary = event.target

	if _catalog.has_behavior(card, "chicken"):
		event.prevented = _queries.units(card.owner).any(
			func(ally): return _catalog.has_behavior(ally, "rooster")
		)
