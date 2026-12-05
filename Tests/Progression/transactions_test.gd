extends Node
var checks := 0

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	PlayerManager.player.experience = 0
	PlayerManager.player.xp_to_next_level = 100
	AlchemyManager.save_path = "user://reward-transactions.json"
	AlchemyManager.load_collection({}, false)
	QuestManager.load_quests({})
	var definition := load("res://Resources/Quests/meadow_encore.tres") as QuestResource
	var quest := QuestManager.get_quest_by_id("MEADOW_ENCORE")
	var initial: int = definition.state

	QuestManager.accept_quest_id(quest.id)
	check(definition.state == initial, "Accepting never mutates the authored quest Resource")
	check(quest != definition, "Quest views are owned instances, not cached definitions")
	check(not QuestManager.complete_quest(quest.id), "Direct completion honors objectives")
	var rewards := quest.rewards.duplicate()

	for objective in quest.objectives:
		FlagManager.set_flag(FlagData.FlagName[objective.flag])

	var cards = load("res://Scripts/Quests/Rewards/QuestRewardCards.gd").new()

	cards.card = load("res://Resources/Cards/rock.tres")
	cards.amount = 2
	quest.rewards.append(cards)
	var before := AlchemyManager.save_collection()
	var path: String = AlchemyManager.save_path

	AlchemyManager.save_path = "user://missing-directory/rewards.json"
	check(not QuestManager.complete_quest(quest.id), "Failed persistence rejects completion")
	check(AlchemyManager.save_collection() == before, "XP, cards and completion roll back together")
	check(not QuestManager.completed_quests.has(quest.id), "Unpaid completion remains retryable")
	AlchemyManager.save_path = path
	check(
		QuestManager.complete_quest(quest.id), "The same quest can complete after storage recovers"
	)
	check(
		AlchemyManager.quantity("IT-001") == 2, "Successful completion grants the intended copies"
	)
	check(PlayerManager.player.experience == 25, "Successful completion grants XP once")
	check(not QuestManager.complete_quest(quest.id), "Completion cannot pay twice")
	var saved := AlchemyManager.save_collection()

	QuestManager.load_quests({})
	PlayerManager.player.experience = 0
	check(AlchemyManager.restore_snapshot(saved), "Committed story and collection restore together")
	check(
		QuestManager.completed_quests.has(quest.id),
		"Completion is part of the durable reward snapshot"
	)
	check(PlayerManager.player.experience == 25, "XP survives collection snapshot restoration")
	quest.rewards.assign(rewards)
	check(
		definition.rewards.size() == rewards.size(),
		"Runtime reward customization leaves definitions isolated"
	)
	var restored := {"count": 0}

	AlchemyManager.state_restored.connect(func(): restored.count += 1)
	before = AlchemyManager.save_collection()
	var rejected: Dictionary = AlchemyManager.apply_and_save(func(): return {"ok": false})

	check(not rejected.ok and restored.count == 0, "Rejected commands do not rebuild the world")
	check(
		AlchemyManager.save_collection() == before,
		"Rejected command leaves the complete state intact"
	)
	print("Reward transaction and definition isolation checks passed: ", checks)
	get_tree().quit()
