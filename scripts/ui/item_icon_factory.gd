class_name ItemIconFactory
extends RefCounted

const ItemCatalogScript = preload("res://resources/items/item_catalog.gd")

static var _cache: Dictionary = {}


static func get_icon(item_id: String) -> ImageTexture:
	if _cache.has(item_id):
		return _cache[item_id] as ImageTexture
	var info: Dictionary = ItemCatalogScript.get_item(item_id)
	if info.is_empty():
		return get_empty_slot_icon("empty")
	var kind: String = str(info["icon_kind"])
	var pcol: Color = info["primary_color"] as Color
	var acol: Color = info["accent_color"] as Color
	var tex: ImageTexture = _generate(kind, pcol, acol)
	_cache[item_id] = tex
	return tex


static func get_empty_slot_icon(slot_kind: String) -> ImageTexture:
	var key: String = "_empty_" + slot_kind
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var tex: ImageTexture = _generate(slot_kind, Color(0.28, 0.28, 0.32, 0.45), Color(0.45, 0.40, 0.32, 0.45))
	_cache[key] = tex
	return tex


static func _generate(kind: String, p: Color, a: Color) -> ImageTexture:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.08, 0.085, 0.11, 0.92))
	_draw_border(img, Color(0.22, 0.20, 0.18, 0.9))

	match kind:
		"sword":
			_draw_line_thick(img, 18, 46, 48, 14, 3, p)
			_draw_line_thick(img, 45, 17, 50, 11, 2, p.lightened(0.2))
			_draw_line_thick(img, 18, 34, 31, 46, 2, a)
			_draw_line_thick(img, 12, 52, 22, 42, 2, Color(0.42, 0.28, 0.18))
			_fill_rect(img, 9, 50, 5, 5, a)
		"shortsword":
			_draw_line_thick(img, 23, 41, 44, 18, 2, p)
			_draw_line_thick(img, 42, 20, 46, 15, 2, p.lightened(0.22))
			_draw_line_thick(img, 20, 32, 31, 43, 2, a)
			_draw_line_thick(img, 15, 48, 24, 39, 2, Color(0.28, 0.30, 0.36))
			_fill_rect(img, 12, 46, 5, 5, a.lightened(0.15))
		"greatsword":
			_draw_line_thick(img, 16, 48, 50, 10, 5, p)
			_draw_line_thick(img, 46, 14, 52, 8, 3, p.lightened(0.18))
			_draw_line_thick(img, 14, 30, 34, 49, 3, a)
			_draw_line_thick(img, 9, 55, 22, 42, 3, Color(0.36, 0.22, 0.14))
			_fill_rect(img, 6, 52, 6, 6, a)
		"bow":
			for i: int in range(14, 50):
				var t: float = float(i - 32) / 18.0
				var x: int = int(20.0 + (1.0 - t * t) * 18.0)
				_fill_rect(img, x - 2, i, 5, 2, p)
			_draw_line_thick(img, 20, 14, 20, 50, 1, a)
			_draw_line_thick(img, 18, 32, 48, 22, 1, Color(0.75, 0.62, 0.42))
			_fill_rect(img, 46, 20, 5, 5, Color(0.90, 0.94, 1.0))
		"shield":
			_fill_rect(img, 17, 12, 30, 26, p)
			_fill_rect(img, 21, 38, 22, 8, p)
			_fill_rect(img, 26, 46, 12, 6, p)
			_fill_rect(img, 30, 16, 4, 32, a)
			_fill_rect(img, 21, 24, 22, 4, a)
		"buckler":
			_fill_circle(img, 32, 32, 19, a)
			_fill_circle(img, 32, 32, 15, p)
			_fill_circle(img, 32, 32, 6, a.lightened(0.2))
		"helm":
			_fill_circle(img, 32, 29, 15, p)
			_fill_rect(img, 17, 29, 30, 18, p)
			_fill_rect(img, 21, 31, 22, 5, a)
			_fill_rect(img, 30, 11, 4, 12, a)
		"chest":
			_fill_rect(img, 18, 16, 28, 34, p)
			_fill_rect(img, 10, 18, 10, 16, p.darkened(0.1))
			_fill_rect(img, 44, 18, 10, 16, p.darkened(0.1))
			_fill_rect(img, 24, 16, 16, 6, a)
			_fill_rect(img, 29, 22, 6, 24, a)
		"shoulders":
			_fill_circle(img, 20, 28, 12, p)
			_fill_circle(img, 44, 28, 12, p)
			_fill_rect(img, 20, 22, 24, 10, a)
			_fill_rect(img, 12, 34, 40, 8, p.darkened(0.18))
		"legs":
			_fill_rect(img, 18, 12, 12, 36, p)
			_fill_rect(img, 34, 12, 12, 36, p)
			_fill_rect(img, 16, 44, 16, 8, a)
			_fill_rect(img, 32, 44, 16, 8, a)
			_fill_rect(img, 18, 12, 28, 6, a)
		"flask":
			_fill_rect(img, 27, 12, 10, 10, Color(0.65, 0.58, 0.48))
			_fill_rect(img, 24, 9, 16, 4, a)
			_fill_circle(img, 32, 36, 15, p)
			_fill_circle(img, 27, 31, 5, a.lightened(0.25))
		"firebomb":
			_fill_circle(img, 32, 37, 15, p)
			_fill_rect(img, 28, 18, 8, 7, p.lightened(0.2))
			_fill_circle(img, 32, 13, 6, a)
			_fill_circle(img, 32, 11, 3, Color(1.0, 0.92, 0.42))
		"herb":
			_draw_line_thick(img, 32, 50, 32, 18, 2, p)
			_fill_circle(img, 22, 34, 7, a)
			_fill_circle(img, 42, 34, 7, a)
			_fill_circle(img, 24, 22, 6, p.lightened(0.15))
			_fill_circle(img, 40, 22, 6, p.lightened(0.15))
			_fill_circle(img, 32, 16, 7, a.lightened(0.1))
		"gem":
			_fill_circle(img, 32, 32, 14, p)
			_fill_circle(img, 28, 26, 6, a)
		_:
			# Subtle empty slot cross / dash
			_fill_rect(img, 24, 31, 16, 2, a)

	return ImageTexture.create_from_image(img)


