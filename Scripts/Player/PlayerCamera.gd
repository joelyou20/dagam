extends Camera3D

# Fraction of max_offset used for movement lead.
@export_range(0.0, 1.0, 0.01) var lead_strength: float = 0.5

@export var max_offset: float = 0.5  # Max lead offset distance
@export var pull_speed: float = 2.0  # Slower smoothing when player is moving
@export var return_speed: float = 6.0  # Faster smoothing when returning to center

var default_position: Vector3
var target_offset: Vector3 = Vector3.ZERO

var interaction_handler := InteractionHandler
var input_handler = Input  # ← no type, so we can inject fake

func _ready():
	default_position = position

func _process(delta):
	var player = get_parent()

	if not player:
		return

	var input_vector = Vector2(
		(
			input_handler.get_action_strength("move_right")
			- input_handler.get_action_strength("move_left")
		),
		(
			input_handler.get_action_strength("move_down")
			- input_handler.get_action_strength("move_up")
		)
	)

	var movement = player.get_node_or_null("Movement")

	if movement != null and "input_direction" in movement:
		input_vector = movement.input_direction

	var moving = input_vector.length() > 0.1
	var speed = pull_speed if moving else return_speed

	var target_position = camera_lead(input_vector, moving)

	position = position.lerp(target_position, delta * speed)

func camera_lead(input_vector: Vector2, moving: bool) -> Vector3:
	if InteractionHandler.is_movement_blocked(interaction_handler):
		target_offset = Vector3.ZERO

		return default_position

	if moving:
		input_vector = input_vector.normalized()
		var full_offset = Vector3(input_vector.x, 0, input_vector.y) * max_offset

		target_offset = full_offset * lead_strength
	else:
		target_offset = Vector3.ZERO

	return default_position + target_offset
