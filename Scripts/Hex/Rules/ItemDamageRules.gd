class_name HexItemDamageRules
extends RefCounted
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _rules: HexStandardRules
var _resolution: HexBattleResolution

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	rules: HexStandardRules,
	resolution: HexBattleResolution
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_rules = rules
	_resolution = resolution

func install() -> bool:
	return (
		_resolution.register_trigger("before_damage", "saddle", 30, self, "_saddle")
		and _resolution.register_trigger("before_hit", "thicket", 40, self, "_thicket")
	)

func _saddle(event: Dictionary) -> void:
	var split := []

	for hit in event.hits:
		var target = _queries.unit(hit.target)
		var back = null

		if target != null and target.slot < _rules.columns:
			back = _match.data.players[target.owner].board[target.slot + _rules.columns]

		if (
			target == null
			or back == null
			or hit.get("townSplit", false)
			or not _queries.gear(target).any(
				func(card): return _catalog.has_behavior(card, "saddle")
			)
		):
			split.append(hit)

			continue

		var front_hit: Dictionary = hit.duplicate(true)
		var back_hit: Dictionary = hit.duplicate(true)
		var amount := floori(float(hit.amount) / 2.0)

		front_hit.merge({"amount": amount, "townSplit": true}, true)
		back_hit.merge({"amount": amount, "townSplit": true, "target": back.uid}, true)
		split.append(front_hit)
		split.append(back_hit)

	event.hits = split

func _thicket(event: Dictionary) -> void:
	if _queries.field_is("thicket") and event.hit.get("combat", false) and event.hit.amount < 2:
		event.prevented = true
