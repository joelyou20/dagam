extends RefCounted
## Disk replacement is the commit point; the previous file survives failed writes.
const MAX_BYTES := 64 * 1024 * 1024

static func write(path: String, data: Dictionary) -> bool:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)

	if file == null:
		return false

	file.store_var(data, false)
	file.flush()
	var success := file.get_error() == OK

	file.close()

	if not success:
		DirAccess.remove_absolute(temporary)

		return false

	var candidate := read(temporary)

	if not candidate.ok or candidate.data != data:
		DirAccess.remove_absolute(temporary)

		return false

	var replaced := (
		DirAccess.rename_absolute(
			ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)
		)
		== OK
	)

	if not replaced:
		DirAccess.remove_absolute(temporary)

	return replaced

static func write_text(path: String, text: String) -> bool:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)

	if file == null:
		return false

	file.store_string(text)
	file.flush()
	var written := file.get_error() == OK

	file.close()

	if not written:
		DirAccess.remove_absolute(temporary)

		return false

	var replaced := DirAccess.rename_absolute(temporary, path) == OK

	if not replaced:
		DirAccess.remove_absolute(temporary)

	return replaced

static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		return {"ok": false, "message": "Unable to open this save."}

	var length := file.get_length()

	if length < 8 or length > MAX_BYTES:
		return {"ok": false, "message": "Invalid save size."}

	# store_var writes a length-prefixed Variant. Reject truncated payloads first.

	var payload_size := file.get_32()

	if payload_size != length - 4:
		return {"ok": false, "message": "Incomplete save."}

	file.seek(0)
	var data: Variant = file.get_var(false)
	var success := file.get_error() == OK

	file.close()

	if not success or not data is Dictionary:
		return {"ok": false, "message": "Invalid save data."}

	return {"ok": true, "data": data}