static func _draw_border(img: Image, col: Color) -> void:
	for i: int in range(64):
		img.set_pixel(i, 0, col)
		img.set_pixel(i, 63, col)
		img.set_pixel(0, i, col)
		img.set_pixel(63, i, col)


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y: int in range(maxi(0, y0), mini(64, y0 + h)):
		for x: int in range(maxi(0, x0), mini(64, x0 + w)):
			img.set_pixel(x, y, col)


static func _fill_circle(img: Image, cx: int, cy: int, r: int, col: Color) -> void:
	var r2: int = r * r
	for y: int in range(maxi(0, cy - r), mini(64, cy + r + 1)):
		for x: int in range(maxi(0, cx - r), mini(64, cx + r + 1)):
			var dx: int = x - cx
			var dy: int = y - cy
			if dx * dx + dy * dy <= r2:
				img.set_pixel(x, y, col)


static func _draw_line_thick(img: Image, x0: int, y0: int, x1: int, y1: int, radius: int, col: Color) -> void:
	var steps: int = maxi(absi(x1 - x0), absi(y1 - y0))
	if steps == 0:
		_fill_circle(img, x0, y0, radius, col)
		return
	for s: int in range(steps + 1):
		var t: float = float(s) / float(steps)
		var px: int = int(roundf(lerpf(float(x0), float(x1), t)))
		var py: int = int(roundf(lerpf(float(y0), float(y1), t)))
		_fill_circle(img, px, py, radius, col)
