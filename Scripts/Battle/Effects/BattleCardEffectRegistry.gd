class_name BattleCardEffectRegistry
extends RefCounted
## Instantiates only declared effect handlers; the table supplies their named dependencies.
var _catalog: BattleCardCatalog
var _resolution: BattleResolution
var _handlers: Dictionary = {}
var _installed := false

func install(
	catalog: BattleCardCatalog,
	resolution: BattleResolution,
	actions: BattleActions,
	services: Dictionary
) -> bool:
	if _installed:
		return false

	_catalog = catalog
	_resolution = resolution

	for entry in _scripts():
		var script: Script = entry.script
		var constants := script.get_script_constant_map()
		var arguments: Array = []

		for dependency in constants.get("DEPENDENCIES", []):
			arguments.append(services[dependency])

		var handler: RefCounted = Callable(script, "new").callv(arguments)

		_handlers[entry.key] = handler

		if handler.has_method("install") and not handler.install():
			return false

	_installed = (
		resolution.register_task(
			"spell/effects", self, "_spell", {"card": "dictionary", "option": "dictionary"}
		)
		and actions.register_spell_options("effects", self, "spell_options")
	)

	return _installed

func _scripts() -> Array:
	return [
		{"key": "damage", "script": preload("res://Scripts/Battle/Effects/DamageCardEffect.gd")},
		{"key": "heal", "script": preload("res://Scripts/Battle/Effects/HealCardEffect.gd")},
		{
			"key": "attack-buff",
			"script": preload("res://Scripts/Battle/Effects/AttackBuffCardEffect.gd")
		},
		{"key": "sleep", "script": preload("res://Scripts/Battle/Effects/SleepCardEffect.gd")},
		{"key": "shield", "script": preload("res://Scripts/Battle/Effects/ShieldCardEffect.gd")},
		{
			"key": "stack-then-shield",
			"script": preload("res://Scripts/Battle/Effects/StackThenShieldCardEffect.gd")
		},
		{
			"key": "stalwart-per-spell",
			"script": preload("res://Scripts/Battle/Effects/StalwartPerSpellCardEffect.gd")
		},
		{"key": "cleanse", "script": preload("res://Scripts/Battle/Effects/CleanseCardEffect.gd")},
		{
			"key": "coin-heal-or-weaken",
			"script": preload("res://Scripts/Battle/Effects/CoinHealOrWeakenCardEffect.gd")
		},
		{
			"key": "attack-health-buff",
			"script": preload("res://Scripts/Battle/Effects/AttackHealthBuffCardEffect.gd")
		},
		{"key": "draw", "script": preload("res://Scripts/Battle/Effects/DrawCardsCardEffect.gd")},
		{
			"key": "replace-hands",
			"script": preload("res://Scripts/Battle/Effects/ReplaceHandsCardEffect.gd")
		},
		{
			"key": "slot-damage",
			"script": preload("res://Scripts/Battle/Effects/SlotDamageCardEffect.gd")
		},
		{
			"key": "slot-type-attack",
			"script": preload("res://Scripts/Battle/Effects/SlotTypeAttackCardEffect.gd")
		},
		{
			"key": "effect-commands",
			"script": preload("res://Scripts/Battle/Effects/EffectCommands.gd")
		},
		{"key": "stack-state", "script": preload("res://Scripts/Battle/Effects/StackState.gd")},
		{
			"key": "heal-on-stack",
			"script": preload("res://Scripts/Battle/Effects/HealOnStackCardEffect.gd")
		},
		{
			"key": "shield-on-ally-entry",
			"script": preload("res://Scripts/Battle/Effects/ShieldOnAllyEntryCardEffect.gd")
		},
		{
			"key": "shield-front-entry",
			"script": preload("res://Scripts/Battle/Effects/ShieldFrontEntryCardEffect.gd")
		},
		{
			"key": "restore-entry",
			"script": preload("res://Scripts/Battle/Effects/RestoreOnEntryCardEffect.gd")
		},
		{
			"key": "draw-on-entry",
			"script": preload("res://Scripts/Battle/Effects/DrawOnEntryCardEffect.gd")
		},
		{
			"key": "destroy-entry",
			"script": preload("res://Scripts/Battle/Effects/DestroyOnEntryCardEffect.gd")
		},
		{
			"key": "attack-back-entry",
			"script": preload("res://Scripts/Battle/Effects/AttackBackEntryCardEffect.gd")
		},
		{"key": "doomed", "script": preload("res://Scripts/Battle/Effects/DoomedCardEffect.gd")},
		{
			"key": "scry-start",
			"script": preload("res://Scripts/Battle/Effects/ScryOnStartCardEffect.gd")
		},
		{
			"key": "draw-on-death",
			"script": preload("res://Scripts/Battle/Effects/DrawOnDeathCardEffect.gd")
		},
		{
			"key": "attack-if-ally-type",
			"script": preload("res://Scripts/Battle/Effects/AttackIfAllyTypeCardEffect.gd")
		},
		{
			"key": "shield-if-ally-type",
			"script": preload("res://Scripts/Battle/Effects/ShieldIfAllyTypeCardEffect.gd")
		},
		{
			"key": "sprint-if-ally-type",
			"script": preload("res://Scripts/Battle/Effects/SprintIfAllyTypeCardEffect.gd")
		},
		{"key": "spell-count", "script": preload("res://Scripts/Battle/Effects/SpellCount.gd")},
		{
			"key": "increase-stack-on-spell",
			"script": preload("res://Scripts/Battle/Effects/IncreaseStackOnSpellCardEffect.gd")
		},
		{
			"key": "shield-ally-type-entry",
			"script": preload("res://Scripts/Battle/Effects/ShieldAllyTypeEntryCardEffect.gd")
		},
		{
			"key": "exile-discard-type-entry",
			"script": preload("res://Scripts/Battle/Effects/ExileDiscardTypeEntryCardEffect.gd")
		},
		{
			"key": "sacrifice-recover-type",
			"script": preload("res://Scripts/Battle/Effects/SacrificeRecoverTypeCardEffect.gd")
		},
		{
			"key": "destroy-trinket-death",
			"script": preload("res://Scripts/Battle/Effects/DestroyTrinketOnDeathCardEffect.gd")
		},
		{
			"key": "deploy-type-from-deck-entry",
			"script": preload("res://Scripts/Battle/Effects/DeployTypeFromDeckEntryCardEffect.gd")
		},
		{
			"key": "sacrifice-type-entry",
			"script": preload("res://Scripts/Battle/Effects/SacrificeTypeEntryCardEffect.gd")
		},
		{"key": "recycle", "script": preload("res://Scripts/Battle/Effects/RecycleCardEffect.gd")},
		{
			"key": "sacrifice-recover-card",
			"script": preload("res://Scripts/Battle/Effects/SacrificeRecoverCardEffect.gd")
		},
		{
			"key": "attack-on-recycle",
			"script": preload("res://Scripts/Battle/Effects/AttackOnRecycleCardEffect.gd")
		},
		{
			"key": "heal-combat-damage",
			"script": preload("res://Scripts/Battle/Effects/HealCombatDamageCardEffect.gd")
		},
		{
			"key": "return-type-on-attack",
			"script": preload("res://Scripts/Battle/Effects/ReturnTypeOnAttackCardEffect.gd")
		},
		{
			"key": "recover-type-on-kill",
			"script": preload("res://Scripts/Battle/Effects/RecoverTypeOnKillCardEffect.gd")
		},
		{
			"key": "exile-discards-field",
			"script": preload("res://Scripts/Battle/Effects/ExileDiscardsCardEffect.gd")
		},
		{
			"key": "stack-spell-protection",
			"script": preload("res://Scripts/Battle/Effects/StackSpellProtectionCardEffect.gd")
		},
		{
			"key": "death-stack-draw",
			"script": preload("res://Scripts/Battle/Effects/DeathStackDrawCardEffect.gd")
		},
		{
			"key": "double-attack-then-stun",
			"script": preload("res://Scripts/Battle/Effects/DoubleAttackThenStunCardEffect.gd")
		},
		{
			"key": "loot-pre-phase",
			"script": preload("res://Scripts/Battle/Effects/LootPrePhaseCardEffect.gd")
		},
		{
			"key": "summon-pre-phase",
			"script": preload("res://Scripts/Battle/Effects/SummonPrePhaseCardEffect.gd")
		},
		{
			"key": "discard-for-shield",
			"script": preload("res://Scripts/Battle/Effects/DiscardForShieldCardEffect.gd")
		},
		{
			"key": "sacrifice-return-unit",
			"script": preload("res://Scripts/Battle/Effects/SacrificeReturnUnitCardEffect.gd")
		},
		{
			"key": "coin-stun-combat",
			"script": preload("res://Scripts/Battle/Effects/CoinStunCombatCardEffect.gd")
		},
		{
			"key": "draw-on-type-geared",
			"script": preload("res://Scripts/Battle/Effects/DrawOnTypeGearedCardEffect.gd")
		},
		{
			"key": "draw-on-enemy-second-draw",
			"script": preload("res://Scripts/Battle/Effects/DrawOnEnemySecondDrawCardEffect.gd")
		},
		{
			"key": "mill-before-draw",
			"script": preload("res://Scripts/Battle/Effects/MillBeforeDrawCardEffect.gd")
		},
		{
			"key": "heal-on-draw",
			"script": preload("res://Scripts/Battle/Effects/HealOnDrawCardEffect.gd")
		},
		{
			"key": "attack-on-draw",
			"script": preload("res://Scripts/Battle/Effects/AttackOnDrawCardEffect.gd")
		},
		{
			"key": "accumulate-lane-buff",
			"script": preload("res://Scripts/Battle/Effects/AccumulateLaneBuffCardEffect.gd")
		},
		{
			"key": "mark-and-destroy",
			"script": preload("res://Scripts/Battle/Effects/MarkAndDestroyCardEffect.gd")
		},
		{
			"key": "shield-per-ally-type",
			"script": preload("res://Scripts/Battle/Effects/ShieldPerAllyTypeCardEffect.gd")
		},
		{
			"key": "gear-ward",
			"script": preload("res://Scripts/Battle/Effects/GearWardCardEffect.gd")
		},
		{
			"key": "sleep-maintenance",
			"script": preload("res://Scripts/Battle/Effects/SleepMaintenance.gd")
		},
		{
			"key": "prevent-type-stun",
			"script": preload("res://Scripts/Battle/Effects/PreventTypeStunCardEffect.gd")
		},
		{
			"key": "split-lane-damage",
			"script": preload("res://Scripts/Battle/Effects/SplitLaneDamageCardEffect.gd")
		},
		{
			"key": "ignore-small-combat-damage",
			"script": preload("res://Scripts/Battle/Effects/IgnoreSmallCombatDamageCardEffect.gd")
		},
		{
			"key": "gear-attack",
			"script": preload("res://Scripts/Battle/Effects/GearAttackCardEffect.gd")
		},
		{
			"key": "attack-behind",
			"script": preload("res://Scripts/Battle/Effects/AttackBehindCardEffect.gd")
		},
		{
			"key": "field-attack-type",
			"script": preload("res://Scripts/Battle/Effects/FieldAttackTypeCardEffect.gd")
		},
		{
			"key": "attack-per-ally-type",
			"script": preload("res://Scripts/Battle/Effects/AttackPerAllyTypeCardEffect.gd")
		},
		{
			"key": "attack-per-discard-unit",
			"script": preload("res://Scripts/Battle/Effects/AttackPerDiscardUnitCardEffect.gd")
		},
		{"key": "attack-clamp", "script": preload("res://Scripts/Battle/Effects/AttackClamp.gd")},
		{
			"key": "stalwart",
			"script": preload("res://Scripts/Battle/Effects/StalwartCardEffect.gd")
		},
		{
			"key": "slot-attack-modifier",
			"script": preload("res://Scripts/Battle/Effects/SlotAttackModifier.gd")
		},
		{
			"key": "strip-shield-on-combat",
			"script": preload("res://Scripts/Battle/Effects/StripShieldOnCombatCardEffect.gd")
		},
		{
			"key": "draw-on-quiet-turn",
			"script": preload("res://Scripts/Battle/Effects/DrawOnQuietTurnCardEffect.gd")
		},
		{"key": "ambush", "script": preload("res://Scripts/Battle/Effects/AmbushCardEffect.gd")}
	]

func spell_options(side: int, card: Dictionary) -> Array:
	var selected: Array = []
	var has_options := false

	for effect in _catalog.effects(card):
		var handler: RefCounted = _handlers.get(effect.key())

		if handler == null or not handler.has_method("apply_spell"):
			continue

		var options: Array = handler.options(side, card, effect)

		if options.is_empty():
			return []

		var targeted := _is_targeted(options)

		if not has_options or (targeted and not _is_targeted(selected)):
			selected = options
		elif targeted:
			var intersection := []

			for option in options:
				for previous in selected:
					if _same_target(previous, option):
						intersection.append(option)
						break

			selected = intersection

		has_options = true

	return selected

func _is_targeted(options: Array) -> bool:
	return options.any(func(option): return option.has("target") or option.has("slot"))

func _same_target(a: Dictionary, b: Dictionary) -> bool:
	return (
		a.get("target") == b.get("target")
		and a.get("slot") == b.get("slot")
		and a.get("side") == b.get("side")
	)

func _spell(job: Dictionary) -> void:
	for effect in _catalog.effects(job.card):
		var handler: RefCounted = _handlers.get(effect.key())

		if handler != null and handler.has_method("apply_spell"):
			handler.apply_spell(job, effect)
