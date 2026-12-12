extends RefCounted
const DEPENDENCIES := ["match", "queries", "events"]
var _match: BattleMatchState
var _queries: BattleQueries
var _events: BattleEvents

func _init(
	match_service: BattleMatchState, queries_service: BattleQueries, events_service: BattleEvents
) -> void:
	_match = match_service
	_queries = queries_service
	_events = events_service

func options(side: int, _card: Dictionary, _effect: CardEffect) -> Array:
	var result := []

	for slot in range(_match.data.players[side].board.size()):
		result.append({"slot": slot, "label": "Lily Pad"})

	return result

func apply_spell(job: Dictionary, effect: CardEffect) -> void:
	var game := _match.data
	var slot: int = job.option.slot

	if slot < 0 or slot >= game.rules.slots:
		return

	if not game.has("shoreLilyPads"):
		game.shoreLilyPads = [[], []]

	if not game.shoreLilyPads[job.owner].any(func(existing): return existing == slot):
		game.shoreLilyPads[job.owner].append(slot)

	if not game.has("slotTypeEffects"):
		game.slotTypeEffects = [{}, {}]

	game.slotTypeEffects[job.owner][str(slot)] = effect.snapshot()

	_events.append(
		"status",
		{
			"source": _queries.visual_card(job.card),
			"owner": job.owner,
			"slot": slot,
			"text": "Lily Pad",
			"positive": true
		}
	)
