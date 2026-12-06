extends Node
const Inscription = preload("res://Scripts/Alchemy/InscriptionRules.gd")
const Stamina = preload("res://Scripts/Player/PlayerStamina.gd")
@export var interact_input := "Interact"
@export var interact_cooldown := 1.0

var nearby_targets: Array = []
var current_target: Interactable = null
var last_input_vector: Vector2 = Vector2.DOWN
var can_interact := true
var held_target: Interactable
var held_seconds := 0.0
var held_done := false
var held_action := "Interact"

@onready var player = get_parent()

func check_input() -> void:
	if is_instance_valid(held_target):
		_update_hold()

		return

	if (
		not can_interact
		or InteractionHandler.is_blocked()
		or InteractionHandler.interaction_press_consumed()
	):
		return

	if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed(interact_input):
		if HotbarUI.use_facing(player):
			return

		if not is_instance_valid(current_target):
			return

		if current_target.has_method("set_charge"):
			held_target = current_target
			held_seconds = 0.0
			held_done = false
			held_action = (
				interact_input if Input.is_action_just_pressed(interact_input) else "ui_accept"
			)
			held_target.set_charge(0, 0)

			return

		can_interact = false

		if (
			current_target is NPC
			or current_target is Shopkeeper
			or current_target.get("conversation") == "rival"
		):
			player.get_node("Animation").play_action("wave", 0.65)

		current_target.interact()
		await _wait_for_unblocked()
		await get_tree().create_timer(interact_cooldown).timeout
		can_interact = true

func _update_hold() -> void:
	if (
		InteractionHandler.is_blocked()
		or current_target != held_target
		or not held_target.is_interactable()
	):
		cancel_hold()

		return

	if not Input.is_action_pressed(held_action):
		cancel_hold()

		return

	if held_done:
		return

	held_seconds += get_physics_process_delta_time()
	held_target.set_charge(held_seconds / Inscription.HOLD_SECONDS, held_seconds)

	var cannot_inscribe := (
		PlayerManager.player.stamina < Stamina.INSCRIPTION_COST
		or AlchemyManager.blank_cards.quantity(BlankCardInventory.basic()) == 0
	)

	if (
		held_seconds >= Inscription.HOLD_SECONDS
		or (cannot_inscribe and held_seconds >= Inscription.TAP_SECONDS)
	):
		held_done = true
		held_target.inscribe_card()

func cancel_hold() -> void:
	if is_instance_valid(held_target):
		held_target.cancel_charge()

	held_target = null
	held_seconds = 0.0
	held_done = false

func _wait_for_unblocked():
	while InteractionHandler.is_blocked():
		await get_tree().process_frame

func update_last_input(input_vector: Vector2):
	if input_vector.length() > 0.1:
		last_input_vector = input_vector.normalized()

func add_target(target: Interactable):
	if target and not nearby_targets.has(target):
		nearby_targets.append(target)

		if not target.tree_exited.is_connected(_on_target_tree_exited):
			target.tree_exited.connect(_on_target_tree_exited.bind(target))  # Godot 4

func remove_target(target: Interactable):
	if target:
		if target.tree_exited.is_connected(_on_target_tree_exited):
			target.tree_exited.disconnect(_on_target_tree_exited)

	nearby_targets.erase(target)

func _on_target_tree_exited(target: Interactable):
	nearby_targets.erase(target)

	if current_target == target:
		current_target = null

func _exit_tree():
	cancel_hold()
	# Hide bubble safely and clear refs when this manager is going away

	if is_instance_valid(current_target):
		current_target.hide_action_bubble()

	current_target = null

	# Disconnect signals and clear the list to avoid “previously freed” refs

	for t in nearby_targets:
		if is_instance_valid(t) and t.tree_exited.is_connected(_on_target_tree_exited):
			t.tree_exited.disconnect(_on_target_tree_exited)

	nearby_targets.clear()

func _process(_delta):
	_update_best_target()

func _update_best_target():
	var best_score := -INF
	var best_target: Interactable = null

	# prune invalids as you go (iterate backwards when removing)

	for i in range(nearby_targets.size() - 1, -1, -1):
		var t = nearby_targets[i]

		if not is_instance_valid(t) or not (t is Interactable):
			nearby_targets.remove_at(i)
			continue

		if not t.is_interactable():
			continue

		var s = t.get_interaction_score(player.global_position, last_input_vector)

		if s > best_score:
			best_score = s
			best_target = t

	if is_instance_valid(current_target) and current_target != best_target:
		current_target.hide_action_bubble()

	current_target = best_target

	if is_instance_valid(current_target):
		current_target.show_action_bubble()

func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_RIGHT
		and not InteractionHandler.is_blocked()
		and current_target is AlchemyItem
		and current_target.item_id == "bed"
	):
		cancel_hold()
		_show_rest_prompt()
		get_viewport().set_input_as_handled()

func _show_rest_prompt() -> void:
	var action := preload("res://Scripts/Dialog/Actions/CallbackDialogAction.gd").new()
	var sleep := DialogOption.new()
	var stay := DialogOption.new()

	action.callback = func(): PlayerManager.rest()
	sleep.text = "Sleep."
	sleep.actions.append(action)
	stay.text = "Stay up."
	DialogManager.show_prompt("rest", ["Rest until tomorrow?"], [sleep, stay])
