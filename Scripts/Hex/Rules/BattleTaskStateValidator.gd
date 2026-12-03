class_name HexBattleTaskStateValidator
extends RefCounted
## Handlers declare required fields next to their implementation.
const Schema = preload("res://Scripts/Hex/Rules/BattleValueSchema.gd")
var error := ""
var _catalog: HexBattleCardCatalog
var _cards: HexBattleCardStateValidator
var _resolution: HexBattleResolution

func _init(
	catalog: HexBattleCardCatalog,
	cards: HexBattleCardStateValidator,
	resolution: HexBattleResolution
) -> void:
	_catalog = catalog
	_cards = cards
	_resolution = resolution

func validate(job: Variant) -> bool:
	if not _check(
		(
			job is Dictionary
			and job.get("kind") is String
			and not job.kind.contains("/")
			and _resolution.supports_task(job)
		),
		"Unsupported pending battle task"
	):
		return false

	if not _common(job) or not _required(job, _resolution.task_schema(job)):
		return false

	if job.kind == "play" and not _play(job):
		return false

	if (
		job.kind == "spell"
		and not _check(
			(
				job.get("card") is Dictionary
				and _cards.validate(job.card)
				and _catalog.behavior(job.card) == job.op
				and job.get("option") is Dictionary
			),
			"Invalid pending Spell"
		)
	):
		return false

	if job.get("original") != null and not validate(job.original):
		return false

	return job.get("options") == null or options(job.options)

func options(entries: Variant) -> bool:
	if not _check(entries is Array and not entries.is_empty(), "Invalid choice options"):
		return false

	for entry in entries:
		if not _check(entry is Dictionary and entry.get("label") is String, "Invalid choice label"):
			return false

		if not validate(entry.get("task", entry)):
			return false

	return true

func _common(job: Dictionary) -> bool:
	if (
		(job.has("op") or job.has("owner"))
		and not _check(Schema.side(job.get("owner")), "Invalid task owner")
	):
		return false

	for key in ["target", "uid", "take", "discard", "attacker", "cardUid", "targetCard"]:
		if (
			job.get(key) != null
			and not _check(
				job[key] is String and not job[key].is_empty(), "Invalid task reference: " + key
			)
		):
			return false

	for key in ["optional", "required", "skip", "townScratchDecision", "copied"]:
		if job.has(key) and not _check(job[key] is bool, "Invalid task flag: " + key):
			return false

	for key in ["card", "visualSource", "targetSnapshot"]:
		if job.get(key) != null and not _cards.validate(job[key]):
			return _check(false, _cards.error)

	if job.get("source") != null:
		var source = job.source

		if not _check(
			(
				(source is String and not source.is_empty())
				or (source is Dictionary and _cards.validate(source))
			),
			"Invalid task source"
		):
			return false

	return true

func _play(job: Dictionary) -> bool:
	var card: Dictionary = job.card
	var definition := _catalog.definition(card)
	var option: Dictionary = job.option
	var valid := true

	match definition.card_type:
		"Creature":
			valid = Schema.slot(option.get("slot"))
		"Spell":
			var spell := {
				"kind": "spell",
				"op": _catalog.behavior(card),
				"owner": job.owner,
				"card": card,
				"option": option
			}

			valid = (
				_resolution.supports_task(spell)
				and _required(spell, _resolution.task_schema(spell))
			)
		"Item":
			if definition.subtype == "Equipment":
				valid = option.get("target") is String and not option.target.is_empty()
			else:
				valid = Schema.slot(option.get("slot"), 2)

	return _check(valid, "Invalid pending card placement or target")

func _required(job: Dictionary, fields: Dictionary) -> bool:
	for path in fields:
		var value: Variant = job

		for key in path.split("."):
			value = value.get(key) if value is Dictionary else null

		if not _check(_type(value, fields[path]), "Invalid task field: " + path):
			return false

	return true

func _type(value: Variant, kind: String) -> bool:
	var valid := false

	match kind:
		"string":
			valid = value is String
		"dictionary":
			valid = value is Dictionary
		"array":
			valid = value is Array
		"bool":
			valid = value is bool
		"int":
			valid = Schema.integer(value)
		"side":
			valid = Schema.side(value)
		"slot":
			valid = Schema.slot(value)
		"phase":
			valid = value in ["pre", "post"]

	return valid

func _check(condition: bool, message: String) -> bool:
	if not condition and error.is_empty():
		error = message

	return condition
