extends Node
signal tracking_changed
const Progress = preload("res://Scripts/Progression/QuestProgress.gd")
var active_quests: Dictionary = {}
var completed_quests: Array[String] = []
var progress := Progress.new()
var _quest_resources: Dictionary = {}
var _instances: Dictionary = {}
var _completing := false
var _tracked_quest_id := ""

func accept_quest(quest_name: QuestData.QuestName) -> void:
	if quest_name > QuestData.QuestName.UNSET and quest_name < QuestData.QuestName.size():
		accept_quest_id(QuestData.QuestName.keys()[quest_name])

func accept_quest_id(id: String) -> void:
	var quest := get_quest_by_id(id)

	if quest == null or active_quests.has(quest.id) or completed_quests.has(quest.id):
		return

	if quest.acceptance_rewards.is_empty():
		_accept(quest)
	else:
		var result := CardManager.apply_and_save(_accept.bind(quest), false)

		if not result.ok:
			return

	validate_active_quest_requirements()
	tracking_changed.emit()

func _accept(quest: QuestResource) -> Dictionary:
	var reward := _grant_rewards(quest.acceptance_rewards)

	if not reward.ok:
		return reward

	active_quests[quest.id] = quest

	if tracked_quest() == quest:
		_tracked_quest_id = quest.id

	progress.set_state(quest.id, QuestResource.QuestState.ACTIVE)
	_sync_views()

	return {"ok": true}

func complete_quest(quest_id: String) -> bool:
	if _completing or not active_quests.has(quest_id) or completed_quests.has(quest_id):
		return false

	var quest: QuestResource = active_quests[quest_id]

	if not _objectives_met(quest):
		return false

	_completing = true
	var result: Dictionary = CardManager.apply_and_save(_complete.bind(quest), false)

	_completing = false
	_sync_views()
	tracking_changed.emit()

	return result.ok

func _complete(quest: QuestResource) -> Dictionary:
	if quest.turn_in_card != null:
		if quest.turn_in_amount <= 0:
			return {"ok": false, "message": "Invalid quest card requirement."}

		if not CardManager.spend_cards(quest.turn_in_card.id, quest.turn_in_amount):
			return {"ok": false, "message": "You do not have enough cards to turn in."}

	var reward := _grant_rewards(quest.rewards)

	if not reward.ok:
		return reward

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

		complete_quest(id)

func _objectives_met(quest: QuestResource) -> bool:
	return (
		quest.requirements.all(func(requirement): return requirement.validate_requirements())
		and quest.objectives.all(func(objective): return objective.is_complete())
	)

func tracked_quest() -> QuestResource:
	if active_quests.has(_tracked_quest_id) and _tracked_quest_id not in completed_quests:
		return active_quests[_tracked_quest_id]

	var ids := active_quests.keys()

	ids.reverse()

	for id in ids:
		if id not in completed_quests:
			return active_quests[id]

	return null

func track_quest(id: String) -> void:
	if id == _tracked_quest_id or not active_quests.has(id) or id in completed_quests:
		return

	_tracked_quest_id = id
	tracking_changed.emit()

func save_quests() -> Dictionary:
	var tracked := tracked_quest()

	return {
		"active": active_quests.keys(),
		"completed": completed_quests.duplicate(),
		"tracked": tracked.id if tracked != null else ""
	}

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

	var tracked = data.get("tracked", "")

	return (
		tracked is String
		and (
			tracked.is_empty()
			or (tracked in data.get("active", []) and tracked not in data.get("completed", []))
		)
	)

func load_quests(data: Dictionary) -> bool:
	if not valid_quests(data):
		return false

	active_quests.clear()
	_tracked_quest_id = data.get("tracked", "")
	completed_quests.assign(data.get("completed", []))
	progress.restore(data.get("active", []), completed_quests)

	for id in data.get("active", []):
		var quest := get_quest_by_id(id)

		if quest != null:
			active_quests[id] = quest

	_sync_views()
	tracking_changed.emit()

	return true

func _sync_views() -> void:
	for id in _instances:
		_instances[id].state = progress.state_of(id, _quest_resources[id].state)


## The caller owns the save boundary for this reward and its completion state.

func grant_reward_during_change(reward: QuestReward) -> Dictionary:
	return reward.grant(
		CardManager.grant_cards_for_object, PlayerManager.add_xp, CardManager.blank_cards.grant
	)

func _grant_rewards(rewards: Array[QuestReward]) -> Dictionary:
	for reward in rewards:
		if reward == null or not reward.valid_reward():
			return {"ok": false, "message": "Invalid quest reward."}

		var result := grant_reward_during_change(reward)

		if not result.ok:
			return result

	return {"ok": true}
