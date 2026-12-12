extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution", "rules"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _resolution: BattleResolution
var _rules: BattleStandardRules

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	resolution_service: BattleResolution,
	rules_service: BattleStandardRules
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_rules = rules_service

func install() -> bool:
	return _resolution.register_trigger(
		"before_damage", "split-lane-damage", 30, self, "_split_damage"
	)

func _split_damage(event: Dictionary) -> void:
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
				func(card): return _catalog.has_effect(card, "split-lane-damage")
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
