extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _choices: HexAbilityChoices

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "destroy-entry", 30, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if not _catalog.has_effect(card, "destroy-entry"):
		return

	_resolution.ask(
		card.owner, "Destroy", _choices.unit_options(card.owner, "effect", "destroy-unit", card)
	)
