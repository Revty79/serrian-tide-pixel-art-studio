extends RefCounted

# A solid rectangle needs no mask. Irregular areas store one bit per pixel
# inside their bounds, including any holes between selected pixels.
var bounds := Rect2i()
var bits: BitMap
var _rectangular_hole := Rect2i()


static func rectangle(area: Rect2i):
	var selection = new()
	selection.bounds = area.abs()
	return selection


func has_area() -> bool:
	return bounds.has_area()


func includes(pixel: Vector2i) -> bool:
	return bounds.has_point(pixel) and (bits == null or bits.get_bitv(pixel - bounds.position))


static func drag_box(first: Vector2i, last: Vector2i) -> Rect2i:
	return Rect2i(first.min(last), (last - first).abs() + Vector2i.ONE)


static func polygon(points: PackedVector2Array, limit: Rect2i):
	if points.size() < 3:
		return new()
	var area := Rect2(points[0], Vector2.ZERO)
	for vertex in points:
		area = area.expand(vertex)
	var pixels := Rect2i(Vector2i(area.position.floor()), Vector2i(area.end.ceil() - area.position.floor())).intersection(limit)
	if not pixels.has_area():
		return new()
	var map := BitMap.new()
	map.create(pixels.size)
	for y in range(pixels.position.y, pixels.end.y):
		var crossings := PackedFloat32Array()
		var scan := y + 0.5
		var previous := points[-1]
		for current in points:
			if (previous.y > scan) != (current.y > scan):
				crossings.append(lerpf(previous.x, current.x, (scan - previous.y) / (current.y - previous.y)))
			previous = current
		crossings.sort()
		for pair in range(0, crossings.size() - 1, 2):
			var left := maxi(pixels.position.x, ceili(crossings[pair] - 0.5))
			var right := mini(pixels.end.x, ceili(crossings[pair + 1] - 0.5))
			if right > left:
				map.set_bit_rect(Rect2i(Vector2i(left, y) - pixels.position, Vector2i(right - left, 1)), true)
	return _bounded(map, pixels.position, Rect2i(Vector2i.ZERO, pixels.size))


static func color_close(left: Color, right: Color, tolerance: float) -> bool:
	if left.a == 0.0 or right.a == 0.0:
		return left.a == right.a
	return absf(left.r - right.r) <= tolerance and absf(left.g - right.g) <= tolerance and absf(left.b - right.b) <= tolerance


static func connected(image: Image, seed: Vector2i, tolerance: float):
	var size := image.get_size()
	if not Rect2i(Vector2i.ZERO, size).has_point(seed):
		return new()
	var target := image.get_pixelv(seed)
	var map := BitMap.new()
	map.create(size)
	var stack: Array[Vector2i] = [seed]
	var found := Rect2i(seed, Vector2i.ONE)
	while not stack.is_empty():
		var point: Vector2i = stack.pop_back()
		if map.get_bitv(point):
			continue
		var left := point.x
		var right := point.x + 1
		while left > 0 and not map.get_bit(left - 1, point.y) and color_close(image.get_pixel(left - 1, point.y), target, tolerance):
			left -= 1
		while right < size.x and not map.get_bit(right, point.y) and color_close(image.get_pixel(right, point.y), target, tolerance):
			right += 1
		var span := Rect2i(left, point.y, right - left, 1)
		map.set_bit_rect(span, true)
		found = found.merge(span)
		for row: int in [point.y - 1, point.y + 1]:
			if row < 0 or row >= size.y:
				continue
			var in_run := false
			for x in range(left, right):
				var matches := not map.get_bit(x, row) and color_close(image.get_pixel(x, row), target, tolerance)
				if matches and not in_run:
					stack.append(Vector2i(x, row))
				in_run = matches
	return _bounded(map, Vector2i.ZERO, found)


static func _bounded(map: BitMap, base: Vector2i, region: Rect2i):
	var count := map.get_true_bit_count()
	if count == 0:
		return new()
	if count == region.get_area():
		return rectangle(Rect2i(base + region.position, region.size))
	var result = rectangle(Rect2i(base + region.position, region.size))
	if map.get_size() == region.size:
		result.bits = map
	else:
		result.bits = BitMap.new()
		result.bits.create(region.size)
		for y in range(region.size.y):
			for x in range(region.size.x):
				if map.get_bitv(region.position + Vector2i(x, y)):
					result.bits.set_bit(x, y, true)
	return result


func combine(other, action: int):
	if action == 0 or (action == 1 and not has_area()):
		return other
	if not other.has_area() or not has_area():
		return self
	if action == 2 and not bounds.intersects(other.bounds):
		return self
	var region := bounds.merge(other.bounds) if action == 1 else bounds
	var map := BitMap.new()
	map.create(region.size)
	_stamp(map, region, true)
	other._stamp(map, region, action == 1)
	return _bounded(map, region.position, Rect2i(Vector2i.ZERO, region.size))


