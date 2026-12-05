extends Node

@export_file("*.tscn") var starting_scene_path := "res://Scenes/Environments/MeadowTest.tscn"
@export var spawn_point_name := ""

var scene_manager := SceneManager

func _ready():
	call_deferred("_start_world")

func _start_world() -> void:
	scene_manager.set_black_screen()
	scene_manager.load_scene(starting_scene_path, false, true, spawn_point_name)
