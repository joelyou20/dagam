extends Node

const DIALOG_UI_SCENE = preload("res://Scenes/UI/DialogUI.tscn")
const DIALOG_RESOURCE_DIRECTORY := "res://Resources/Dialog/"
var dialog_ui: DialogUI
var dialog_registry: Dictionary = {}
var _progress: Dictionary = {}
var _active_id := ""
var _active_dialog: DialogResource
var _active_entry: DialogEntry

func _ready() -> void:
	for file in ResourceLoader.list_directory(DIALOG_RESOURCE_DIRECTORY):
		if not file.begins_with("npc_") or not file.ends_with(".tres"):
			continue

		var dialog := load(DIALOG_RESOURCE_DIRECTORY + file) as DialogResource

		if dialog != null and not dialog_registry.has(dialog.npc_id):
			dialog_registry[dialog.npc_id] = dialog
		else:
			push_error("Invalid or duplicate NPC dialogue: " + file)

func ensure_dialog_ui() -> void:
	if is_instance_valid(dialog_ui):
		return

	dialog_ui = DIALOG_UI_SCENE.instantiate()
	get_tree().root.add_child(dialog_ui)
	dialog_ui.option_selected.connect(_on_dialog_option_selected)
	dialog_ui.dialog_finished.connect(_on_dialog_finished)
	dialog_ui.ui_closed.connect(_clear_session)

func show_resource(dialog: DialogResource) -> void:
	if not dialog.entries.is_empty():
		_show_entry(dialog, dialog.entries[0])

func show_prompt(
	id: String,
	lines: Array,
	options: Array[DialogOption] = [],
	speaker: String = "",
	portraits: DialogPortraits = null,
	expressions: Array[StringName] = []
) -> void:
	ensure_dialog_ui()
	_clear_session()
	_active_id = id
	dialog_ui.show_dialog(id, lines, speaker, options, portraits, expressions)

func show_dialog_by_npc_id(npc_id: String) -> void:
	var dialog := dialog_registry.get(npc_id) as DialogResource

	if dialog == null:
		return

	if is_showing_dialog() and _active_dialog == dialog:
		dialog_ui.advance()

		return

	var entry := get_active_dialog_entry(npc_id)

	if entry == null:
		return

	var conditions := dialog.conditions.duplicate()

	conditions.sort_custom(func(a, b): return a.priority > b.priority)

	for condition in conditions:
		if _matches(condition):
			var next := _entry_by_id(dialog, condition.next)

			if next != null:
				_set_state(dialog, entry, DialogState.State.COMPLETED)
				_set_state(dialog, next, DialogState.State.ACTIVE)
				entry = next

			break

	_show_entry(dialog, entry)

func get_active_dialog_entry(npc_id: String) -> DialogEntry:
	var dialog := dialog_registry.get(npc_id) as DialogResource

	if dialog != null:
		for entry in dialog.entries:
			if _state_of(dialog, entry) == DialogState.State.ACTIVE:
				return entry

	return null

func _matches(condition: DialogCondition) -> bool:
	match condition.logic:
		DialogCondition.ConditionLogic.IF_ALL:
			return condition.tasks.all(func(task): return task.validate_task())
		DialogCondition.ConditionLogic.IF_NONE:
			return not condition.tasks.any(func(task): return task.validate_task())

	return condition.tasks.any(func(task): return task.validate_task())

func _show_entry(dialog: DialogResource, entry: DialogEntry) -> void:
	if is_showing_dialog() and _active_dialog == dialog and _active_entry == entry:
		dialog_ui.advance()

		return

	show_prompt(
		dialog.npc_id,
		entry.text,
		entry.options,
		dialog.npc_name,
		dialog.portraits,
		entry.line_expressions
	)
	_active_dialog = dialog
	_active_entry = entry

func _on_dialog_finished() -> void:
	var entry := _active_entry

	dialog_ui.hide_ui()
	_commit_entry(entry)

func _on_dialog_option_selected(npc_id: String, option: DialogOption) -> void:
	if npc_id != _active_id or not is_showing_dialog():
		return

	var dialog := _active_dialog
	var entry := _active_entry
	var next := _entry_by_id(dialog, option.next)

	if next == null:
		dialog_ui.hide_ui()
	else:
		if dialog_registry.get(npc_id) == dialog:
			_set_state(dialog, entry, DialogState.State.COMPLETED)
			_set_state(dialog, next, DialogState.State.ACTIVE)

		_show_entry(dialog, next)

	_commit_entry(entry)
	_commit(option.flags, option.actions)

func _commit_entry(entry: DialogEntry) -> void:
	if entry != null:
		_commit(entry.flags, entry.actions)

func _commit(flags: Array, actions: Array[DialogAction]) -> void:
	for flag in flags:
		FlagManager.set_flag(flag)

	QuestManager.validate_active_quest_requirements()

	for action in actions:
		if action != null:
			action.execute()

func _clear_session() -> void:
	_active_id = ""
	_active_dialog = null
	_active_entry = null

func current_dialogue_id() -> String:
	return _active_id

func is_showing_dialog() -> bool:
	return is_instance_valid(dialog_ui) and dialog_ui.visible

func _entry_by_id(dialog: DialogResource, id: String) -> DialogEntry:
	if dialog != null:
		for entry in dialog.entries:
			if entry.id == id:
				return entry

	return null

func _state_of(dialog: DialogResource, entry: DialogEntry) -> int:
	return _progress.get(dialog.npc_id, {}).get(entry.id, entry.state)

func _set_state(dialog: DialogResource, entry: DialogEntry, state: int) -> void:
	if not _progress.has(dialog.npc_id):
		_progress[dialog.npc_id] = {}

	_progress[dialog.npc_id][entry.id] = state

func save_dialogs() -> Dictionary:
	var data := {}

	for npc_id in dialog_registry:
		var dialog: DialogResource = dialog_registry[npc_id]
		var entries := {}

		for entry in dialog.entries:
			entries[entry.id] = _state_of(dialog, entry)

		data[npc_id] = entries

	return data

func load_dialogs(data: Dictionary) -> void:
	if is_showing_dialog():
		dialog_ui.hide_ui()

	_progress = data.duplicate(true)

func entries_for_npc(npc_id: String) -> Array[DialogEntry]:
	var dialog := dialog_registry.get(npc_id) as DialogResource

	return dialog.entries if dialog != null else []
