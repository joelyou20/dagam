class_name WildlifeMovementContext
extends RefCounted
## Global pixel coordinates and a scene-scoped occupancy query; no singleton access.
var position := Vector2.ZERO
var anchor := Vector2.ZERO
var threat := Vector2.INF
var footprint := Vector2i.ONE
var can_enter: Callable
var random: RandomNumberGenerator
