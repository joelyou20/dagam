class_name WorldRegion
extends Resource
const Delivery = preload("res://Scripts/Quests/ItemDelivery.gd")
@export var delivery_quest: QuestResource
@export var delivery: Delivery
@export var renewable_items: Array[String] = []
