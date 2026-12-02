extends RefCounted
## Test composition while the production command bridge remains on the verified engine.
const Catalog = preload("res://Scripts/Hex/Rules/BattleCardCatalog.gd")
const MatchState = preload("res://Scripts/Hex/Rules/BattleMatchState.gd")
const Queries = preload("res://Scripts/Hex/Rules/BattleQueries.gd")
const Stats = preload("res://Scripts/Hex/Rules/BattleStatService.gd")
const Modifiers = preload("res://Scripts/Hex/Rules/ItemStatModifiers.gd")
const Legality = preload("res://Scripts/Hex/Rules/BattleLegality.gd")
const Events = preload("res://Scripts/Hex/Rules/BattleEvents.gd")
const Resolution = preload("res://Scripts/Hex/Rules/BattleResolution.gd")
const DrawService = preload("res://Scripts/Hex/Rules/BattleDrawService.gd")
const TurnFlow = preload("res://Scripts/Hex/Rules/BattleTurnFlow.gd")
const DrawRules = preload("res://Scripts/Hex/Rules/ItemDrawRules.gd")
const StatusService = preload("res://Scripts/Hex/Rules/BattleStatusService.gd")
const StatusRules = preload("res://Scripts/Hex/Rules/ItemStatusRules.gd")
const Lifecycle = preload("res://Scripts/Hex/Rules/BattleLifecycle.gd")
const Damage = preload("res://Scripts/Hex/Rules/BattleDamageService.gd")
const DamageRules = preload("res://Scripts/Hex/Rules/ItemDamageRules.gd")
const Combat = preload("res://Scripts/Hex/Rules/BattleCombatService.gd")
const TurnEffects = preload("res://Scripts/Hex/Rules/BattleTurnEffects.gd")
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
var _modifiers: HexItemStatModifiers
var _draw_rules: HexItemDrawRules
var _status_rules: HexItemStatusRules
var _damage_rules: HexItemDamageRules
var _turn_effects: HexBattleTurnEffects

func initialize(data: Dictionary) -> bool:
	if not catalog.load_catalog():
		return false

	match_state.data = data.duplicate(true)
	queries = Queries.new(match_state, catalog, rules)
	stats = Stats.new(match_state, catalog, queries)
	_modifiers = Modifiers.new(match_state, catalog, queries, rules)
	legality = Legality.new(match_state, catalog, queries, rules)
	events = Events.new(match_state)
	resolution = Resolution.new(match_state, queries, legality, events)
	draw = DrawService.new(match_state, events, resolution)
	turns = TurnFlow.new(match_state, rules, catalog, draw, events, resolution)
	_draw_rules = DrawRules.new(match_state, catalog, queries, resolution, events)
	status = StatusService.new(match_state, queries, stats, events, resolution)
	_status_rules = StatusRules.new(catalog, queries, status, resolution)
	lifecycle = Lifecycle.new(match_state, catalog, queries, rules, events, resolution)
	damage = Damage.new(match_state, queries, status, lifecycle, events, resolution)
	_damage_rules = DamageRules.new(match_state, catalog, queries, rules, resolution)
	combat = Combat.new(match_state, queries, legality, stats, damage, events, resolution)
	_turn_effects = TurnEffects.new(
		match_state, queries, status, damage, lifecycle, events, resolution
	)

	return (
		_modifiers.install(stats)
		and turns.install()
		and _draw_rules.install()
		and status.install()
		and _status_rules.install()
		and _damage_rules.install()
		and combat.install()
		and _turn_effects.install()
	)
