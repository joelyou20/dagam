extends RefCounted
const Factory = preload("res://Scripts/Sprites/WorldSpriteFactory.gd")

static func next_spawn(spawn_random: RandomNumberGenerator, species: String) -> bool:
	var settings := Factory.sprite_resource(species)

	if settings == null or settings.spawn_chance <= 0:
		return false

	var random := RandomNumberGenerator.new()

	for candidate in range(100):
		random.seed = candidate

		if random.randf() < settings.spawn_chance:
			spawn_random.seed = candidate

			return true

	return false
