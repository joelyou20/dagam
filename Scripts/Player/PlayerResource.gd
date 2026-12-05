class_name PlayerResource
extends Resource
@export var id := "player"
@export var name := "Collector"
@export var portrait_texture: Texture2D
@export var level := 1
@export var experience := 0
@export var xp_to_next_level := 5
@export var xp_growth_rate := 1.35
@export_range(1, 1000, 1, "or_greater") var max_stamina := 100
@export_range(0, 1000, 1, "or_greater") var food_daily_cap := 30
@export var stamina := 100
@export var food_restored := 0
@export var day := 1
