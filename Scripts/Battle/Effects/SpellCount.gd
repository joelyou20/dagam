extends RefCounted
const DEPENDENCIES := ["match", "catalog", "resolution"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _resolution: BattleResolution

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	resolution_service: BattleResolution
) -> void:
	_match = match_service
	_catalog = catalog_service
	_resolution = resolution_service

func install() -> bool:
	return (
		_resolution.register_trigger("spell_cast", "spell-count", 30, self, "_record_spell")
		and _resolution.register_trigger("before_play", "spell-count", 29, self, "_before_play")
	)

func _record_spell(event: Dictionary) -> void:
	var game := _match.data
	var card: Dictionary = event.card

	if card.get("townCountedTurn", -1) == game.turn:
		return

	if game.get("townSpells", {}).get("turn", -1) != game.turn:
		game.townSpells = {"turn": game.turn, "count": 0}

	game.townSpells.count += 1
	card.townCountedTurn = game.turn

	_resolution.notify("spell_counted", event)

func _before_play(event: Dictionary) -> void:
	if _catalog.is_type(event.job.card, "Spell"):
		_record_spell(event.job)
