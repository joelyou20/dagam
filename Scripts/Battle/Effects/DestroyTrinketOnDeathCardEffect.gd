extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _resolution: BattleResolution
var _choices: BattleAbilityChoices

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
	_choices = BattleAbilityChoices.new(_queries, _resolution)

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
