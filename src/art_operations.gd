extends RefCounted

const Artwork = preload("res://src/artwork.gd")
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
		if colors.size() == 32:
			break
		if Color.html_is_valid(token):
			colors.append(Color.html(token))
	return colors


static func suggested_colors(color: Color) -> String:
	return "#%s #%s #%s #%s" % [color.darkened(0.5).to_html(false), color.to_html(false), color.lightened(0.38).to_html(false), Color.from_hsv(fposmod(color.h + 0.12, 1.0), color.s * 0.82, color.v).to_html(false)]


static func nearest_color(color: Color, palette: Array[Color]) -> Color:
	var best := color
	var distance := INF
	for candidate in palette:
		var red := candidate.r - color.r
		var green := candidate.g - color.g
		var blue := candidate.b - color.b
		var candidate_distance := red * red * 2.0 + green * green * 4.0 + blue * blue
		if candidate_distance < distance:
			distance = candidate_distance
			best = candidate
	best.a = color.a
	return best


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
	var picture: Image = source.duplicate()
	var palette := palette_from_text(settings.palette)
	var levels: int = settings.levels
	var samples := {}
	var counts := {}
	if levels > 0 and palette.is_empty():
		var stride := maxi(1, ceili(sqrt(float(picture.get_size().x * picture.get_size().y) / 16384.0)))
		for y in range(0, picture.get_height(), stride):
			for x in range(0, picture.get_width(), stride):
				var color := picture.get_pixel(x, y)
				if color.a == 0.0:
					continue
				var key: int = Color(snappedf(color.r, 1.0 / 31), snappedf(color.g, 1.0 / 31), snappedf(color.b, 1.0 / 31)).to_rgba32()
				counts[key] = counts.get(key, 0) + 1
		var ranked := counts.keys()
		ranked.sort_custom(func(a: int, b: int) -> bool: return counts[a] > counts[b] if counts[a] != counts[b] else a < b)
		for entry in ranked.slice(0, levels):
			palette.append(Color.hex(entry))
	var pattern := [-8, 0, -6, 2, 4, -4, 6, -2, -5, 3, -7, 1, 7, -1, 5, -3]
	for y in picture.get_height():
		for x in picture.get_width():
			var color := picture.get_pixel(x, y)
			if color.a == 0.0:
				continue
			if settings.replace and Selection.color_close(color, settings.from, settings.tolerance):
				color = Color(settings.to, color.a * settings.to.a)
			var key := color.to_rgba32()
			var offset: float = pattern[(y % 4) * 4 + x % 4] * 0.009 if settings.dither and not palette.is_empty() else 0.0
			if offset == 0.0 and samples.has(key):
				picture.set_pixel(x, y, samples[key])
				continue
			var adjusted := Color.from_hsv(fposmod(color.h + settings.hue, 1.0), clampf(color.s * settings.saturation, 0.0, 1.0), color.v, color.a)
			adjusted.r = clampf((adjusted.r - 0.5) * settings.contrast + 0.5 + settings.brightness + offset, 0.0, 1.0)
			adjusted.g = clampf((adjusted.g - 0.5) * settings.contrast + 0.5 + settings.brightness + offset, 0.0, 1.0)
			adjusted.b = clampf((adjusted.b - 0.5) * settings.contrast + 0.5 + settings.brightness + offset, 0.0, 1.0)
			if not palette.is_empty():
				adjusted = nearest_color(adjusted, palette)
			if offset == 0.0 and samples.size() < 65536:
				samples[key] = adjusted
			picture.set_pixel(x, y, adjusted)
	return picture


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
	var image: Image = source.duplicate()
	var low: Vector2i = settings.detail
	if image.get_size() != low:
		image.resize(low.x, low.y, Image.INTERPOLATE_LANCZOS)
	if settings.cleanup:
		image = cleanup(image)
	image = colors(image, settings)
	if settings.outline:
		var outline := lighting(image, {"thickness": 1, "effect": 0, "ink": Color("#252033"), "strength": 1.0, "direction": Vector2i.UP, "separate": false})
		image = outline.picture.get_region(Rect2i(-outline.offset, image.get_size()))
	var output: Vector2i = settings.size
	if output != image.get_size():
		image.resize(output.x, output.y, Image.INTERPOLATE_NEAREST)
	return {"picture": image, "offset": Vector2i.ZERO}
