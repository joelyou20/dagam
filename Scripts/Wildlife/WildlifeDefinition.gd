extends Resource
@export var item_id := ""
@export var actor_scene: PackedScene
@export var source_items: Array[String] = []
@export_enum("nearby", "pickup") var trigger := "nearby"
@export_range(0.0, 1.0) var chance := 0.1
@export var allow_source_cell := false
