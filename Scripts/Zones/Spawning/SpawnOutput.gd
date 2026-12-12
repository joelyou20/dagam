class_name SpawnOutput
extends Node
signal spawned(actor: Node2D, fresh: bool)
@export var trigger: TriggerInteract
@export var parent_for_actor: Node2D
@export var rule: SpawnRule
@export var spawn_id := ""
@export var released_flag := ""
@export var disable_trigger_after_attempt := false
var _actor: Node2D

func _ready() -> void:
	if (
		trigger == null
		or parent_for_actor == null
		or rule == null
		or not rule.validation_errors().is_empty()
		or spawn_id.is_empty()
	):
		return

	trigger.activated.connect(_try_spawn)
	FlagManager.restored.connect(_restore)
	CardManager.state_restored.connect(_restore)
	SceneManager.scene_loaded.connect(_restore)

	if rule.frequency == SpawnRule.TriggerFrequency.DAILY:
		CardManager.world_changed.connect(_restore, CONNECT_DEFERRED)

	_restore.call_deferred()

func _attempt_key() -> String:
	var zone := get_parent()

	while zone != null and not zone is ZoneController:
		zone = zone.get_parent()

	var scene_path := zone.scene_file_path if zone != null else trigger.scene_file_path

	return Spawner.attempt_key(
		rule, "authored/%s/%s" % [scene_path, spawn_id], PlayerManager.player.day
	)

func _spawner() -> Spawner:
	return Spawner.new(CardManager.sprite_spawn_history.rolls, CardManager.random)

func _try_spawn() -> void:
	if not rule.matches_event(&"interact", trigger.global_position):
		return

	var key := _attempt_key()

	if _spawner().has_attempted(rule, key):
		return

	var result := CardManager.apply_and_save(
		func():
			var success := _spawner().attempt(rule, key)

			if success and not released_flag.is_empty():
				FlagManager.set_flag(released_flag)

			return {"ok": true, "spawned": success},
		false
	)

	if result.ok:
		if disable_trigger_after_attempt and rule.frequency != SpawnRule.TriggerFrequency.ALWAYS:
			trigger.is_enabled = false

		if result.spawned:
			_spawn(true)

func _restore() -> void:
	if rule.frequency == SpawnRule.TriggerFrequency.ALWAYS:
		return

	var key := _attempt_key()
	var released := (
		(not released_flag.is_empty() and FlagManager.is_flag_set(released_flag))
		or _spawner().succeeded(rule, key)
	)

	if disable_trigger_after_attempt:
		trigger.is_enabled = not (released or _spawner().has_attempted(rule, key))

	if released and not is_instance_valid(_actor):
		_spawn(false)
	elif not released and is_instance_valid(_actor):
		_actor.queue_free()
		_actor = null

func _spawn(fresh: bool) -> void:
	var actor := rule.actor_scene.instantiate()

	if not actor is Node2D:
		actor.free()

		return

	_actor = actor
	parent_for_actor.add_child(_actor)
	spawned.emit(_actor, fresh)
