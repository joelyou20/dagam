extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("card_start", "scry-start", 10, self, "_scry")

func _scry(event: Dictionary) -> void:
	var card: Dictionary = event.card
	var player: Dictionary = _match.data.players[card.owner]

	if not _catalog.has_effect(card, "scry-start") or player.deck.is_empty():
		return

	var top: Dictionary = player.deck[0]

	_resolution.ask(
		card.owner,
		"" + _queries.name_of(top),
		[
			{
				"label": "Leave on top",
				"task": {"kind": "noop", "owner": card.owner},
				"preview": top.id
			},
			{
				"label": "Put on bottom",
				"task": {"kind": "bottomOne", "owner": card.owner},
				"preview": top.id
			}
		]
	)
