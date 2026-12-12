extends RefCounted
const DEPENDENCIES := ["queries", "resolution", "events"]
var _queries: BattleQueries
var _resolution: BattleResolution
var _events: BattleEvents

func _init(
	queries_service: BattleQueries,
	resolution_service: BattleResolution,
	events_service: BattleEvents
) -> void:
	_queries = queries_service
	_resolution = resolution_service
	_events = events_service

func install() -> bool:
	return _resolution.register_trigger("add_stack", "stack-state", 0, self, "_add_stack")

func _add_stack(event: Dictionary) -> void:
	var card: Dictionary = event.unit
	var name: String = event.name
	var amount: int = event.get("amount", 1)

	if not card.has("itemStacks"):
		card.itemStacks = {}

	for index in range(amount):
		card.itemStacks[name] = int(card.itemStacks.get(name, 0)) + 1
		_resolution.notify("stack_added", {"unit": card, "name": name, "amount": 1})

	var visual: Dictionary = _queries.visual_card(card)

	visual.merge({"text": name + " +" + str(amount), "positive": true})
	_events.append("status", visual)
