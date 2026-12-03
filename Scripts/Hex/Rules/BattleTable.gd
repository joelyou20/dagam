class_name HexBattleTable
extends RefCounted
## Domain composition root. Callers validate a candidate before installing it.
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
const Actions = preload("res://Scripts/Hex/Rules/BattleActions.gd")
const ItemSpells = preload("res://Scripts/Hex/Rules/ItemSpells.gd")
const ItemTriggers = preload("res://Scripts/Hex/Rules/ItemTriggers.gd")
const ExpansionEffects = preload("res://Scripts/Hex/Rules/ItemExpansionEffects.gd")
const TownSpells = preload("res://Scripts/Hex/Rules/TownSpells.gd")
const TownTriggers = preload("res://Scripts/Hex/Rules/TownTriggers.gd")
const ShoreEffects = preload("res://Scripts/Hex/Rules/ShoreEffects.gd")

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
var _modifiers: HexItemStatModifiers
var _draw_rules: HexItemDrawRules
var _status_rules: HexItemStatusRules
var _damage_rules: HexItemDamageRules
var _turn_effects: HexBattleTurnEffects

var _item_spells: HexItemSpells
var _item_triggers: HexItemTriggers

var _expansion_effects: HexItemExpansionEffects
var _town_spells: HexTownSpells
var _town_triggers: HexTownTriggers
var _shore_effects: HexShoreEffects

func initialize(data: Dictionary, definitions: HexBattleCardCatalog = null) -> bool:
	error = ""

	if definitions != null:
		catalog = definitions
	elif not catalog.load_catalog():
		error = "; ".join(catalog.errors)

		return false

	if not _supported_content():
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

	actions = Actions.new(
		match_state, catalog, queries, legality, status, lifecycle, events, resolution
	)
	_item_spells = ItemSpells.new(
		match_state, catalog, queries, status, damage, actions, resolution, events
	)
	_item_triggers = ItemTriggers.new(
		match_state, catalog, queries, draw, status, lifecycle, damage, resolution, events
	)

	_expansion_effects = ExpansionEffects.new(
		match_state, catalog, queries, status, lifecycle, draw, actions, resolution, events
	)
	_town_spells = TownSpells.new(
		match_state, catalog, queries, status, stats, draw, lifecycle, actions, resolution
	)
	_town_triggers = TownTriggers.new(
		match_state, catalog, queries, status, lifecycle, draw, actions, resolution, events
	)
	_shore_effects = ShoreEffects.new(
		match_state, catalog, queries, status, lifecycle, draw, actions, resolution, events
	)

	return (
		_modifiers.install(stats)
		and turns.install()
		and _draw_rules.install()
		and status.install()
		and _status_rules.install()
		and _damage_rules.install()
		and actions.install()
		and _item_spells.install()
		and _item_triggers.install()
		and _expansion_effects.install()
		and _town_spells.install()
		and _town_triggers.install()
		and _shore_effects.install()
		and combat.install()
		and _turn_effects.install()
	)

func _supported_content() -> bool:
	var supported := ["vanilla"]

	for pack in [ItemTriggers, ExpansionEffects, TownTriggers, ShoreEffects]:
		supported.append_array(pack.SUPPORTED_BEHAVIORS)

	for card in catalog.cards():
		if not supported.has(card.battle_behavior):
			error = "Unsupported battle behavior: %s (%s)" % [card.battle_behavior, card.id]

			return false

	return true
