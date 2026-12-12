class_name BattleStandardRules
extends Resource
## Immutable authored rules; mutable match state is owned by a battle instance.
@export var deck_size := 20
@export var opening_size := 5
@export var columns := 3
@export var slots := 6
@export var artifact_slots := 2
@export var loss_limit := 6
@export var exposure_limit := 3
@export var round_limit := 60

func snapshot() -> Dictionary:
	return {
		"id": "standard",
		"name": "Standard",
		"deckSize": deck_size,
		"opening": opening_size,
		"columns": columns,
		"slots": slots,
		"artifactSlots": artifact_slots,
		"losses": loss_limit,
		"minCreatures": 0
	}
