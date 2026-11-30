extends RefCounted
## Crop operations accept scene configuration and crop resources; persistence is separate.
var state: Dictionary
var positions: Array[Vector3]
var crop: Resource

func _init(data: Dictionary, plots: Array[Vector3], definition: Resource) -> void:
	state = data
	positions = plots
	crop = definition

func prepare(index: int, manager: Node) -> Dictionary:
	if not _plot_index(index) or not state.plots[index].is_empty():
		return failure("This plot is already prepared.")

	if manager.ledger.rock_at(positions[index], WorldGrid.CELL_SIZE * 0.7):
		return failure("Clear the rock from this plot first.")

	state.plots[index] = {"prepared": true}

	return {"ok": true}

func plant(index: int) -> Dictionary:
	if not _plot_index(index) or not state.plots[index].get("prepared", false):
		return failure("Prepare the soil first.")

	if state.seeds <= 0 or state.plots[index].has("planted"):
		return failure("You need a seed and an empty prepared plot.")

	state.seeds -= 1
	state.serial += 1
	state.plots[index] = {
		"prepared": true,
		"planted": state.day,
		"crop": "crop/" + crop.item_id + "/" + str(int(state.serial))
	}

	return {"ok": true}

func harvest(index: int, as_card: bool, manager: Node) -> Dictionary:
	if not ready(index):
		return failure("This crop is not ready to harvest.")

	var id: String = state.plots[index].crop

	state.plots[index] = {"prepared": true}
	state.seeds += crop.returned_seeds

	if as_card:
		return manager.ledger.capture(id, crop.item_id, manager)

	return manager.ledger.take(id, crop.item_id, manager)

func ready(index: int) -> bool:
	return (
		_plot_index(index)
		and state.plots[index].has("planted")
		and state.day >= state.plots[index].planted + crop.growth_days
	)

func _plot_index(index: int) -> bool:
	return index >= 0 and index < positions.size()

func failure(message: String) -> Dictionary:
	return {"ok": false, "message": message}
