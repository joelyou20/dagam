extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution", "lifecycle"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _lifecycle: HexBattleLifecycle
var _choices: HexAbilityChoices

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_lifecycle = lifecycle_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("deaths", "recover-type-on-kill", 30, self, "_deaths")
		and _resolution.register_task(
			"effect/recover-unit-type",
			self,
			"_recover",
			{"target": "string", "visualSource": "dictionary"}
		)
	)

func _deaths(event: Dictionary) -> void:
	for dead in event.units:
		var source = event.sources.get(dead.get("lastSource", ""))

		if source == null or source.owner == dead.owner or _match.data.winner != null:
			continue

		for equipment in _queries.gear(source):
			if _catalog.has_effect(equipment, "recover-type-on-kill"):
				var live = _queries.unit(source.uid)

				_choose_recovery(source if live == null else live, equipment)

func _choose_recovery(source: Dictionary, equipment: Dictionary) -> void:
	var primary = source.get("eq")

	if primary != null and primary.uid == equipment.uid:
		source.eq = null

	source.itemGear = source.get("itemGear", []).filter(
		func(card): return card.uid != equipment.uid
	)
	_lifecycle.exile(equipment)

	var options := []

	for card in _match.data.players[source.owner].discard:
		if (
			_catalog.is_type(card, "Creature")
			and _catalog.has_type(
				card, _catalog.effect(equipment, "recover-type-on-kill").unit_type
			)
		):
			options.append(
				{
					"label": _queries.name_of(card),
					"task":
					_choices.task(
						source.owner, "effect", "recover-unit-type", equipment, {"target": card.uid}
					)
				}
			)

	_resolution.ask(source.owner, "recover an Insect", options)

func _recover(job: Dictionary) -> void:
	var player: Dictionary = _match.data.players[job.owner]

	for index in range(player.discard.size()):
		var card: Dictionary = player.discard[index]

		if (
			card.uid == job.target
			and _catalog.is_type(card, "Creature")
			and _catalog.has_type(
				card, _catalog.effect(job.visualSource, "recover-type-on-kill").unit_type
			)
		):
			player.discard.pop_at(index)
			_lifecycle.reset(card)
			card.owner = job.owner
			player.hand.append(card)

			return
