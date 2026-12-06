class_name QuestResource
extends Resource

enum QuestState { OPEN, ACTIVE, COMPLETED, LOCKED, FAILED }

@export var id: String
@export var title: String
@export var description: String
@export var state: QuestState = QuestState.OPEN
@export var requirements: Array[QuestRequirement]
@export var objectives: Array[QuestObjective]
@export var acceptance_rewards: Array[QuestReward]
@export var rewards: Array[QuestReward]
@export var turn_in_card: CardResource
@export_range(1, 1000, 1, "or_greater") var turn_in_amount := 1
