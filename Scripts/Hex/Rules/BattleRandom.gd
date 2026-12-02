class_name HexBattleRandom
extends RefCounted
## Saved 32-bit seeds replay the same draws on all supported platforms.
const MASK := 0xffffffff

static func next_value(state: Dictionary) -> float:
	state.seed = (int(state.seed) * 1664525 + 1013904223) & MASK

	return float(state.seed) / 4294967296.0

static func shuffled(state: Dictionary, source: Array) -> Array:
	var result := source.duplicate()

	for index in range(result.size() - 1, 0, -1):
		var other := floori(next_value(state) * (index + 1))
		var value = result[index]

		result[index] = result[other]
		result[other] = value

	return result
