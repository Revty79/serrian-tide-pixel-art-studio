extends RefCounted

const MAX_POINTS := 16
const KINDS := ["piece", "assembly", "character"]


static func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


static func valid_id(value: Variant) -> bool:
	return value is String and value.length() == 32 and value.is_valid_hex_number(false)


static func whole(value: Variant) -> bool:
	return (value is int or value is float) and absf(float(value)) < 2147483647.0 and float(value) == floorf(float(value))


static func valid_pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and whole(value[0]) and whole(value[1])


static func pair(value: Variant, fallback := Vector2i.ZERO) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1])) if valid_pair(value) else fallback


static func packed(value: Vector2i) -> Array[int]:
	return [value.x, value.y]


static func label(value: Variant, length := 80) -> String:
	return value.strip_edges().left(length) if value is String else ""


static func labels(value: Variant) -> Array[String]:
	var result: Array[String] = []
	var entries: Array = Array(value.split(",", false)) if value is String else (value if value is Array else [])
	for entry in entries.slice(0, 30):
		var item := label(entry, 55)
		if not item.is_empty() and item not in result:
			result.append(item)
		if result.size() == 12:
			break
	return result


static func number(value: Variant, fallback: float, low: float, high: float) -> float:
	return clampf(float(value), low, high) if (value is int or value is float) and is_finite(float(value)) else fallback


static func clean_points(value: Variant, bounds: Rect2i) -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	if not value is Array:
		return points
	for item in value.slice(0, MAX_POINTS):
		if not item is Dictionary or not valid_pair(item.get("pixel")):
			continue
		var name := label(item.get("name"), 42)
		var position := pair(item.pixel)
		if not bounds.has_point(position) or name.is_empty():
			continue
		points.append({"name": name, "pixel": packed(position), "direction": number(item.get("direction"), 0, -180, 180), "match": label(item.get("match"), 42)})
	return points


static func revision(value: Variant) -> int:
	return clampi(int(value), 1, 1000000000) if whole(value) else 1


static func clean(value: Dictionary, dimensions: Vector2i) -> Dictionary:
	if not valid_id(value.get("id")) or value.get("kind") not in KINDS:
		return {}
	var field: Variant = value.get("physical", {})
	var physical := {}
	if field is Dictionary and not label(field.get("unit"), 28).is_empty():
		physical = {"unit": label(field.unit, 28), "width": number(field.get("width"), 0, 0, 1000000000), "height": number(field.get("height"), 0, 0, 1000000000)}
	var area := Rect2i(Vector2i.ZERO, dimensions)
	var pivot := pair(value.get("pivot"), dimensions / 2).clamp(Vector2i.ZERO, dimensions - Vector2i.ONE)
	return {
		"id": value.id, "revision": revision(value.get("revision")), "kind": value.kind,
		"name": label(value.get("name")), "category": label(value.get("category"), 60),
		"collection": label(value.get("collection"), 60), "description": label(value.get("description"), 600),
		"tags": labels(value.get("tags")), "compatibility": labels(value.get("compatibility")),
		"confirmed": value.get("confirmed") == true, "view": label(value.get("view"), 50),
		"style": label(value.get("style"), 50), "physical": physical, "points": clean_points(value.get("points"), area),
		"pivot": packed(pivot), "default_position": packed(pair(value.get("default_position")).clamp(-Vector2i.ONE * 4096, Vector2i.ONE * 4096)),
		"origin": label(value.get("origin"), 32),
	}


static func clean_groups(value: Variant, dimensions: Vector2i) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	for key: Variant in value.keys().slice(0, 32):
		var group: Variant = value[key]
		if not valid_id(key) or not group is Dictionary or not valid_id(group.get("source")):
			continue
		var bounds := Rect2i(Vector2i.ZERO, dimensions)
		var frame := pair(group.get("frame"), Vector2i.ONE).clamp(Vector2i.ONE, Vector2i.ONE * 4096)
		var stored_size := pair(group.get("size"), frame).clamp(Vector2i.ONE, Vector2i.ONE * 4096)
		var trim: Variant = group.get("crop", [])
		var crop: Array = [0, 0, frame.x, frame.y]
		if trim is Array and trim.size() == 4 and whole(trim[0]) and whole(trim[1]) and whole(trim[2]) and whole(trim[3]):
			crop = [clampi(int(trim[0]), 0, 4095), clampi(int(trim[1]), 0, 4095), clampi(int(trim[2]), 1, 4096), clampi(int(trim[3]), 1, 4096)]
		result[key] = {
			"name": label(group.get("name")), "source": group.source, "revision": revision(group.get("revision")),
			"position": packed(pair(group.get("position")).clamp(-Vector2i.ONE * 4096, Vector2i.ONE * 4096)),
			"frame": packed(frame), "size": packed(stored_size), "crop": crop,
			"angle": number(group.get("angle"), 0, -180, 180), "shear": int(number(group.get("shear"), 0, -4095, 4095)),
			"flip_x": group.get("flip_x") == true, "flip_y": group.get("flip_y") == true,
			"opacity": number(group.get("opacity"), 1.0, 0.0, 1.0), "points": clean_points(group.get("points"), bounds),
			"pivot": packed(pair(group.get("pivot")).clamp(Vector2i.ZERO, dimensions - Vector2i.ONE)),
			"attached_to": group.get("attached_to", "") if valid_id(group.get("attached_to")) else "",
		}
	return result


static func compatibility(piece: Dictionary, target: Dictionary) -> String:
	var declared: Array[String] = labels(piece.get("compatibility"))
	if declared.is_empty():
		return "No fit information"
	var markings := labels(target.get("tags"))
	for key in ["name", "category", "view", "style"]:
		var value := label(target.get(key))
		if not value.is_empty():
			markings.append(value)
	for description in declared:
		for marking in markings:
			if description.nocasecmp_to(marking) == 0:
				return "Confirmed fit for " + marking if piece.get("confirmed") == true else "Matching fit note. Check the preview."
	return "May need fitting"
