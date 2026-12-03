class_name HexBattleDeckDefinition
extends Resource
@export var id := ""
@export var display_name := ""
@export var rank := ""
@export var cards: Array[String] = []

func snapshot() -> Dictionary:
	return {"id": id, "name": display_name, "rank": rank, "cards": cards.duplicate()}
