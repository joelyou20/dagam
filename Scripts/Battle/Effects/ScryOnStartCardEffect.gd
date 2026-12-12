extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _resolution: BattleResolution

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	resolution_service: BattleResolution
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
