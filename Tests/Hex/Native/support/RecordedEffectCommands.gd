extends RefCounted
## Adapts historical command names in recorded fixtures, never runtime input.
const OPERATIONS := {
	"item":
	{
		"heal": "heal",
		"buff": "buff-attack",
		"clean": "restore-unit",
		"worm": "sacrifice-recover-type",
		"destroyOne": "destroy-unit",
		"destroyTrinket": "destroy-trinket",
		"seagull": "exile-discard-type-entry",
		"garbageStart": "sacrifice-recover-start",
		"garbageRecover": "sacrifice-recover-choice",
		"recoverItem": "recover-card",
		"recycle": "recycle"
	},
	"town":
	{
		"scratch": "protect-with-stack",
		"tombstone": "death-stack-draw",
		"putCat": "deploy-type-from-deck",
		"recover": "recover-unit-type",
		"returnFish": "return-type-unit",
		"heal": "heal-with-source",
		"increaseStack": "increase-stack"
	},
	"shore":
	{
		## Adapts historical command names in recorded fixtures, never runtime input.
		"well": "draw-on-enemy-second-draw",
		"sign": "loot",
		"chicken": "summon",
		"mark": "mark-target",
		"frog": "sacrifice-type-entry",
		"fence": "discard-for-shield-start",
		"discard": "discard-card",
		"fencePay": "discard-for-shield-pay",
		"berries": "sacrifice-lane-buff",
		"inevitable": "destroy-marked",
		"dollar": "sacrifice-return-unit"
	}
}

static func translate(value: Variant) -> Variant:
	if value is Array:
		return value.map(translate)

	if not value is Dictionary:
		return value

	var result := {}

	for key in value:
		result[key] = translate(value[key])

	var kind: String = result.get("kind", "")

	if OPERATIONS.has(kind) and OPERATIONS[kind].has(result.get("op", "")):
		result.op = OPERATIONS[kind][result.op]
		result.kind = "effect"

	# Historical fixtures stored only occupied pad slots. Current slots store
	# the configured effect, so arbitrary unit types and magnitudes can be authored.

	if result.has("shoreLilyPads") and not result.has("slotTypeEffects"):
		result.slotTypeEffects = [{}, {}]

		for side in range(2):
			for slot in result.shoreLilyPads[side]:
				result.slotTypeEffects[side][str(int(slot))] = {
					"kind": CardEffect.Kind.SLOT_TYPE_ATTACK,
					"amount": 1,
					"unit_type": "Amphibean",
					"stack_name": "",
					"card_id": ""
				}

	return result
