extends RefCounted

const Task = preload("res://src/conversion_task.gd")
const MAX_COLORS := 1024
const BINS := 32768
const SAMPLE_LIMIT := 1048576
const CHECK_PATTERN := [-4, 1, -3, 2, 3, -2, 4, -1, -3, 2, -4, 1, 4, -1, 3, -2]


static func parse(text: String) -> Dictionary:
	var result: Array[int] = []
	var seen := {}
	for word in text.replace(",", " ").replace("\n", " ").replace("\t", " ").split(" ", false):
		if word.length() not in [6, 7] or not Color.html_is_valid(word):
			return {"error": "Use six-digit colors such as #287b54, separated by spaces. Choose a swatch to add a color without typing."}
		var rgb := Color.html(word).to_rgba32() >> 8
		if not seen.has(rgb):
			result.append(rgb)
			seen[rgb] = true
		if result.size() > MAX_COLORS:
			return {"error": "Use up to %d different colors in a custom palette." % MAX_COLORS}
	return {"colors": result}


static func reduce(image: Image, options: Dictionary, task: Task = null) -> Dictionary:
	var size := image.get_size()
	var data := image.get_data()
	var safe_area: Rect2i = options.get("area", Rect2i())
	var custom: Array = options.get("custom", [])
	var locked: Array = options.get("locked", [])
	var families: int = options.get("families", 0)
	var limit: int = options.get("colors", 0)
	var accuracy: float = options.get("accuracy", 0.75)
	var dither: bool = options.get("dither", false)
	var match_families := families
	if custom.is_empty() and limit >= 16:
		match_families |= 3
	var sampling := _histogram(data, size, safe_area, limit, accuracy, task)
	if sampling.is_empty():
		return {"cancelled": true}
	var points: Array = sampling.points
	var palette: Array[int] = []
	palette.assign(custom if not custom.is_empty() else locked)
	if custom.is_empty() and families:
		_reserve_families(palette, points, families, MAX_COLORS)
	if palette.size() > limit and limit > 0:
		return {"error": "The color limit cannot hold all protected colors. Increase the limit or remove a protected color."}
	if custom.is_empty() and match_families != families:
		_reserve_families(palette, points, match_families & ~families, limit)
	if not custom.is_empty() and not locked.all(func(rgb: int) -> bool: return palette.has(rgb)):
		return {"error": "The custom palette is missing a protected color. Add it to the palette or remove that protection."}
	if not custom.is_empty() and families:
		var required := _present_families(points, families)
		var supplied := 0
		for rgb in palette:
			supplied |= _family(rgb)
		if (supplied & required) != required:
			return {"error": "The custom palette lacks colors from a protected family. Add those colors or use an automatic palette."}
	if custom.is_empty():
		var distinct: Dictionary = sampling.exact
		if sampling.exact_complete and not dither:
			var keep := distinct.keys()
			keep.sort()
			var combined := palette.duplicate()
			for code: int in keep:
				if code not in combined:
					combined.append(code)
			if combined.size() <= limit:
				return {"image": image, "palette": keep, "count": keep.size()}
		if not points.is_empty() and palette.size() < limit:
			_cluster(points, palette, limit)
	if palette.is_empty():
		return {"image": image, "palette": palette, "count": 0}
	if task and not task.update("Applying colors to the drawing…"):
		return {"cancelled": true}
	return _apply(data, size, palette, locked, safe_area, accuracy, dither, match_families, task)


static func _histogram(data: PackedByteArray, size: Vector2i, area: Rect2i, limit: int, accuracy: float, task: Task) -> Dictionary:
	if task and not task.update("Finding colors across the picture…"):
		return {}
	var counts := PackedInt32Array()
	var sums_r := PackedInt32Array()
	var sums_g := PackedInt32Array()
	var sums_b := PackedInt32Array()
	counts.resize(BINS)
	sums_r.resize(BINS)
	sums_g.resize(BINS)
	sums_b.resize(BINS)
	var exact := {}
	var stride := maxi(1, ceili(sqrt(float(size.x * size.y) / SAMPLE_LIMIT)))
	var exact_complete := stride == 1
	for y in range(0, size.y, stride):
		if task and (y & 31) == 0 and not task.update():
			return {}
		var in_rows := y >= area.position.y and y < area.end.y
		var row := y * size.x * 4
		for x in range((y / stride) % stride, size.x, stride):
			var offset := row + x * 4
			if data[offset + 3] == 0 or (in_rows and x >= area.position.x and x < area.end.x):
				continue
			var r := int(data[offset])
			var g := int(data[offset + 1])
			var b := int(data[offset + 2])
			var bin := ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3)
			counts[bin] += 1
			sums_r[bin] += r
			sums_g[bin] += g
			sums_b[bin] += b
			if exact_complete:
				exact[(r << 16) | (g << 8) | b] = true
				exact_complete = exact.size() <= limit
	var points: Array[Dictionary] = []
	for bin in BINS:
		var count := counts[bin]
		if count:
			var rgb := (roundi(float(sums_r[bin]) / count) << 16) | (roundi(float(sums_g[bin]) / count) << 8) | roundi(float(sums_b[bin]) / count)
			points.append({"rgb": rgb, "lab": _lab(rgb, accuracy), "weight": pow(count, lerpf(0.36, 0.65, accuracy))})
	return {"points": points, "exact": exact, "exact_complete": exact_complete}


