extends Interactable
class_name InteractableMock

var interacted = false
var score = 1.0

func interact():
	interacted = true

func is_interactable() -> bool:
	return true

func get_interaction_score(_pos: Vector2, _dir: Vector2) -> float:
	return score
