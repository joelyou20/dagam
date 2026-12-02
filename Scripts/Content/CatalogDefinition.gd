class_name AlchemyCatalogDefinition
extends Resource
## Generated from source_json by tools/content/import_catalog.gd.
@export_file("*.json") var source_json := "res://Resources/Alchemy/catalog.json"
@export var cards: Array[AlchemyCardDefinition] = []
@export var items: Array[AlchemyWorldItemDefinition] = []
@export var sprites: Array[ItemSpriteDefinition] = []
