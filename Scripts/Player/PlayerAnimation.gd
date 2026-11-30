class_name PlayerAnimation
extends Node
## Animate actual travel so walking into walls or opening menus returns to idle.
@export var minimum_motion := 0.015
var facing := "down"
var action := ""
var action_time := 0.0
var held_item: Sprite3D
@onready var player: CharacterBody3D = get_parent()
@onready var sprite: AnimatedSprite3D = player.get_node("Sprite")

func _ready() -> void:
	sprite.sprite_frames = sprite.sprite_frames.duplicate()
	var actions: SpriteFrames = load("res://Resources/Player/adventurer_actions.tres")

	for name in actions.get_animation_names():
		sprite.sprite_frames.add_animation(name)
		sprite.sprite_frames.set_animation_loop(name, actions.get_animation_loop(name))
		sprite.sprite_frames.set_animation_speed(name, actions.get_animation_speed(name))

		for index in range(actions.get_frame_count(name)):
			sprite.sprite_frames.add_frame(name, actions.get_frame_texture(name, index))

	held_item = Sprite3D.new()
	held_item.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	held_item.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	held_item.position = Vector3(0, 0.25, 0.015)
	held_item.no_depth_test = true
	player.add_child.call_deferred(held_item)

func play_action(name: String, seconds: float) -> void:
	action = name
	action_time = seconds

func update_motion(displacement: Vector3, delta: float) -> void:
	var velocity := displacement / maxf(delta, 0.0001)

	velocity.y = 0
	var moving := (
		velocity.length() > minimum_motion and not InteractionHandler.is_movement_blocked()
	)
	var movement = player.get_node("Movement")
	var intent: Vector2 = movement.facing_direction

	if moving:
		intent = Vector2(velocity.x, velocity.z)
		movement.facing_direction = intent.normalized()

	if absf(intent.x) > absf(intent.y):
		facing = "right" if intent.x > 0 else "left"
	elif not intent.is_zero_approx():
		facing = "down" if intent.y > 0 else "up"

	action_time = maxf(0, action_time - delta)
	var pose := ("walk_" if moving else "idle_") + facing
	var placing := is_instance_valid(FarmUI.placement) and FarmUI.placement.visible

	if not player.is_on_floor() and player.velocity.y < -0.4:
		pose = "drop_" + facing
	elif action_time > 0:
		pose = action + "_" + facing
	elif placing:
		pose = "carry_" + facing

	held_item.visible = placing

	if placing and is_instance_valid(FarmUI.placement.ghost):
		held_item.texture = FarmUI.placement.ghost.texture

		if held_item.texture != null:
			var used := held_item.texture.get_image().get_used_rect()

			held_item.pixel_size = 0.17 / maxi(1, used.size.x)
			held_item.position.y = (
				0.16 + (used.end.y - held_item.texture.get_height() * 0.5) * held_item.pixel_size
			)

	if sprite.animation != pose:
		sprite.play(pose)
	elif pose.begins_with("walk_") and not sprite.is_playing():
		sprite.play(pose)

	sprite.speed_scale = (
		clampf(velocity.length() / maxf(0.1, movement.speed), 0.5, 1.8)
		if moving and pose.begins_with("walk_")
		else 1.0
	)

func face_point(point: Vector3) -> void:
	var direction := Vector2(point.x - player.global_position.x, point.z - player.global_position.z)

	if direction.length() < 0.02:
		return

	var cardinal := (
		Vector2(signf(direction.x), 0)
		if absf(direction.x) > absf(direction.y)
		else Vector2(0, signf(direction.y))
	)

	player.get_node("Movement").facing_direction = cardinal
	player.get_node("Interact").update_last_input(cardinal)