func _stamp(map: BitMap, region: Rect2i, value: bool) -> void:
	var covered := bounds.intersection(region)
	if not covered.has_area():
		return
	if not bits:
		map.set_bit_rect(Rect2i(covered.position - region.position, covered.size), value)
		return
	var coverage := bits.convert_to_image().get_data()
	for y in range(covered.position.y, covered.end.y):
		var row := (y - bounds.position.y) * bounds.size.x - bounds.position.x
		var start := covered.position.x
		for x in range(covered.position.x, covered.end.x):
			if coverage[row + x] == 0:
				if x > start:
					map.set_bit_rect(Rect2i(Vector2i(start, y) - region.position, Vector2i(x - start, 1)), value)
				start = x + 1
		if covered.end.x > start:
			map.set_bit_rect(Rect2i(Vector2i(start, y) - region.position, Vector2i(covered.end.x - start, 1)), value)


func reverse(size: Vector2i):
	var full := Rect2i(Vector2i.ZERO, size)
	var result = rectangle(full).combine(self, 2)
	if bits == null and result.bits:
		result._rectangular_hole = bounds.intersection(full)
	return result


func alpha_mask(invert := false) -> Image:
	if not has_area():
		return null
	if bits == null:
		var solid := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_LA8)
		solid.fill(Color(1, 1, 1, 0.0 if invert else 1.0))
		return solid
	var coverage := bits.convert_to_image().get_data()
	var data := PackedByteArray()
	data.resize(coverage.size() * 2)
	for index in range(coverage.size()):
		data[2 * index] = 255
		data[2 * index + 1] = 255 - coverage[index] if invert else coverage[index]
	return Image.create_from_data(bounds.size.x, bounds.size.y, false, Image.FORMAT_LA8, data)


func outline_image() -> Image:
	if not bits:
		return null
	if _rectangular_hole.has_area():
		return _outline_with_rectangular_hole()
	var coverage := bits.convert_to_image().get_data()
	var outline := PackedByteArray()
	outline.resize(coverage.size() * 2)
	var width := bounds.size.x
	for index in coverage.size():
		if coverage[index] == 0:
			continue
		var x := index % width
		var edge := x == 0 or x == width - 1 or index < width or index >= coverage.size() - width or coverage[index - 1] == 0 or coverage[index + 1] == 0 or coverage[index - width] == 0 or coverage[index + width] == 0
		outline[index * 2] = 255
		outline[index * 2 + 1] = 192 if edge else 42
	return Image.create_from_data(width, bounds.size.y, false, Image.FORMAT_LA8, outline)


func _outline_with_rectangular_hole() -> Image:
	var picture := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_LA8)
	var extent := Rect2i(Vector2i.ZERO, bounds.size)
	var hole := _rectangular_hole
	var edge := Color8(255, 255, 255, 192)
	picture.fill(Color8(255, 255, 255, 42))
	for strip in [
		Rect2i(0, 0, extent.size.x, 1), Rect2i(0, extent.end.y - 1, extent.size.x, 1),
		Rect2i(0, 0, 1, extent.size.y), Rect2i(extent.end.x - 1, 0, 1, extent.size.y),
		Rect2i(hole.position.x, hole.position.y - 1, hole.size.x, 1), Rect2i(hole.position.x, hole.end.y, hole.size.x, 1),
		Rect2i(hole.position.x - 1, hole.position.y, 1, hole.size.y), Rect2i(hole.end.x, hole.position.y, 1, hole.size.y),
	]:
		var covered: Rect2i = strip.intersection(extent)
		if covered.has_area():
			picture.fill_rect(covered, edge)
	picture.fill_rect(hole, Color(0, 0, 0, 0))
	return picture


func extract(image: Image) -> Image:
	if image == null or not has_area():
		return null
	var piece := image.get_region(bounds)
	if bits == null:
		return piece
	var result := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	result.blit_rect_mask(piece, alpha_mask(), Rect2i(Vector2i.ZERO, bounds.size), Vector2i.ZERO)
	return result


func shifted(offset: Vector2i, limit: Rect2i):
	var translated := Rect2i(bounds.position + offset, bounds.size)
	var clipped := translated.intersection(limit)
	var result = rectangle(clipped)
	if bits and clipped.has_area():
		if clipped.size == bounds.size:
			result.bits = bits
		else:
			var piece := bits.convert_to_image().get_region(Rect2i(clipped.position - translated.position, clipped.size))
			var data := piece.get_data()
			var map := BitMap.new()
			map.create(clipped.size)
			for y in range(clipped.size.y):
				for x in range(clipped.size.x):
					if data[y * clipped.size.x + x] != 0:
						map.set_bit(x, y, true)
			return _bounded(map, clipped.position, Rect2i(Vector2i.ZERO, clipped.size))
	return result
