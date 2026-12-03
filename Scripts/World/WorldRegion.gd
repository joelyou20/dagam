class_name WorldRegion
extends Resource
const Delivery = preload("res://Scripts/Quests/ItemDelivery.gd")
const Puzzle = preload("res://Scripts/Puzzles/PressurePlateReward.gd")
const Reward = preload("res://Scripts/Quests/OnceReward.gd")
@export var delivery_quest: QuestResource
@export var delivery: Delivery
@export var puzzle: Puzzle
@export var rival_reward: Reward
@export var renewable_items: Array[String] = []