static func _family(rgb: int) -> int:
	var r := rgb >> 16
	var g := (rgb >> 8) & 255
	var b := rgb & 255
	var high := maxi(r, maxi(g, b))
	var chroma := high - mini(r, mini(g, b))
	if high < 18 or chroma * 100 < high * 16:
		return 0
	if b > r and b > g:
		return 0
	var hue := float(g - b) / chroma if r >= g else 2.0 + float(b - r) / chroma
	if hue >= 1.08 and hue < 2.88:
		return 1
	if hue >= 0.21 and hue < 1.08:
		return 2
	return 0


static func _bin_key(r: int, g: int, b: int) -> int:
	return ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3)


static func _bin_origin(bin: int) -> int:
	return ((bin >> 10) << 19) | (((bin >> 5) & 31) << 11) | ((bin & 31) << 3)


static func _stable_family(bin: int, cache: PackedInt32Array, rgb: int) -> int:
	var known := cache[bin]
	if known == -2:
		var base := _bin_origin(bin)
		known = _family(base)
		for corner in [0x000007, 0x000700, 0x070000, 0x000707, 0x070007, 0x070700, 0x070707]:
			if _family(base + corner) != known:
				known = -1
				break
		cache[bin] = known
	return _family(rgb) if known < 0 else known


static func _present_families(points: Array, wanted: int) -> int:
	var present := 0
	for point: Dictionary in points:
		present |= _family(point.rgb) & wanted
	return present


static func _reserve_families(palette: Array[int], points: Array, wanted: int, limit: int) -> void:
	var candidates := {}
	for point: Dictionary in points:
		var family := _family(point.rgb)
		if family & wanted and (not candidates.has(family) or point.weight > candidates[family].weight):
			candidates[family] = point
	for family in [1, 2]:
		if palette.size() < limit and candidates.has(family) and not palette.has(candidates[family].rgb):
			palette.append(candidates[family].rgb)


static func _lab(rgb: int, accuracy: float) -> Vector3:
	var color := Color.hex((rgb << 8) | 255).srgb_to_linear()
	var l := pow(0.4122214708 * color.r + 0.5363325363 * color.g + 0.0514459929 * color.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * color.r + 0.6806995451 * color.g + 0.1073969566 * color.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * color.r + 0.2817188376 * color.g + 0.6299787005 * color.b, 1.0 / 3.0)
	var emphasis := lerpf(1.8, 1.12, accuracy)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		(1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s) * emphasis,
		(0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s) * emphasis)


static func _box(points: Array, start: int, end: int) -> Dictionary:
	var total := 0.0
	var sum := Vector3.ZERO
	var squared := Vector3.ZERO
	var mean_rgb := Vector3.ZERO
	for index in range(start, end):
		var point: Dictionary = points[index]
		var lab: Vector3 = point.lab
		var rgb: int = point.rgb
		var weight: float = point.weight
		total += weight
		sum += lab * weight
		squared += lab * lab * weight
		mean_rgb += Vector3(rgb >> 16, (rgb >> 8) & 255, rgb & 255) * weight
	var spread := (squared / total - sum / total * (sum / total)).max(Vector3.ZERO)
	var axis := 0
	if spread.y > spread[axis]:
		axis = 1
	if spread.z > spread[axis]:
		axis = 2
	var color := Vector3i((mean_rgb / total).round())
	return {"start": start, "end": end, "axis": axis, "weight": total,
		"score": spread[axis] * total if end - start > 1 else 0.0, "rgb": (color.x << 16) | (color.y << 8) | color.z}


