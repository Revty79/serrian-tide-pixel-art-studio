extends RefCounted

# The published V1 converter, kept here only for matched quality comparisons.
const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")


static func local_pixels(image: Image, target: Vector2i, detail: int, colors: int, fit: int) -> Image:
	if not Artwork.valid_size(target) or detail < 1 or detail > 512:
		return null
	var scale := minf(1.0, float(detail) / maxi(target.x, target.y))
	var small := Vector2i((Vector2(target) * scale).round()).max(Vector2i.ONE)
	var picture := Art.fit_picture(image, small, fit)
	if picture == null or not Artwork.memory_available(Artwork.pixel_bytes(target) * 2):
		return null
	if colors > 0:
		_reduce_colors(picture, colors)
	picture.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
	return picture


static func _reduce_colors(image: Image, count: int) -> void:
	var bytes := image.get_data()
	var bins := {}
	var pixel_bins := PackedInt32Array()
	pixel_bins.resize(bytes.size() / 4)
	for offset in range(0, bytes.size(), 4):
		if bytes[offset + 3] == 0:
			pixel_bins[offset / 4] = -1
			continue
		var code := ((bytes[offset] >> 3) << 10) | ((bytes[offset + 1] >> 3) << 5) | (bytes[offset + 2] >> 3)
		pixel_bins[offset / 4] = code
		bins[code] = int(bins.get(code, 0)) + 1
	var keys := bins.keys()
	keys.sort_custom(func(left: int, right: int) -> bool: return bins[left] > bins[right] or (bins[left] == bins[right] and left < right))
	if keys.is_empty():
		return
	var palette: Array[Vector3i] = []
	for code: int in keys.slice(0, count):
		palette.append(_bin_color(code))
	for code: int in keys:
		var sample := _bin_color(code)
		var nearest := palette[0]
		var distance := sample.distance_squared_to(nearest)
		for color in palette:
			var candidate := sample.distance_squared_to(color)
			if candidate < distance:
				nearest = color
				distance = candidate
		bins[code] = nearest
	for i in range(pixel_bins.size()):
		if pixel_bins[i] >= 0:
			var rgb: Vector3i = bins[pixel_bins[i]]
			bytes[i * 4] = rgb.x
			bytes[i * 4 + 1] = rgb.y
			bytes[i * 4 + 2] = rgb.z
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, bytes)


static func _bin_color(code: int) -> Vector3i:
	return Vector3i((code >> 10) & 31, (code >> 5) & 31, code & 31) * 255 / 31
