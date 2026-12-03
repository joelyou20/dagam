extends Node2D
## Screen-readable feedback, independent from transformation rules and stamina.
@onready var message: Label = $Message
@onready var ring: Control = $Ring
@onready var icon: Control = $Ring

func configure(height: float) -> void:
	position.y = -height - 20

func show_feedback(text: String, show_text: bool) -> void:
	message.text = text
	message.visible = show_text and not text.is_empty()
	icon.visible = ring.progress > 0

func hide_feedback() -> void:
	message.hide()
	icon.hide()
