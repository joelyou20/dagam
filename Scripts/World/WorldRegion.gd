class_name WorldRegion
extends Resource
const Delivery = preload("res://Scripts/Quests/ItemDelivery.gd")
const Puzzle = preload("res://Scripts/Puzzles/PressurePlateReward.gd")
const Reward = preload("res://Scripts/Quests/OnceReward.gd")
@export var delivery_quest: QuestResource
@export var delivery: Delivery
@export var puzzle: Puzzle
@export var rival_reward: Reward
@export var fall_recovery_enabled := false
@export var fall_limit := -2.0
@export var safe_floor_minimum := -0.1
@export var recovery_position := Vector3.ZERO
@export var placement_bounds := Rect2()
@export var puzzle_plate := Vector3.ZERO
@export var bed_position := Vector3.ZERO
@export var renewable_items: Array[String] = []
@export_file("*.json") var placements := ""

func contains(point: Vector3) -> bool:
	return (
		placement_bounds.size == Vector2.ZERO
		or placement_bounds.has_point(Vector2(point.x, point.z))
	)
