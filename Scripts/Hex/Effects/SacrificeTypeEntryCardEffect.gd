extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution", "lifecycle"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _lifecycle: HexBattleLifecycle
var _choices: HexAbilityChoices

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_lifecycle = lifecycle_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("unit_entered", "sacrifice-type-entry", 40, self, "_entry")
		and _resolution.register_task(
			"effect/sacrifice-type-entry",
			self,
			"_sacrifice_for_attack",
			{"source": "string", "target": "string"}
		)
	)

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if _catalog.has_effect(card, "sacrifice-type-entry"):
		_choices.ask_units(
			card.owner,
			"effect",
			"sacrifice-type-entry",
			card,
			func(target):
				return (
					target.owner == card.owner
					and target.uid != card.uid
					and _catalog.has_type(
						target, _catalog.effect(card, "sacrifice-type-entry").unit_type
					)
				),
			{},
			true
		)

func _sacrifice_for_attack(job: Dictionary) -> void:
	var source = _queries.unit(job.source)
	var target = _queries.unit(job.target)

	if (
		source != null
		and target != null
		and target.owner == job.owner
		and _catalog.has_type(target, _catalog.effect(source, "sacrifice-type-entry").unit_type)
	):
		_lifecycle.destroy(target)

		if _queries.unit(source.uid) != null:
			source.attackBonus = (
				int(source.get("attackBonus", 0)) + _catalog.amount(source, "sacrifice-type-entry")
			)
