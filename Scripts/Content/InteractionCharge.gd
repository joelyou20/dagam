extends Node3D
## A reusable charge/status view; no stamina, inventory or world-domain access.
@onready var message: Label3D = $Message
@onready var view: SubViewport = $Viewport
@onready var ring: Control = $Viewport/Ring
@onready var icon: Sprite3D = $Icon

func configure(height: float) -> void:
	message.position.y = height + 0.3
	icon.position.y = height + 0.14
	icon.texture = view.get_texture()

func show_feedback(text: String, show_text: bool) -> void:
	message.text = text
	message.visible = show_text and not text.is_empty()
	icon.visible = ring.progress > 0
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func hide_feedback() -> void:
	message.hide()
	icon.hide()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
