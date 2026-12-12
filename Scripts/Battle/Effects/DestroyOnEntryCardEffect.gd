extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _resolution: BattleResolution
var _choices: BattleAbilityChoices

func _init(
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	resolution_service: BattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_choices = BattleAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "destroy-entry", 30, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if not _catalog.has_effect(card, "destroy-entry"):
		return

	_resolution.ask(
		card.owner, "Destroy", _choices.unit_options(card.owner, "effect", "destroy-unit", card)
	)
