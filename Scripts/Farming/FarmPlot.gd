extends Node2D
var _stage := ""

func configure(plot: Dictionary) -> void:
	var mature := AlchemyManager.farming.ready(
		AlchemyManager.farming.key(WorldGrid.position_of(plot.position), plot.scene),
		AlchemyManager.progress.state.day
	)
	var stage := str(plot.get("seed", "")) + str(mature)

	if stage == _stage:
		return

	_stage = stage
	$Crop.hide()
	$Sprout.hide()

	if not plot.has("planted"):
		return

	add_to_group("grid_obstacle")

	var item: String = AlchemyManager.farming.crop_for_seed(plot.seed).item_id

	if mature:
		$Crop.item_id = item
		$Crop.instance_id = plot.crop
		$Crop.show()
		$Crop.refresh_definition()
	else:
		$Sprout.texture = AlchemyManager.sprite(item)
		$Sprout.show()
