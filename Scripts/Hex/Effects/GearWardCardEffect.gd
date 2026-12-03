extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service

func install() -> bool:
	return (
		_resolution.register_trigger("refresh", "gear-ward", 0, self, "_ward_gear")
		and _resolution.register_trigger("ward_spent", "gear-ward", 30, self, "_ward_spent")
	)

func _ward_gear(_event: Dictionary) -> void:
	for card in _queries.units():
		var grants := {}

		for equipment in _queries.gear(card):
			var amount: int = _catalog.amount(equipment, "gear-ward")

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

func _ward_spent(event: Dictionary) -> void:
	var card: Dictionary = event.target

	for uid in card.get("townWardGear", {}):
		if card.townWardGear[uid] > 0:
			card.townWardGear[uid] -= 1

			return
