@tool
class_name CardEffect
extends Resource
## Immutable effect selection and parameters. Handlers are provided by the battle registry.
enum Kind {
	ACCUMULATE_LANE_BUFF,
	AERIAL,
	ALLY_TYPE_RESILIENT,
	AMBUSH,
	ATTACK_BACK_ENTRY,
	ATTACK_BEHIND,
	ATTACK_BUFF,
	ATTACK_HEALTH_BUFF,
	ATTACK_IF_ALLY_TYPE,
	ATTACK_ON_DRAW,
	ATTACK_ON_RECYCLE,
	ATTACK_PER_ALLY_TYPE,
	ATTACK_PER_DISCARD_UNIT,
	CLEANSE,
	COIN_HEAL_OR_WEAKEN,
	COIN_STUN_COMBAT,
	DAMAGE,
	DEATH_STACK_DRAW,
	DEPLOY_TYPE_FROM_DECK_ENTRY,
	DESTROY_ENTRY,
	DESTROY_TRINKET_DEATH,
	DISCARD_FOR_SHIELD,
	DOOMED,
	DOUBLE_ATTACK_THEN_STUN,
	DRAW,
	DRAW_ON_DEATH,
	DRAW_ON_ENEMY_SECOND_DRAW,
	DRAW_ON_ENTRY,
	DRAW_ON_TYPE_GEARED,
	EXILE_DISCARDS_FIELD,
	EXILE_DISCARD_TYPE_ENTRY,
	EXPENDABLE,
	FIELD_AMBUSH,
	FIELD_ATTACK_TYPE,
	FIELD_GEAR_CAPACITY,
	FIELD_SHIELDED_REFLECT,
	FOLLOW_UP,
	GEAR_ATTACK,
	GEAR_CAPACITY,
	GEAR_WARD,
	HEAL,
	HEAL_COMBAT_DAMAGE,
	HEAL_ON_DRAW,
	HEAL_ON_STACK,
	IGNORE_SMALL_COMBAT_DAMAGE,
	INANIMATE,
	INCREASE_STACK_ON_SPELL,
	INVISIBLE,
	LARGE,
	LOOT_PRE_PHASE,
	MARK_AND_DESTROY,
	MILL_BEFORE_DRAW,
	PENETRATE,
	PREVENT_TYPE_STUN,
	RANGED,
	RECOVER_TYPE_ON_KILL,
	RECYCLE,
	REFLECT,
	REGENERATION,
	REPLACE_HANDS,
	RESILIENT,
	RESTORE,
	RESTORE_ENTRY,
	RESTRICT_ENEMY_LANE,
	RETURN_TYPE_ON_ATTACK,
	SACRIFICE_RECOVER_CARD,
	SACRIFICE_RECOVER_TYPE,
	SACRIFICE_RETURN_UNIT,
	SACRIFICE_TYPE_ENTRY,
	SCRY_START,
	SHIELD,
	SHIELD_ALLY_TYPE_ENTRY,
	SHIELD_ENTRY,
	SHIELD_FRONT_ENTRY,
	SHIELD_IF_ALLY_TYPE,
	SHIELD_ON_ALLY_ENTRY,
	SHIELD_PER_ALLY_TYPE,
	SLEEP,
	SLOT_DAMAGE,
	SLOT_TYPE_ATTACK,
	SPLIT_LANE_DAMAGE,
	SPRINT,
	SPRINT_IF_ALLY_TYPE,
	STACK_SPELL_PROTECTION,
	STACK_THEN_SHIELD,
	STALWART,
	STALWART_PER_SPELL,
	SUMMON_PRE_PHASE,
	WARD,
	STRIP_SHIELD_ON_COMBAT,
	DRAW_ON_QUIET_TURN
}
@export var kind: Kind = Kind.DAMAGE
@export var amount := 1
@export var unit_type := ""
@export var stack_name := ""
@export var card_id := ""

func _validate_property(property: Dictionary) -> void:
	if property.name == "kind":
		var choices: Array[String] = []

		for label in Kind:
			if Kind[label] not in [Kind.FOLLOW_UP, Kind.INVISIBLE]:
				choices.append("%s:%d" % [label, Kind[label]])

		property.hint_string = ",".join(choices)

