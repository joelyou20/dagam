class_name WorldText
extends Resource
## Authored world observations and speech; runtime state belongs to flags and quests.
@export var speaker := ""
@export_multiline var lines: Array[String] = []
@export var portraits: DialogPortraits
@export var line_expressions: Array[StringName] = []
