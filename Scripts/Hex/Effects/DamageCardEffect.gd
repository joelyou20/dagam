extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "damage"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _damage: HexBattleDamageService

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	damage_service: HexBattleDamageService
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_damage = damage_service

func options(side: int, _card: Dictionary, effect: CardEffect) -> Array:
	var result := []

	for target in _queries.units():
		if not _queries.spell_targetable(target):
			continue

		if not effect.unit_type.is_empty() and not _catalog.has_type(target, effect.unit_type):
			continue

		if not (target.owner != side):
			continue

		result.append({"target": target.uid, "label": _queries.name_of(target)})

	return result

func apply_spell(job: Dictionary, effect: CardEffect) -> void:
	_damage.ability_damage(job.owner, job.option.target, effect.amount, job.card, {"special": true})
