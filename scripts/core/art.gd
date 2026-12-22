class_name Art
extends RefCounted
## Looks up real art by key, falling back to code-drawn placeholders.
## Drop a PNG at res://assets/sprites/<key>.png and it replaces the placeholder
## automatically. Every key is listed in assets/ASSET_LIST.md.

static var _cache: Dictionary = {}


static func tex(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D = null
	for ext in ["png", "webp"]:
		var path := "res://assets/sprites/%s.%s" % [key, ext]
		if ResourceLoader.exists(path):
			t = load(path)
			break
	_cache[key] = t
	return t


static func has(key: String) -> bool:
	return tex(key) != null


## Draw a texture stretched into rect if it exists. Returns false if the
## caller should draw its placeholder instead.
static func draw_into(canvas: CanvasItem, key: String, rect: Rect2, flip_h: bool = false) -> bool:
	var t := tex(key)
	if t == null:
		return false
	if flip_h:
		canvas.draw_set_transform(Vector2(rect.position.x + rect.size.x, rect.position.y), 0.0, Vector2(-1, 1))
		canvas.draw_texture_rect(t, Rect2(Vector2.ZERO, rect.size), false)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		canvas.draw_texture_rect(t, rect, false)
	return true
