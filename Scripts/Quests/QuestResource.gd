class_name QuestResource
extends Resource

enum QuestState { OPEN, ACTIVE, COMPLETED, LOCKED, FAILED }

@export var id: String
@export var title: String
@export var description: String
@export var state: QuestState = QuestState.OPEN
@export var requirements: Array[QuestRequirement]
@export var objectives: Array[QuestObjective]
@export var rewards: Array[QuestReward]
