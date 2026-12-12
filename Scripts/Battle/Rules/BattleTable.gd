class_name BattleTable
extends RefCounted
## Domain composition root. Callers validate a candidate before installing it.
const Catalog = preload("res://Scripts/Battle/Rules/BattleCardCatalog.gd")
const MatchState = preload("res://Scripts/Battle/Rules/BattleMatchState.gd")
const Queries = preload("res://Scripts/Battle/Rules/BattleQueries.gd")
const Stats = preload("res://Scripts/Battle/Rules/BattleStatService.gd")
const Legality = preload("res://Scripts/Battle/Rules/BattleLegality.gd")
const Events = preload("res://Scripts/Battle/Rules/BattleEvents.gd")
const Resolution = preload("res://Scripts/Battle/Rules/BattleResolution.gd")
const DrawService = preload("res://Scripts/Battle/Rules/BattleDrawService.gd")
const TurnFlow = preload("res://Scripts/Battle/Rules/BattleTurnFlow.gd")
const StatusService = preload("res://Scripts/Battle/Rules/BattleStatusService.gd")
const Lifecycle = preload("res://Scripts/Battle/Rules/BattleLifecycle.gd")
const Damage = preload("res://Scripts/Battle/Rules/BattleDamageService.gd")
const Combat = preload("res://Scripts/Battle/Rules/BattleCombatService.gd")
const TurnEffects = preload("res://Scripts/Battle/Rules/BattleTurnEffects.gd")
const Actions = preload("res://Scripts/Battle/Rules/BattleActions.gd")

var error := ""
var actions: BattleActions
var match_state := MatchState.new()
var catalog := Catalog.new()
var rules: BattleStandardRules = load("res://Resources/Battle/Rules/standard.tres")
var queries: BattleQueries
var stats: BattleStatService
var legality: BattleLegality
var events: BattleEvents
var resolution: BattleResolution
var draw: BattleDrawService
var turns: BattleTurnFlow
var status: BattleStatusService
var lifecycle: BattleLifecycle
var damage: BattleDamageService
var combat: BattleCombatService
var _effects: BattleCardEffectRegistry
var _turn_effects: BattleTurnEffects

func initialize(data: Dictionary, card_catalog: BattleCardCatalog = null) -> bool:
	error = ""

	if card_catalog != null:
		catalog = card_catalog
	elif not catalog.load_catalog():
		error = "; ".join(catalog.errors)

		return false

	match_state.data = data.duplicate(true)
	queries = Queries.new(match_state, catalog, rules)
	stats = Stats.new(match_state, catalog, queries)
	legality = Legality.new(match_state, catalog, queries, rules)
	events = Events.new(match_state)
	resolution = Resolution.new(match_state, queries, legality, events)
	draw = DrawService.new(match_state, events, resolution)
	turns = TurnFlow.new(match_state, rules, catalog, draw, events, resolution)
	status = StatusService.new(match_state, queries, stats, events, resolution)
	lifecycle = Lifecycle.new(match_state, catalog, queries, rules, events, resolution)
	damage = Damage.new(match_state, queries, status, lifecycle, events, resolution)
	combat = Combat.new(match_state, queries, legality, stats, damage, events, resolution)
	_turn_effects = TurnEffects.new(
		match_state, queries, status, damage, lifecycle, events, resolution
	)

	actions = Actions.new(
		match_state, catalog, queries, legality, status, lifecycle, events, resolution
	)
	_effects = BattleCardEffectRegistry.new()
	var services := {
		"match": match_state,
		"catalog": catalog,
		"queries": queries,
		"stats": stats,
		"legality": legality,
		"events": events,
		"resolution": resolution,
		"draw": draw,
		"status": status,
		"lifecycle": lifecycle,
		"damage": damage,
		"actions": actions,
		"rules": rules
	}

	return (
		_effects.install(catalog, resolution, actions, services)
		and turns.install()
		and status.install()
		and actions.install()
		and combat.install()
		and _turn_effects.install()
	)
