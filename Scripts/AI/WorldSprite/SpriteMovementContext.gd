class_name SpriteMovementContext
extends RefCounted
## Global pixel coordinates and a scene-scoped occupancy query; no singleton access.
var position := Vector2.ZERO
var anchor := Vector2.ZERO
var facing := Vector2.DOWN
var threat := Vector2.INF
var size_in_cells := Vector2i.ONE
var can_enter: Callable
var random: RandomNumberGenerator
