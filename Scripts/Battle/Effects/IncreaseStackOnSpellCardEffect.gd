extends RefCounted
const DEPENDENCIES := ["queries", "status", "resolution"]
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution
var _choices: BattleAbilityChoices

func _init(
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	resolution_service: BattleResolution
) -> void:
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_choices = BattleAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger(
			"spell_counted", "increase-stack-on-spell", 30, self, "_spell_counted"
		)
		and _resolution.register_task(
			"effect/increase-stack",
			self,
			"_increase_stack",
			{"target": "string", "name": "string", "visualSource": "dictionary"}
		)
	)

func _spell_counted(event: Dictionary) -> void:
	for seed in _queries.effect_sources(event.owner, "increase-stack-on-spell"):
		var options := []

		for unit in _queries.units():
			if not _queries.spell_targetable(unit):
				continue

			for name in unit.get("itemStacks", {}):
				if unit.itemStacks[name] > 0:
					options.append(
						{
							"label": _queries.name_of(unit) + " · " + name,
							"task":
							_choices.task(
								event.owner,
								"effect",
								"increase-stack",
								seed,
								{"target": unit.uid, "name": name}
							)
						}
					)

		_resolution.ask(event.owner, "Choose an effect", options, true)

func _increase_stack(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if (
		target != null
		and target.get("itemStacks", {}).get(job.name, 0) > 0
		and _status.can_affect(job.owner, target, job.visualSource, true, false)
	):
		_resolution.notify("add_stack", {"unit": target, "name": job.name, "amount": 1})
