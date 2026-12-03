extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "resolution", "events", "lifecycle"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _events: HexBattleEvents
var _lifecycle: HexBattleLifecycle
var _choices: HexAbilityChoices

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	events_service: HexBattleEvents,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_events = events_service
	_lifecycle = lifecycle_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger(
			"before_play", "stack-spell-protection", 30, self, "_before_play"
		)
		and _resolution.register_trigger(
			"card_played", "stack-spell-protection", 30, self, "_played"
		)
		and _resolution.register_task(
			"effect/protect-with-stack",
			self,
			"_consume_protection",
			{"source": "string", "original": "dictionary"}
		)
	)

func _before_play(event: Dictionary) -> void:
	var job: Dictionary = event.job

	if not _catalog.is_type(job.card, "Spell"):
		return

	var target = _queries.unit(job.option.get("target", ""))

	if job.get("townScratchDecision", false) or target == null or target.owner == job.owner:
		return

	var options := []

	for tree in _queries.effect_sources(target.owner, "stack-spell-protection"):
		if not _catalog.has_type(target, _catalog.effect(tree, "stack-spell-protection").unit_type):
			continue

		if (
			tree.get("itemStacks", {}).get(
				_catalog.effect(tree, "stack-spell-protection").stack_name, 0
			)
			<= 0
		):
			continue

		var original: Dictionary = job.duplicate(true)

		original.townScratchDecision = true
		options.append(
			{
				"label": "ignore the Spell",
				"task":
				_choices.task(
					target.owner, "effect", "protect-with-stack", tree, {"original": original}
				)
			}
		)

	if options.is_empty():
		return

	var original: Dictionary = job.duplicate(true)

	original.townScratchDecision = true
	options.append({"label": "Let the Spell resolve", "task": original})
	_resolution.ask(target.owner, "Protect " + _queries.name_of(target) + "?", options)
	event.intercepted = true

func _played(job: Dictionary) -> void:
	if _catalog.has_effect(job.card, "stack-spell-protection"):
		var present := _queries.effect_sources(job.owner, "stack-spell-protection").any(
			func(tree): return tree.uid == job.card.uid
		)

		if present:
			job.card.itemStacks = {
				_catalog.effect(job.card, "stack-spell-protection").stack_name:
				_catalog.amount(job.card, "stack-spell-protection")
			}

func _consume_protection(job: Dictionary) -> void:
	var tree = _source(job)

	if (
		_catalog.has_effect(tree, "stack-spell-protection")
		and (
			tree.get("itemStacks", {}).get(
				_catalog.effect(tree, "stack-spell-protection").stack_name, 0
			)
			> 0
		)
	):
		tree.itemStacks[_catalog.effect(tree, "stack-spell-protection").stack_name] -= 1
		_lifecycle.discard(job.original.card)
		_events.append(
			"counter",
			{
				"source": _queries.visual_card(tree),
				"target": _queries.visual_card(job.original.card)
			}
		)
	else:
		_resolution.enqueue(job.original, true)

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.get("source", ""))

	return _queries.artifact(job.get("source", "")) if source == null else source
