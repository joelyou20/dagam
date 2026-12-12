class_name ZoneFlag
extends Resource

@export var key := ""
@export_file("*.tscn") var zone_scene := ""
@export var prerequisite_flag := ""
@export var completion_flag := ""
@export var dialogue: DialogResource
@export var starts_quest_id := ""

func saved_key() -> String:
	return prefix_for_zone(zone_scene) + key

static func prefix_for_zone(scene_path: String) -> String:
	return "zone-entry/%s#" % scene_path
