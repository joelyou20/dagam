class_name AlchemyCardDefinition
extends Resource
## Authored rules definition; ownership, HP changes and stacks belong to instances.
@export var id := ""
@export var display_name := ""
@export var rarity := "Common"
@export var card_type := ""
@export var subtype := ""
@export var rules_text := ""
@export var item_id := ""
@export var battle_behavior := ""
@export var attack := 0
@export var health := 0
@export var unit_types: Array[String] = []
@export var keywords: Array[Dictionary] = []
@export var properties: Dictionary = {}

func snapshot() -> Dictionary:
	var result := properties.duplicate(true)

	result.merge(
		{
			"id": id,
			"name": display_name,
			"rarity": rarity,
			"card_type": card_type,
			"subtype": subtype,
			"rules": rules_text,
			"item_id": item_id,
			"unit_types": unit_types.duplicate(),
			"keywords": keywords.duplicate(true)
		},
		true
	)

	if not battle_behavior.is_empty():
		result.battle_behavior = battle_behavior

	if card_type == "Unit":
		result.attack = attack
		result.hp = health

	return result
