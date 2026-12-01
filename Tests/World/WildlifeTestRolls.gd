extends RefCounted
const Factory = preload("res://Scripts/Wildlife/WildlifeFactory.gd")

static func next_spawn(manager: Node, species: String) -> bool:
	var definition := Factory.definition(species)

	if definition == null or definition.chance <= 0:
		return false

	var random := RandomNumberGenerator.new()

	for candidate in range(100):
		random.seed = candidate

		if random.randf() < definition.chance:
			manager.random.seed = candidate

			return true

	return false
