extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status", "resolution"]
const EFFECT := "strip-shield-on-combat"
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution

func _init(
	catalog: BattleCardCatalog,
	queries: BattleQueries,
	status: BattleStatusService,
	resolution: BattleResolution
) -> void:
	_catalog = catalog
	_queries = queries
	_status = status
	_resolution = resolution

func install() -> bool:
	return _resolution.register_trigger("before_shield", EFFECT, 20, self, "_before_shield")

func _before_shield(event: Dictionary) -> void:
	var source = event.hit.get("source")
	var target: Dictionary = event.target

	if not event.hit.get("combat", false) or source == null or source.owner == target.owner:
		return

	for gear in _queries.gear(source):
		if _catalog.has_effect(gear, EFFECT):
			_status.clear_shield(target)

			return
