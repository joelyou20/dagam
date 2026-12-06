class_name HexCardEffectRegistry
extends RefCounted
## Instantiates only declared effect handlers; the table supplies their named dependencies.
var _catalog: HexBattleCardCatalog
var _resolution: HexBattleResolution
var _handlers: Dictionary = {}
var _installed := false

func install(
	catalog: HexBattleCardCatalog,
	resolution: HexBattleResolution,
	actions: HexBattleActions,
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
		{"key": "damage", "script": preload("res://Scripts/Hex/Effects/DamageCardEffect.gd")},
		{"key": "heal", "script": preload("res://Scripts/Hex/Effects/HealCardEffect.gd")},
		{
			"key": "attack-buff",
			"script": preload("res://Scripts/Hex/Effects/AttackBuffCardEffect.gd")
		},
		{"key": "sleep", "script": preload("res://Scripts/Hex/Effects/SleepCardEffect.gd")},
		{"key": "shield", "script": preload("res://Scripts/Hex/Effects/ShieldCardEffect.gd")},
		{
			"key": "stack-then-shield",
			"script": preload("res://Scripts/Hex/Effects/StackThenShieldCardEffect.gd")
		},
		{
			"key": "stalwart-per-spell",
			"script": preload("res://Scripts/Hex/Effects/StalwartPerSpellCardEffect.gd")
		},
		{"key": "cleanse", "script": preload("res://Scripts/Hex/Effects/CleanseCardEffect.gd")},
		{
			"key": "coin-heal-or-weaken",
			"script": preload("res://Scripts/Hex/Effects/CoinHealOrWeakenCardEffect.gd")
		},
		{
			"key": "attack-health-buff",
			"script": preload("res://Scripts/Hex/Effects/AttackHealthBuffCardEffect.gd")
		},
		{"key": "draw", "script": preload("res://Scripts/Hex/Effects/DrawCardsCardEffect.gd")},
		{
			"key": "replace-hands",
			"script": preload("res://Scripts/Hex/Effects/ReplaceHandsCardEffect.gd")
		},
		{
			"key": "slot-damage",
			"script": preload("res://Scripts/Hex/Effects/SlotDamageCardEffect.gd")
		},
		{
			"key": "slot-type-attack",
			"script": preload("res://Scripts/Hex/Effects/SlotTypeAttackCardEffect.gd")
		},
		{
			"key": "effect-commands",
			"script": preload("res://Scripts/Hex/Effects/EffectCommands.gd")
		},
		{"key": "stack-state", "script": preload("res://Scripts/Hex/Effects/StackState.gd")},
		{
			"key": "heal-on-stack",
			"script": preload("res://Scripts/Hex/Effects/HealOnStackCardEffect.gd")
		},
		{
			"key": "shield-on-ally-entry",
			"script": preload("res://Scripts/Hex/Effects/ShieldOnAllyEntryCardEffect.gd")
		},
		{
			"key": "shield-front-entry",
			"script": preload("res://Scripts/Hex/Effects/ShieldFrontEntryCardEffect.gd")
		},
		{
			"key": "restore-entry",
			"script": preload("res://Scripts/Hex/Effects/RestoreOnEntryCardEffect.gd")
		},
		{
			"key": "draw-on-entry",
			"script": preload("res://Scripts/Hex/Effects/DrawOnEntryCardEffect.gd")
		},
		{
			"key": "destroy-entry",
			"script": preload("res://Scripts/Hex/Effects/DestroyOnEntryCardEffect.gd")
		},
		{
			"key": "attack-back-entry",
			"script": preload("res://Scripts/Hex/Effects/AttackBackEntryCardEffect.gd")
		},
		{"key": "doomed", "script": preload("res://Scripts/Hex/Effects/DoomedCardEffect.gd")},
		{
			"key": "scry-start",
			"script": preload("res://Scripts/Hex/Effects/ScryOnStartCardEffect.gd")
		},
		{
			"key": "draw-on-death",
			"script": preload("res://Scripts/Hex/Effects/DrawOnDeathCardEffect.gd")
		},
		{
			"key": "attack-if-ally-type",
			"script": preload("res://Scripts/Hex/Effects/AttackIfAllyTypeCardEffect.gd")
		},
		{
			"key": "shield-if-ally-type",
			"script": preload("res://Scripts/Hex/Effects/ShieldIfAllyTypeCardEffect.gd")
		},
		{
			"key": "sprint-if-ally-type",
			"script": preload("res://Scripts/Hex/Effects/SprintIfAllyTypeCardEffect.gd")
		},
		{"key": "spell-count", "script": preload("res://Scripts/Hex/Effects/SpellCount.gd")},
		{
			"key": "increase-stack-on-spell",
			"script": preload("res://Scripts/Hex/Effects/IncreaseStackOnSpellCardEffect.gd")
		},
		{
			"key": "shield-ally-type-entry",
			"script": preload("res://Scripts/Hex/Effects/ShieldAllyTypeEntryCardEffect.gd")
		},
		{
			"key": "exile-discard-type-entry",
			"script": preload("res://Scripts/Hex/Effects/ExileDiscardTypeEntryCardEffect.gd")
		},
		{
			"key": "sacrifice-recover-type",
			"script": preload("res://Scripts/Hex/Effects/SacrificeRecoverTypeCardEffect.gd")
		},
		{
			"key": "destroy-trinket-death",
			"script": preload("res://Scripts/Hex/Effects/DestroyTrinketOnDeathCardEffect.gd")
		},
		{
			"key": "deploy-type-from-deck-entry",
			"script": preload("res://Scripts/Hex/Effects/DeployTypeFromDeckEntryCardEffect.gd")
		},
		{
			"key": "sacrifice-type-entry",
			"script": preload("res://Scripts/Hex/Effects/SacrificeTypeEntryCardEffect.gd")
		},
		{"key": "recycle", "script": preload("res://Scripts/Hex/Effects/RecycleCardEffect.gd")},
		{
			"key": "sacrifice-recover-card",
			"script": preload("res://Scripts/Hex/Effects/SacrificeRecoverCardEffect.gd")
		},
		{
			"key": "attack-on-recycle",
			"script": preload("res://Scripts/Hex/Effects/AttackOnRecycleCardEffect.gd")
		},
		{
			"key": "heal-combat-damage",
			"script": preload("res://Scripts/Hex/Effects/HealCombatDamageCardEffect.gd")
		},
		{
			"key": "return-type-on-attack",
			"script": preload("res://Scripts/Hex/Effects/ReturnTypeOnAttackCardEffect.gd")
		},
		{
			"key": "recover-type-on-kill",
			"script": preload("res://Scripts/Hex/Effects/RecoverTypeOnKillCardEffect.gd")
		},
		{
			"key": "exile-discards-field",
			"script": preload("res://Scripts/Hex/Effects/ExileDiscardsCardEffect.gd")
		},
		{
			"key": "stack-spell-protection",
			"script": preload("res://Scripts/Hex/Effects/StackSpellProtectionCardEffect.gd")
		},
		{
			"key": "death-stack-draw",
			"script": preload("res://Scripts/Hex/Effects/DeathStackDrawCardEffect.gd")
		},
		{
			"key": "double-attack-then-stun",
			"script": preload("res://Scripts/Hex/Effects/DoubleAttackThenStunCardEffect.gd")
		},
		{
			"key": "loot-pre-phase",
			"script": preload("res://Scripts/Hex/Effects/LootPrePhaseCardEffect.gd")
		},
		{
			"key": "summon-pre-phase",
			"script": preload("res://Scripts/Hex/Effects/SummonPrePhaseCardEffect.gd")
		},
		{
			"key": "discard-for-shield",
			"script": preload("res://Scripts/Hex/Effects/DiscardForShieldCardEffect.gd")
		},
		{
			"key": "sacrifice-return-unit",
			"script": preload("res://Scripts/Hex/Effects/SacrificeReturnUnitCardEffect.gd")
		},
		{
			"key": "coin-stun-combat",
			"script": preload("res://Scripts/Hex/Effects/CoinStunCombatCardEffect.gd")
		},
		{
			"key": "draw-on-type-geared",
			"script": preload("res://Scripts/Hex/Effects/DrawOnTypeGearedCardEffect.gd")
		},
		{
			"key": "draw-on-enemy-second-draw",
			"script": preload("res://Scripts/Hex/Effects/DrawOnEnemySecondDrawCardEffect.gd")
		},
		{
			"key": "mill-before-draw",
			"script": preload("res://Scripts/Hex/Effects/MillBeforeDrawCardEffect.gd")
		},
		{
			"key": "heal-on-draw",
			"script": preload("res://Scripts/Hex/Effects/HealOnDrawCardEffect.gd")
		},
		{
			"key": "attack-on-draw",
			"script": preload("res://Scripts/Hex/Effects/AttackOnDrawCardEffect.gd")
		},
		{
			"key": "accumulate-lane-buff",
			"script": preload("res://Scripts/Hex/Effects/AccumulateLaneBuffCardEffect.gd")
		},
		{
			"key": "mark-and-destroy",
			"script": preload("res://Scripts/Hex/Effects/MarkAndDestroyCardEffect.gd")
		},
		{
			"key": "shield-per-ally-type",
			"script": preload("res://Scripts/Hex/Effects/ShieldPerAllyTypeCardEffect.gd")
		},
		{"key": "gear-ward", "script": preload("res://Scripts/Hex/Effects/GearWardCardEffect.gd")},
		{
			"key": "sleep-maintenance",
			"script": preload("res://Scripts/Hex/Effects/SleepMaintenance.gd")
		},
		{
			"key": "prevent-type-stun",
			"script": preload("res://Scripts/Hex/Effects/PreventTypeStunCardEffect.gd")
		},
		{
			"key": "split-lane-damage",
			"script": preload("res://Scripts/Hex/Effects/SplitLaneDamageCardEffect.gd")
		},
		{
			"key": "ignore-small-combat-damage",
			"script": preload("res://Scripts/Hex/Effects/IgnoreSmallCombatDamageCardEffect.gd")
		},
		{
			"key": "gear-attack",
			"script": preload("res://Scripts/Hex/Effects/GearAttackCardEffect.gd")
		},
		{
			"key": "attack-behind",
			"script": preload("res://Scripts/Hex/Effects/AttackBehindCardEffect.gd")
		},
		{
			"key": "field-attack-type",
			"script": preload("res://Scripts/Hex/Effects/FieldAttackTypeCardEffect.gd")
		},
		{
			"key": "attack-per-ally-type",
			"script": preload("res://Scripts/Hex/Effects/AttackPerAllyTypeCardEffect.gd")
		},
		{
			"key": "attack-per-discard-unit",
			"script": preload("res://Scripts/Hex/Effects/AttackPerDiscardUnitCardEffect.gd")
		},
		{"key": "attack-clamp", "script": preload("res://Scripts/Hex/Effects/AttackClamp.gd")},
		{"key": "stalwart", "script": preload("res://Scripts/Hex/Effects/StalwartCardEffect.gd")},
		{
			"key": "slot-attack-modifier",
			"script": preload("res://Scripts/Hex/Effects/SlotAttackModifier.gd")
		},
		{
			"key": "strip-shield-on-combat",
			"script": preload("res://Scripts/Hex/Effects/StripShieldOnCombatCardEffect.gd")
		},
		{
			"key": "draw-on-quiet-turn",
			"script": preload("res://Scripts/Hex/Effects/DrawOnQuietTurnCardEffect.gd")
		},
		{"key": "ambush", "script": preload("res://Scripts/Hex/Effects/AmbushCardEffect.gd")}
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
