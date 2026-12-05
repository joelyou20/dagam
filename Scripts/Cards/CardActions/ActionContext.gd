class_name WorldCardUseContext
extends RefCounted
## A single attempted use receives only its target, read state and allowed commands.
var card: CardResource
var point := Vector2.INF
var scene := ""
var sources: Array = []
var owned_copies: Array = []
var stamina := 0
var food_restored := 0
var max_stamina := 0
var food_daily_cap := 0
var footprint: Callable
var can_place: Callable
var eat: Callable
var materialize: Callable
