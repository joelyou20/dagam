class_name HexItemStatModifiers
extends RefCounted
## Card-specific auras compose with the shared stat calculation.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _rules: HexStandardRules

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	rules: HexStandardRules
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_rules = rules

func install(service: HexBattleStatService) -> bool:
	return (
		service.register_modifier("item-auras", 10, _auras)
		and service.register_modifier("stalwart", 30, _stalwart)
		and service.register_modifier("lily-pad", 40, _lily_pad)
	)

func _auras(card: Dictionary, result: Dictionary) -> void:
	var bonus := 0
	var board: Array = _match.data.players[card.owner].board

	for equipment in _queries.gear(card):
		if _catalog.has_behavior(equipment, "mattock"):
			bonus += 2

	if (
		card.slot >= _rules.columns
		and _catalog.has_behavior(board[card.slot - _rules.columns], "birch")
	):
		bonus += 1

	if _queries.field_is("soil") and _catalog.has_type(card, "Insect"):
		bonus += 1

	if _catalog.has_behavior(card, "lily-sprite"):
		bonus += _queries.other_allies(card, "Flower").size()

	if _catalog.has_behavior(card, "crow"):
		bonus += (
			_match
			. data
			. players[card.owner]
			. discard
			. filter(func(entry): return _catalog.is_type(entry, "Creature"))
			. size()
		)

	result.attack = maxi(0, int(result.attack) + bonus)

func _stalwart(card: Dictionary, result: Dictionary) -> void:
	if _queries.alone_in_lane(card):
		result.attack += _queries.keyword(card, "stalwart")

func _lily_pad(card: Dictionary, result: Dictionary) -> void:
	var pads: Array = _match.data.get("shoreLilyPads", [[], []])

	if (
		pads[card.owner].any(func(slot): return slot == card.slot)
		and _catalog.has_type(card, "Amphibean")
	):
		result.attack += 1
