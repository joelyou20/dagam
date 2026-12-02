extends RefCounted
## Card inspection renders snapshots without retaining controller or actor references.
var preview: TextureRect
var statuses: RefCounted
var definitions: Dictionary = {}
var descriptions: Array = []

func _init(card_preview: TextureRect, status_view: RefCounted) -> void:
	preview = card_preview
	statuses = status_view

func synchronize(card_definitions: Dictionary, keyword_definitions: Array) -> void:
	definitions = card_definitions.duplicate(true)
	descriptions = keyword_definitions.duplicate(true)

func show_card(
	c: Dictionary, selection: Dictionary, card_rects: Dictionary, bounds: Vector2, pointer: Vector2
) -> void:
	if c.is_empty():
		return

	preview.show_card(c.id)
	var effects: Array = c.get("statuses", []).duplicate()
	var keywords := keywords_for(c.id)

	if not selection.is_empty() and c.get("uid", "") == selection.source.get("uid", ""):
		effects.append(
			{
				"id": "resolving",
				"name": "Resolving ability",
				"amount": 0,
				"description": selection.label
			}
		)

	var height = clampf(bounds.y * 0.76, 300, 760)

	if not effects.is_empty() or not keywords.is_empty():
		height = minf(height, maxf(120, (bounds.x - minf(235, bounds.x * 0.3) - 68) * 1.5))

	preview.size = Vector2(height * 2.0 / 3.0, height)
	var source = card_rects.get(c.get("uid", ""))
	var point = c.get("picker_point", pointer)

	if source is Rect2 and not c.has("picker_point"):
		point = source.get_center()

	var x = point.x + 65 if point.x < bounds.x * 0.58 else point.x - preview.size.x - 65

	preview.position = Vector2(
		clampf(x, 12, bounds.x - preview.size.x - 12),
		clampf(point.y - height * 0.5, 12, bounds.y - height - 12)
	)

	if not effects.is_empty() or not keywords.is_empty():
		preview.position.x = clampf(
			preview.position.x,
			12,
			maxf(12, bounds.x - preview.size.x - minf(235, bounds.x * 0.3) - 44)
		)

	preview.visible = true
	statuses.show_effects(effects, Rect2(preview.position, preview.size), bounds, keywords)

func keywords_for(id: String) -> Array:
	var result: Array = []
	var used := {}

	for region in preview.regions.get(id, []):
		var keyword: String = region.keyword

		if not used.has(keyword):
			used[keyword] = true
			result.append(
				{
					"id": "keyword-" + keyword.to_lower(),
					"name": keyword,
					"description": preview.descriptions.get(keyword, ""),
					"amount": 0
				}
			)

	if result.is_empty():
		for tag in definitions.get(id.trim_suffix("-FA").trim_suffix("-IR"), {}).get(
			"keywords", []
		):
			for description in descriptions:
				if description.id == tag.id:
					result.append(
						{
							"id": tag.id,
							"name": description.name,
							"description": description.description,
							"amount": tag.get("value", 0)
						}
					)

	return result