func key() -> String:
	return Kind.keys()[kind].to_lower().replace("_", "-")

func snapshot() -> Dictionary:
	return {
		"kind": kind,
		"amount": amount,
		"unit_type": unit_type,
		"stack_name": stack_name,
		"card_id": card_id
	}

static func from_data(data: Dictionary) -> CardEffect:
	var result := CardEffect.new()

	result.kind = int(data.kind)
	result.amount = int(data.get("amount", 1))
	result.unit_type = data.get("unit_type", "")
	result.stack_name = data.get("stack_name", "")
	result.card_id = data.get("card_id", "")

	return result

func keyword_id() -> String:
	var keywords := {
		Kind.SPRINT: "sprint",
		Kind.RANGED: "ranged",
		Kind.SHIELD_ENTRY: "shield",
		Kind.RESILIENT: "resilient",
		Kind.REGENERATION: "regeneration",
		Kind.WARD: "ward",
		Kind.DOOMED: "doomed",
		Kind.AMBUSH: "ambush",
		Kind.LARGE: "large",
		Kind.RECYCLE: "recycle",
		Kind.EXPENDABLE: "expendable",
		Kind.INANIMATE: "inanimate",
		Kind.AERIAL: "aerial",
		Kind.FOLLOW_UP: "follow-up",
		Kind.PENETRATE: "penetrate",
		Kind.RESTORE: "restore",
		Kind.INVISIBLE: "invisible",
		Kind.STALWART: "stalwart",
		Kind.REFLECT: "reflect"
	}

	return keywords.get(kind, "")

static func valid_data(data: Variant) -> bool:
	if not data is Dictionary or not _integer(data.get("kind")) or not _integer(data.get("amount")):
		return false

	if data.kind < 0 or data.kind >= Kind.size():
		return false

	for key in ["unit_type", "stack_name", "card_id"]:
		if not data.get(key) is String:
			return false

	if data.amount < 1 and int(data.kind) != Kind.ATTACK_BUFF:
		return false

	return from_data(data).configuration_errors().is_empty()

func configuration_errors() -> Array[String]:
	var errors: Array[String] = []

	if kind in [Kind.FOLLOW_UP, Kind.INVISIBLE]:
		errors.append("Effect kind has no implementation")

	if (
		(
			kind
			in [
				Kind.HEAL_ON_STACK,
				Kind.ACCUMULATE_LANE_BUFF,
				Kind.DEATH_STACK_DRAW,
				Kind.STACK_SPELL_PROTECTION,
				Kind.STACK_THEN_SHIELD
			]
		)
		and stack_name.is_empty()
	):
		errors.append("Effect requires a stack name")

	if (
		(
			kind
			in [
				Kind.ALLY_TYPE_RESILIENT,
				Kind.ATTACK_IF_ALLY_TYPE,
				Kind.ATTACK_PER_ALLY_TYPE,
				Kind.DEPLOY_TYPE_FROM_DECK_ENTRY,
				Kind.DRAW_ON_TYPE_GEARED,
				Kind.EXILE_DISCARD_TYPE_ENTRY,
				Kind.FIELD_ATTACK_TYPE,
				Kind.RECOVER_TYPE_ON_KILL,
				Kind.RETURN_TYPE_ON_ATTACK,
				Kind.SACRIFICE_RECOVER_TYPE,
				Kind.SACRIFICE_TYPE_ENTRY,
				Kind.SHIELD_ALLY_TYPE_ENTRY,
				Kind.SHIELD_IF_ALLY_TYPE,
				Kind.SHIELD_ON_ALLY_ENTRY,
				Kind.SHIELD_PER_ALLY_TYPE,
				Kind.SLOT_TYPE_ATTACK,
				Kind.SPRINT_IF_ALLY_TYPE,
				Kind.STACK_SPELL_PROTECTION
			]
		)
		and unit_type.is_empty()
	):
		errors.append("Effect requires a unit type")

	if kind == Kind.SUMMON_PRE_PHASE and card_id.is_empty():
		errors.append("Summoning requires a referenced card")

	if kind == Kind.PREVENT_TYPE_STUN and card_id.is_empty() and unit_type.is_empty():
		errors.append("Stun prevention requires a unit type or referenced card")

	return errors

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == int(value)
