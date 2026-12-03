@tool
class_name CardResource
extends Resource
## Shared authored content. Quantities, positions, HP and stacks belong to runtime state.
@export var id := ""
@export var name := ""
@export_multiline var description := ""
@export var icon: Texture2D
@export_group("Battle")
@export_enum("Unit", "Spell", "Trinket", "Gear", "Battlefield") var card_type := "Spell"
@export_enum("Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic") var rarity := "Common"
@export var subtype := ""
@export_multiline var rules_text := ""
@export var attack := 0
@export var health := 0
@export var unit_types: Array[String] = []
@export var keywords: Array[Dictionary] = []
@export var battle_behavior := ""
@export var ward_grant := 0
@export_group("Print")
@export var number := 0
@export var set_id := "meadow-items"
@export var set_name := "Meadow"
@export_group("World")
@export var world_key := ""
@export var visual: CardSpriteResource
@export var sprite_index := 0
@export var height := 32.0
@export var footprint := Vector2i.ONE
@export var solid := false
@export var collision_size := Vector2.ZERO
@export var ground_sprite := false
@export var blocks_placement := true
@export var world_types: Array[String] = []
@export var interaction_priority := 3
@export var interaction_bias := 0.1
@export var stamina_restore := 0

func collision_dimensions(cell_size: float) -> Vector2:
	return (
		collision_size if collision_size != Vector2.ZERO else Vector2(footprint) * cell_size * 0.8
	)
