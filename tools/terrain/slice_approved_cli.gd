extends SceneTree

func _initialize() -> void:
	load("res://tools/terrain/slice_approved.gd").slice()
	quit()
