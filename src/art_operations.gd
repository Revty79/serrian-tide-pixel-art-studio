extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Convert = preload("res://src/picture_conversion.gd")
const ConversionPalette = preload("res://src/conversion_palette.gd")
const Selection = preload("res://src/art_selection.gd")
const MATERIALS := {
	"Wood": ["#35221d", "#76452d", "#b0764b", "#edbf84"],
	"Steel": ["#252b3a", "#535f75", "#99adc0", "#ebf2f7"],
	"Gold": ["#533021", "#a2632a", "#e7ab40", "#ffeb96"],
	"Leather": ["#351c24", "#6e382f", "#a85944", "#de9c6f"],
	"Stone": ["#282633", "#545160", "#868080", "#cac1aa"],
	"Glass": ["#244753", "#44868b", "#8bd6d0", "#e0fff1"],
	"Cloth": ["#3c263f", "#724678", "#b97eab", "#f1bdb5"],
}


# Results carry their pixel offset so additions such as outlines can grow
# outwards while the subject stays in the same place.
static func transform(source: Image, settings: Dictionary) -> Dictionary:
	var crop: Rect2i = settings.crop.intersection(Rect2i(Vector2i.ZERO, source.get_size()))
	if not crop.has_area():
		return {"error": "Keep at least one row and column in the crop."}
	var next_size: Vector2i = settings.size
	var shear: int = settings.shear
	var angle := deg_to_rad(float(settings.angle))
	var skewed := Vector2i(next_size.x + absi(shear), next_size.y)
	if not Artwork.valid_size(skewed):
		return {"error": "The reshaped piece exceeds 4,096 pixels on one side."}
	var bounds := Vector2i(ceili(absf(cos(angle)) * skewed.x + absf(sin(angle)) * skewed.y - 0.00001), ceili(absf(sin(angle)) * skewed.x + absf(cos(angle)) * skewed.y - 0.00001))
	if not Artwork.valid_size(bounds) or not Artwork.memory_available(Artwork.pixel_bytes(bounds) * 3 + Artwork.pixel_bytes(skewed) * 2):
		return {"error": "There is not enough room for this shape. Use a smaller size or rotation."}
	var image := source.get_region(crop)
	if image.get_size() != next_size:
		image.resize(next_size.x, next_size.y, Image.INTERPOLATE_NEAREST)
	if settings.flip_x:
		image.flip_x()
	if settings.flip_y:
		image.flip_y()
	if shear != 0:
		var bent := Artwork.blank(skewed)
		for row in next_size.y:
			var offset := roundi(float(shear) * (1.0 - float(row) / maxi(next_size.y - 1, 1))) - mini(0, shear)
			bent.blit_rect(image, Rect2i(0, row, next_size.x, 1), Vector2i(offset, row))
		image = bent
	match posmod(roundi(settings.angle), 360):
		0: pass
		90: image.rotate_90(CLOCKWISE)
		180: image.rotate_180()
		270: image.rotate_90(COUNTERCLOCKWISE)
		_:
			var rotated := Artwork.blank(bounds)
			var center := Vector2(image.get_size()) * 0.5
			var next_center := Vector2(bounds) * 0.5 - Vector2(0.5, 0.5)
			for y in bounds.y:
				for x in bounds.x:
					var point := Vector2i(((Vector2(x, y) - next_center).rotated(-angle) + center).floor())
					if Rect2i(Vector2i.ZERO, skewed).has_point(point):
						rotated.set_pixel(x, y, image.get_pixelv(point))
			image = rotated
	return {"picture": image, "offset": Vector2i.ZERO}


static func palette_from_text(value: String) -> Array[Color]:
	var colors: Array[Color] = []
	for token in value.replace(",", " ").split(" ", false):
		if colors.size() == ConversionPalette.MAX_COLORS:
			break
		if Color.html_is_valid(token):
			colors.append(Color.html(token))
	return colors


static func suggested_colors(color: Color) -> String:
	return "#%s #%s #%s #%s" % [color.darkened(0.5).to_html(false), color.to_html(false), color.lightened(0.38).to_html(false), Color.from_hsv(fposmod(color.h + 0.12, 1.0), color.s * 0.82, color.v).to_html(false)]


static func cleanup(source: Image) -> Image:
	var image: Image = source.duplicate()
	var area := source.get_used_rect()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var color := source.get_pixel(x, y)
			if color.a <= 0.0:
				continue
			var neighbors := 0
			var same := 0
			for delta in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var point: Vector2i = Vector2i(x, y) + delta
				if area.has_point(point):
					var neighbor := source.get_pixelv(point)
					neighbors += int(neighbor.a > 0.0)
					same += int(neighbor.to_rgba32() == color.to_rgba32())
			if neighbors == 0 or (neighbors <= 1 and same == 0 and color.a < 0.5):
				image.set_pixel(x, y, Artwork.CLEAR)
	return image