static func _cluster(points: Array, palette: Array[int], limit: int) -> void:
	var boxes: Array[Dictionary] = [_box(points, 0, points.size())]
	var remaining := limit - palette.size()
	while boxes.size() < remaining:
		var chosen := 0
		for index in range(1, boxes.size()):
			if boxes[index].score > boxes[chosen].score:
				chosen = index
		var parent := boxes[chosen]
		if parent.end - parent.start < 2 or parent.score < 0.0000000001:
			break
		var axis: int = parent.axis
		var sorted := points.slice(parent.start, parent.end)
		sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.lab[axis] < b.lab[axis] if a.lab[axis] != b.lab[axis] else a.rgb < b.rgb
		)
		var accumulated := 0.0
		var cut := 1
		for i in range(sorted.size() - 1):
			accumulated += sorted[i].weight
			cut = i + 1
			if accumulated >= parent.weight * 0.5:
				break
		for i in sorted.size():
			points[parent.start + i] = sorted[i]
		var middle: int = parent.start + cut
		boxes[chosen] = _box(points, parent.start, middle)
		boxes.append(_box(points, middle, parent.end))
	for box in boxes:
		if not palette.has(box.rgb):
			palette.append(box.rgb)
	# Rounding can merge centroids in understated gradients. Fill only from source colors.
	if palette.size() < limit and not points.is_empty():
		points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.weight > b.weight if a.weight != b.weight else a.rgb < b.rgb
		)
		for point: Dictionary in points:
			if palette.size() == limit:
				break
			if not palette.has(point.rgb):
				palette.append(point.rgb)


static func _apply(data: PackedByteArray, size: Vector2i, palette: Array[int], locked: Array, area: Rect2i, accuracy: float, dither: bool, families: int, task: Task) -> Dictionary:
	var reference := PackedVector3Array()
	var family_ids := PackedInt32Array()
	var protected_families := 0
	var exact := {}
	var used := PackedByteArray()
	used.resize(palette.size())
	for index in palette.size():
		reference.append(_lab(palette[index], accuracy))
		var family := _family(palette[index]) if families else 0
		family_ids.append(family)
		protected_families |= family & families
		exact[palette[index]] = index
	var lookup := PackedInt32Array()
	lookup.resize(BINS * (3 if protected_families else 1))
	lookup.fill(-1)
	var family_cache := PackedInt32Array()
	if protected_families:
		family_cache.resize(BINS)
		family_cache.fill(-2)
	for y in size.y:
		if task and (y & 15) == 0 and not task.update():
			return {"cancelled": true}
		var in_rows := y >= area.position.y and y < area.end.y
		var row := y * size.x * 4
		for x in size.x:
			var offset := row + x * 4
			if data[offset + 3] == 0 or (in_rows and x >= area.position.x and x < area.end.x):
				continue
			var r := int(data[offset])
			var g := int(data[offset + 1])
			var b := int(data[offset + 2])
			var rgb := (r << 16) | (g << 8) | b
			var index := -1
			if not dither or (not locked.is_empty() and locked.has(rgb)):
				index = int(exact.get(rgb, -1))
			if index < 0:
				var bin := _bin_key(r, g, b)
				var family := 0
				if protected_families:
					var cached := family_cache[bin]
					family = (cached if cached >= 0 else _stable_family(bin, family_cache, rgb)) & protected_families
				if dither:
					var shift: int = CHECK_PATTERN[(x & 3) + 4 * (y & 3)]
					r = clampi(r + shift * 3, 0, 255)
					g = clampi(g + shift * 3, 0, 255)
					b = clampi(b + shift * 3, 0, 255)
					bin = _bin_key(r, g, b)
				var key := bin + family * BINS
				index = lookup[key]
				if index < 0:
					var center := _bin_origin(bin) + 0x040404
					var sample := _lab(center, accuracy)
					var best := INF
					for i in reference.size():
						if family and family_ids[i] != family:
							continue
						var distance := sample.distance_squared_to(reference[i])
						if distance < best:
							best = distance
							index = i
					lookup[key] = index
			used[index] = 1
			var mapped := palette[index]
			data[offset] = mapped >> 16
			data[offset + 1] = (mapped >> 8) & 255
			data[offset + 2] = mapped & 255
	var visible: Array[int] = []
	for index in palette.size():
		if used[index]:
			visible.append(palette[index])
	return {"image": Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data), "palette": visible, "count": visible.size()}
