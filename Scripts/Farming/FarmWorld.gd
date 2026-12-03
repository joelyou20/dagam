extends Node2D
## Reconciles player-created plots using a reusable scene; no level geometry is built here.
const PLOT = preload("res://Scenes/World/FarmPlot.tscn")
var _views := {}

func _ready() -> void:
	AlchemyManager.state_restored.connect(refresh)
	AlchemyManager.world_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var scene := get_parent().scene_file_path
	var desired := {}

	for id in AlchemyManager.farming.plots:
		var plot: Dictionary = AlchemyManager.farming.plots[id]

		if plot.scene != scene:
			continue

		desired[id] = true

		if not _views.has(id):
			var view := PLOT.instantiate()

			view.position = to_local(WorldGrid.position_of(plot.position))
			add_child(view)
			_views[id] = view

		_views[id].configure(plot)

	for id in _views.keys():
		if not desired.has(id):
			_views[id].queue_free()
			_views.erase(id)
