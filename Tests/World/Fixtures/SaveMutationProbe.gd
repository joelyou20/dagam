extends Node
## Models an old actor updating its domain record while its level fades out.
var mutate: Callable
var completed := false

func _process(_delta: float) -> void:
	if SceneManager.is_loading and not completed:
		completed = true
		mutate.call()
