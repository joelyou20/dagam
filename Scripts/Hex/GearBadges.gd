extends RefCounted
const SHADER = preload("res://Resources/Hex/Shaders/gear_badge.gdshader")

static func update(node: Node3D, card: Dictionary) -> void:
	var gear: Array = card.get("itemGear", []).duplicate()

	if card.get("eq") is Dictionary:
		gear.push_front(card.eq)

	var visual := node.get_node("Visual")
	var old := visual.get_node_or_null("GearBadges")
	var signature := JSON.stringify(gear)

	if old != null and old.get_meta("signature") == signature:
		return

	if old != null:
		visual.remove_child(old)
		old.queue_free()

	var badges := Node3D.new()

	badges.name = "GearBadges"
	badges.set_meta("signature", signature)
	visual.add_child(badges)

	for index in gear.size():
		var definition: Dictionary = AlchemyManager.cards.get(gear[index].get("id", ""), {})

		if definition.is_empty():
			continue

		var badge := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		var material := ShaderMaterial.new()
		var sprite := AlchemyManager.sprite(definition.item_id) as AtlasTexture

		plane.size = Vector2(0.58, 0.58)
		badge.mesh = plane
		badge.position = Vector3(-1.27, 0.22 + index * 0.015, -0.5 + index * 0.57)
		material.shader = SHADER
		# Copy only the atlas region, rather than displaying the entire item sheet.
		material.set_shader_parameter("sprite", ImageTexture.create_from_image(sprite.get_image()))
		badge.material_override = material
		badges.add_child(badge)
