class_name WildlifeLibrary
extends Resource
@export var species: Array[WildlifeDefinition] = []

func validation_errors() -> Array[String]:
	var errors: Array[String] = []
	var ids := {}

	for definition in species:
		if definition == null:
			errors.append("Missing wildlife definition")
			continue

		errors.append_array(definition.validation_errors())
		var id := definition.source_key()

		if ids.has(id):
			errors.append("Duplicate wildlife card: " + id)

		ids[id] = true

	return errors
