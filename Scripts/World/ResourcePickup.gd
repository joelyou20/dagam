extends Interactable
var instance_id := ""
var record: Dictionary

func _ready() -> void:
	var item: ItemResource = load(record.path)
	var sprite := Sprite3D.new()

	sprite.texture = item.icon
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = (
		WorldGrid.CELL_SIZE * 0.8 / maxi(1, item.icon.get_height()) if item.icon else 0.01
	)
	sprite.position.y = WorldGrid.CELL_SIZE * 0.4
	add_child(sprite)
	var area := Area3D.new()

	area.name = "Area3D"
	area.collision_layer = 0
	area.collision_mask = 1
	var collider := CollisionShape3D.new()
	var shape := SphereShape3D.new()

	shape.radius = WorldGrid.CELL_SIZE
	collider.shape = shape
	area.add_child(collider)
	add_child(area)
	interaction_priority = 3
	super._ready()

func _on_interact() -> void:
	InventoryManager.pick_up(instance_id)
