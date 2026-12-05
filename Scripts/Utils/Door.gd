extends Interactable
@export var target_scene: String
@export var spawn_point_name: String = "PlayerSpawn"
@export var auto_transition := false
var load_destination: Callable

func _on_body_entered(body):
	# Don't trigger in the editor
	if Engine.is_editor_hint():
		return
	
	# Call the parent class method to handle interaction setup
	super._on_body_entered(body)
	
	# Door-specific logic for auto transition
	if body.is_in_group(player_group) and auto_transition:
		_transition()

func _transition():
	if is_visible_in_tree() and target_scene != "":
		var scene_path := target_scene
		if not scene_path.begins_with("res://Scenes/"):
			scene_path = "res://Scenes/Environments/" + scene_path
		if not scene_path.ends_with(".tscn"):
			scene_path += ".tscn"
		var load_scene := load_destination if load_destination.is_valid() else SceneManager.load_scene

		load_scene.call(scene_path, true, true, spawn_point_name, 0.25)

func _on_interact():
	_transition()