static func isolate(source: Image, settings: Dictionary) -> Image:
	var image: Image = source.duplicate()
	var seed: Vector2i = settings.seed.clamp(Vector2i.ZERO, source.get_size() - Vector2i.ONE)
	var target := source.get_pixelv(seed)
	var connected: Selection = Selection.connected(source, seed, settings.tolerance) if settings.connected else null
	var keep: Selection = settings.get("keep")
	var remove: Selection = settings.get("remove")
	for y in image.get_height():
		for x in image.get_width():
			var pixel := Vector2i(x, y)
			if keep and keep.includes(pixel):
				continue
			if (remove and remove.includes(pixel)) or (connected.includes(pixel) if connected else Selection.color_close(source.get_pixelv(pixel), target, settings.tolerance)):
				image.set_pixelv(pixel, Artwork.CLEAR)
	return cleanup(image) if settings.cleanup else image


static func colors(source: Image, settings: Dictionary) -> Image:
	var picture: Image = source
	if settings.replace:
		picture = source.duplicate()
		for y in picture.get_height():
			for x in picture.get_width():
				var color := picture.get_pixel(x, y)
				if color.a > 0.0 and Selection.color_close(color, settings.from, settings.tolerance):
					picture.set_pixel(x, y, Color(settings.to, color.a * settings.to.a))
	var result := Convert.convert(picture, _color_settings(settings), null, false)
	return result.get("picture")


static func _color_settings(settings: Dictionary) -> Dictionary:
	var palette := palette_from_text(settings.palette)
	var custom: Array[int] = []
	for color in palette:
		var rgb := color.to_rgba32() >> 8
		if not custom.has(rgb):
			custom.append(rgb)
	return {"colors": custom.size() if not custom.is_empty() else settings.get("levels", 0), "custom": custom,
		"brightness": settings.brightness, "contrast": settings.contrast, "intensity": settings.get("saturation", 1.0),
		"hue": settings.get("hue", 0.0), "dither": settings.dither}


static func lighting(source: Image, settings: Dictionary) -> Dictionary:
	var radius: int = settings.thickness
	var outside: bool = settings.effect <= 1
	var margin := Vector2i.ONE * radius if outside else Vector2i.ZERO
	var size := source.get_size() + margin * 2
	if not Artwork.valid_size(size):
		margin = Vector2i.ZERO
		size = source.get_size()
	var effect := Artwork.blank(size)
	var light: Vector2i = settings.direction
	if settings.effect == 3:
		light = -light
	var tint: Color = settings.ink
	tint.a *= settings.strength
	var source_rect := Rect2i(Vector2i.ZERO, source.get_size())
	if settings.effect == 1:
		for y in source.get_height():
			for x in source.get_width():
				var shifted := Vector2i(x, y) + margin - light * radius
				var alpha := source.get_pixel(x, y).a
				if settings.separate and source_rect.has_point(shifted - margin):
					alpha *= 1.0 - source.get_pixelv(shifted - margin).a
				if alpha > 0 and Rect2i(Vector2i.ZERO, size).has_point(shifted):
					effect.set_pixelv(shifted, Color(tint, tint.a * alpha))
	elif settings.effect == 0:
		var bitmap := BitMap.new()
		var padded := Artwork.blank(size)
		padded.blit_rect(source, source_rect, margin)
		bitmap.create_from_image_alpha(padded, 0.0)
		bitmap.grow_mask(radius, Rect2i(Vector2i.ZERO, size))
		var mask := bitmap.convert_to_image().get_data()
		var original := padded.get_data() if settings.separate else PackedByteArray()
		var ink := tint.to_rgba32()
		var pixels := PackedByteArray()
		pixels.resize(Artwork.pixel_bytes(size))
		for index in mask.size():
			if mask[index] == 0:
				continue
			var byte := index * 4
			pixels[byte] = (ink >> 24) & 255
			pixels[byte + 1] = (ink >> 16) & 255
			pixels[byte + 2] = (ink >> 8) & 255
			pixels[byte + 3] = (ink & 255) if original.is_empty() else roundi((ink & 255) * (1.0 - float(original[byte + 3]) / 255.0))
		effect = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, pixels)
	else:
		for y in source.get_height():
			for x in source.get_width():
				var pixel := Vector2i(x, y)
				var original := source.get_pixelv(pixel)
				if original.a <= 0.0:
					continue
				var toward := pixel + light * radius
				if not source_rect.has_point(toward) or source.get_pixelv(toward).a == 0.0:
					effect.set_pixelv(pixel, Color(tint, tint.a * original.a))
	if settings.separate:
		return {"picture": effect, "offset": -margin}
	if outside:
		effect.blend_rect(source, source_rect, margin)
	else:
		var original: Image = source.duplicate()
		original.blend_rect(effect, source_rect, Vector2i.ZERO)
		effect = original
	return {"picture": effect, "offset": -margin}


static func convert_picture(source: Image, settings: Dictionary) -> Dictionary:
	var requested := _color_settings(settings)
	requested.merge({"detail": settings.detail, "size": settings.size, "fit": 2,
		"cleanup": settings.cleanup, "outline": settings.outline}, true)
	var result := Convert.convert(source, requested, null, false)
	if result.has("picture"):
		result.offset = Vector2i.ZERO
	return result
