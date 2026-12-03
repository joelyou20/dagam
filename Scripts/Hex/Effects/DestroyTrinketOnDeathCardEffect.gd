extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _choices: HexAbilityChoices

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
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return _resolution.register_trigger(
		"death_trigger", "destroy-trinket-death", 20, self, "_death"
	)

func _death(event: Dictionary) -> void:
	var card: Dictionary = event.unit

	if not _catalog.has_effect(card, "destroy-trinket-death") or _match.data.winner != null:
		return

	var options := []

	for player in _match.data.players:
		for trinket in player.artifacts:
			if trinket != null:
				options.append(
					{
						"label": _queries.name_of(trinket),
						"task":
						_choices.task(
							card.owner, "effect", "destroy-trinket", card, {"target": trinket.uid}
						)
					}
				)

	_resolution.ask(card.owner, "Destroy a Trinket", options)
