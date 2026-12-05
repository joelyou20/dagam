class_name HexBattleTable
extends RefCounted
## Domain composition root. Callers validate a candidate before installing it.
const Catalog = preload("res://Scripts/Hex/Rules/HexBattleCardCatalog.gd")
const MatchState = preload("res://Scripts/Hex/Rules/HexBattleMatchState.gd")
const Queries = preload("res://Scripts/Hex/Rules/HexBattleQueries.gd")
const Stats = preload("res://Scripts/Hex/Rules/HexBattleStatService.gd")
const Legality = preload("res://Scripts/Hex/Rules/HexBattleLegality.gd")
const Events = preload("res://Scripts/Hex/Rules/HexBattleEvents.gd")
const Resolution = preload("res://Scripts/Hex/Rules/HexBattleResolution.gd")
const DrawService = preload("res://Scripts/Hex/Rules/HexBattleDrawService.gd")
const TurnFlow = preload("res://Scripts/Hex/Rules/HexBattleTurnFlow.gd")
const StatusService = preload("res://Scripts/Hex/Rules/HexBattleStatusService.gd")
const Lifecycle = preload("res://Scripts/Hex/Rules/HexBattleLifecycle.gd")
const Damage = preload("res://Scripts/Hex/Rules/HexBattleDamageService.gd")
const Combat = preload("res://Scripts/Hex/Rules/HexBattleCombatService.gd")
const TurnEffects = preload("res://Scripts/Hex/Rules/HexBattleTurnEffects.gd")
const Actions = preload("res://Scripts/Hex/Rules/HexBattleActions.gd")

var error := ""
var actions: HexBattleActions
var match_state := MatchState.new()
var catalog := Catalog.new()
var rules: HexStandardRules = load("res://Resources/Hex/Rules/standard.tres")
var queries: HexBattleQueries
var stats: HexBattleStatService
var legality: HexBattleLegality
var events: HexBattleEvents
var resolution: HexBattleResolution
var draw: HexBattleDrawService
var turns: HexBattleTurnFlow
var status: HexBattleStatusService
var lifecycle: HexBattleLifecycle
var damage: HexBattleDamageService
var combat: HexBattleCombatService
var _effects: HexCardEffectRegistry
var _turn_effects: HexBattleTurnEffects

func initialize(data: Dictionary, card_catalog: HexBattleCardCatalog = null) -> bool:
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
	_effects = HexCardEffectRegistry.new()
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
