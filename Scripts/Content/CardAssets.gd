extends RefCounted
## Shared decoded card imagery, independent of any particular UI widget.
const TEXTURE_CACHE_LIMIT := 32
static var _textures: Dictionary = {}

static func texture(id: String) -> Texture2D:
	if _textures.has(id):
		var cached: Texture2D = _textures[id]

		_textures.erase(id)
		_textures[id] = cached

		return cached

	var path: String = "res://Assets/Battle/cards/" + id + ".cardtex"

	if not FileAccess.file_exists(path):
		return null

	var image := Image.new()

	if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null

	image.generate_mipmaps()

	if _textures.size() >= TEXTURE_CACHE_LIMIT:
		_textures.erase(_textures.keys()[0])

	_textures[id] = ImageTexture.create_from_image(image)

	return _textures[id]
