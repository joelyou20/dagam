extends Node
const Progress = preload("res://Scripts/Progression/QuestProgress.gd")
var active_quests: Dictionary = {}
var completed_quests: Array[String] = []
var progress := Progress.new()
var _quest_resources: Dictionary = {}
var _instances: Dictionary = {}
var _completing := false
var _transaction: Callable
var _grant_reward: Callable
var _spend_cards: Callable

func configure_transactions(
	transaction: Callable, grant_reward: Callable, spend_cards: Callable
) -> void:
	_transaction = transaction
	_grant_reward = grant_reward
	_spend_cards = spend_cards

func accept_quest(quest_name: QuestData.QuestName) -> void:
	if quest_name > QuestData.QuestName.UNSET and quest_name < QuestData.QuestName.size():
		accept_quest_id(QuestData.QuestName.keys()[quest_name])

func accept_quest_id(id: String) -> void:
	var quest := get_quest_by_id(id)

	if quest == null or active_quests.has(quest.id) or completed_quests.has(quest.id):
		return

	active_quests[quest.id] = quest
	progress.set_state(quest.id, QuestResource.QuestState.ACTIVE)
	_sync_views()
	validate_active_quest_requirements()

func complete_quest(quest_id: String) -> bool:
	if (
		_completing
		or not active_quests.has(quest_id)
		or completed_quests.has(quest_id)
		or not _transaction.is_valid()
		or not _grant_reward.is_valid()
	):
		return false

	var quest: QuestResource = active_quests[quest_id]

	if (
		quest.turn_in_card != null
		and (
			not quest.requirements.all(
				func(requirement): return requirement.validate_requirements()
			)
			or not quest.objectives.all(func(objective): return objective.is_complete())
		)
	):
		return false

	if not quest.rewards.all(func(reward): return reward != null and reward.valid_reward()):
		return false

	_completing = true
	var result: Dictionary = _transaction.call(_complete.bind(quest), false)

	_completing = false
	_sync_views()

	return result.ok

func _complete(quest: QuestResource) -> Dictionary:
	if quest.turn_in_card != null:
		if quest.turn_in_amount <= 0 or not _spend_cards.is_valid():
			return {"ok": false, "message": "Invalid quest card requirement."}

		if not _spend_cards.call(quest.turn_in_card.id, quest.turn_in_amount):
			return {"ok": false, "message": "You do not have enough cards to turn in."}

	for reward in quest.rewards:
		var result: Dictionary = _grant_reward.call(reward)

		if not result.ok:
			return result

	progress.set_state(quest.id, QuestResource.QuestState.COMPLETED)
	completed_quests.append(quest.id)

	return {"ok": true}

func get_quest(quest_enum: QuestData.QuestName) -> QuestResource:
	if quest_enum <= QuestData.QuestName.UNSET or quest_enum >= QuestData.QuestName.size():
		return null

	return get_quest_by_id(QuestData.QuestName.keys()[quest_enum])

func get_quest_by_id(id: String) -> QuestResource:
	_register_quest_resources()

	if not _quest_resources.has(id):
		return null

	if not _instances.has(id):
		_instances[id] = _quest_resources[id].duplicate(true)

	var instance: QuestResource = _instances[id]

	instance.state = progress.state_of(id, _quest_resources[id].state)

	return instance

func _register_quest_resources() -> void:
	if not _quest_resources.is_empty():
		return

	var files := ResourceLoader.list_directory("res://Resources/Quests/")

	files.sort()

	for file in files:
		if not file.ends_with(".tres"):
			continue

		var quest_resource := load("res://Resources/Quests/" + file) as QuestResource

		if (
			quest_resource == null
			or quest_resource.id.is_empty()
			or _quest_resources.has(quest_resource.id)
		):
			push_error("Invalid or duplicate quest resource: " + file)
			continue

		_quest_resources[quest_resource.id] = quest_resource

func is_quest_active(quest: QuestData.QuestName) -> bool:
	var id: String = QuestData.QuestName.keys()[quest]

	return active_quests.has(id) and not completed_quests.has(id)

func validate_active_quest_objectives() -> void:
	validate_active_quest_requirements()

func validate_locked_quest_requirements() -> void:
	validate_active_quest_requirements()

func validate_active_quest_requirements() -> void:
	for id in active_quests.keys():
		if completed_quests.has(id):
			continue

		var quest: QuestResource = active_quests[id]

		if (
			quest.turn_in_card != null
			or (quest.requirements.is_empty() and quest.objectives.is_empty())
		):
			continue

		if (
			quest.requirements.all(func(r): return r.validate_requirements())
			and quest.objectives.all(func(o): return o.is_complete())
		):
			complete_quest(id)

func save_quests() -> Dictionary:
	return {"active": active_quests.keys(), "completed": completed_quests.duplicate()}

func valid_quests(data: Variant) -> bool:
	_register_quest_resources()

	if not data is Dictionary:
		return false

	for key in ["active", "completed"]:
		var entries = data.get(key, [])

		if not entries is Array:
			return false

		var seen := {}

		for id in entries:
			if not id is String or not _quest_resources.has(id) or seen.has(id):
				return false

			seen[id] = true

	return true

func load_quests(data: Dictionary) -> bool:
	if not valid_quests(data):
		return false

	active_quests.clear()
	completed_quests.assign(data.get("completed", []))
	progress.restore(data.get("active", []), completed_quests)

	for id in data.get("active", []):
		var quest := get_quest_by_id(id)

		if quest != null:
			active_quests[id] = quest

	_sync_views()

	return true

func _sync_views() -> void:
	for id in _instances:
		_instances[id].state = progress.state_of(id, _quest_resources[id].state)
