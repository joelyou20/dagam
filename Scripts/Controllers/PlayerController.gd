class_name PlayerController
extends CharacterBody2D

@onready var movement: PlayerMovement = $Movement
@onready var interaction = $Interact
@onready var animation: PlayerAnimation = get_node_or_null("Animation")
@onready var camera := get_node_or_null("Camera2D") as Camera2D

func _physics_process(delta: float) -> void:
	var previous_position := global_position

	movement.move(delta)

	if animation != null:
		animation.update_motion(global_position - previous_position, delta)

	interaction.check_input()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if UIManager.handle_cancel():
			get_viewport().set_input_as_handled()

			return

		MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)

	if (
		event.is_action_pressed("toggle_inventory_menu")
		or event.is_action_pressed("toggle_hex_menu")
	):
		MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)

	if event.is_action_pressed("toggle_skills_menu"):
		MenuManager.set_menu(true, MenuTabs.Tab.JOURNAL)
