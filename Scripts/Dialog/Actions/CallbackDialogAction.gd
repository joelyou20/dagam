extends DialogAction
var callback: Callable

func execute() -> void:
	if callback.is_valid():
		callback.call()
