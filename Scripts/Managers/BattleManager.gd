extends Node
## Starts card encounters and restores exploration; no RPG combat adapters remain.
signal battle_ended(outcome: String, source: String)
var encounter_active := false
var _encounter: BattleEncounterResource
var _source := ""
var _player_state: Dictionary = {}

func start_encounter(encounter: BattleEncounterResource, source := "", seed := 0) -> bool:
	if encounter_active or encounter == null or InteractionHandler.is_blocked():
		return false

	if not encounter.repeatable and FlagManager.is_flag_set(encounter.completion_flag):
		return false

	if not BattleSessionManager.start_encounter(encounter, source, seed):
		return false

	_encounter = encounter
	_source = source
	encounter_active = true
	_freeze_player()
	BattleSessionManager.open_battle()

	return true

func _freeze_player() -> void:
	InteractionHandler.block("battle")
	var player := PlayerManager.get_player_node() as CharacterBody2D

	if player == null:
		return

	_player_state = {
		"visible": player.visible,
		"physics": player.is_physics_processing(),
		"layer": player.collision_layer,
		"mask": player.collision_mask
	}
	player.get_node("Movement").stop()
	player.hide()
	player.set_physics_process(false)
	player.collision_layer = 0
	player.collision_mask = 0

func _restore_player() -> void:
	InteractionHandler.unblock("battle")
	var player := PlayerManager.get_player_node() as CharacterBody2D

	if player != null and not _player_state.is_empty():
		player.visible = _player_state.visible
		player.set_physics_process(_player_state.physics)
		player.collision_layer = _player_state.layer
		player.collision_mask = _player_state.mask

	_player_state.clear()

func end_battle() -> void:
	if not encounter_active or BattleSessionManager.session.state.get("winner") == null:
		return

	var winner: int = BattleSessionManager.session.state.winner
	var outcome := "victory" if winner == 0 else "draw" if winner == -1 else "defeat"

	if outcome == "victory":
		var reward: Dictionary = CardManager.apply_and_save(_reward)

		if not reward.ok:
			return

	_complete(outcome)

func _reward() -> Dictionary:
	PlayerManager.add_xp(_encounter.xp_reward)

	if not _encounter.completion_flag.is_empty():
		FlagManager.set_flag(_encounter.completion_flag)

	return (
		QuestManager.grant_reward_during_change(_encounter.victory_reward)
		if _encounter.victory_reward != null
		else {"ok": true}
	)

func attempt_to_flee() -> void:
	if encounter_active:
		_complete("fled")

func _complete(outcome: String) -> void:
	var source := _source

	abort_encounter()
	battle_ended.emit(outcome, source)

func abort_encounter(clear_match := true) -> void:
	BattleSessionManager.close_battle(true)
	_restore_player()
	encounter_active = false
	_encounter = null
	_source = ""

	if clear_match:
		BattleSessionManager.session.clear()

func resume_encounter() -> void:
	var metadata := BattleSessionManager.encounter_metadata()

	if (
		metadata.is_empty()
		or metadata.get("scene_path") != SceneManager.current_scene.scene_file_path
	):
		return

	_encounter = load(metadata.resource_path) as BattleEncounterResource

	if _encounter == null:
		return

	_source = metadata.get("source", "")
	encounter_active = true
	_freeze_player()
	BattleSessionManager.open_battle.call_deferred()
