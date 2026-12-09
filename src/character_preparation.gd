extends RefCounted

const Details = preload("res://src/component_details.gd")
const ARTISTIC_FIELDS := {"identity": "Identity", "style": "Art style", "detail": "Detail", "light": "Lighting and shading", "colors": "Colors to preserve", "asymmetry": "One-sided features", "preservation": "Other details to preserve"}
const TEXT_FIELDS := ["display", "view", "background", "source_request"]
const FLAGS := ["align", "trim", "ignore_noise", "remove_specks", "reference_palette", "pixel_art"]


static func clean(value: Variant, extent: Vector2i) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	var limits := {"standing_height": [1, extent.y], "standing_width": [1, extent.x], "ground": [0, extent.y - 1],
		"center": [0, extent.x - 1], "margin": [0, 256], "scale_mode": [0, 4]}
	for key in limits:
		if Details.whole(value.get(key)):
			result[key] = clampi(int(value[key]), limits[key][0], limits[key][1])
	for key in FLAGS:
		if value.get(key) is bool:
			result[key] = value[key]
	for key in ARTISTIC_FIELDS.keys() + TEXT_FIELDS:
		if value.get(key) is String and not value[key].strip_edges().is_empty():
			result[key] = value[key].strip_edges().left(500)
	if Details.valid_pair(value.get("origin")):
		result.origin = Details.packed(Details.pair(value.origin).clamp(Vector2i.ZERO, extent))
	return result


static func measure(picture: Image) -> Dictionary:
	var used := picture.get_used_rect()
	var extent := picture.get_size()
	var center := used.get_center().x if used.has_area() else extent.x / 2
	var ground := used.end.y - 1 if used.has_area() else extent.y - 1
	return {"center": center, "ground": ground, "origin": [center, ground],
		"standing_height": maxi(1, used.size.y), "standing_width": maxi(1, used.size.x)}


static func instructions(value: Dictionary) -> String:
	var lines := PackedStringArray()
	for key in ARTISTIC_FIELDS:
		if not str(value.get(key, "")).is_empty():
			lines.append("%s: %s" % [ARTISTIC_FIELDS[key], value[key]])
	if not str(value.get("asymmetry", "")).is_empty():
		lines.append("Keep one-sided features on their correct anatomical side. Leave hidden features out of this view. Never duplicate them on the opposite side.")
	if value.get("pixel_art", false):
		lines.append("Preserve clear pixel edges and deliberate pixel clusters.")
	if not str(value.get("background", "")).is_empty():
		lines.append("Preferred background: " + value.background)
	return "\n".join(lines)


static func from_request(job: Dictionary) -> Dictionary:
	var values: Dictionary = job.get("character_preparation", {}).duplicate(true)
	var options: Dictionary = job.get("options", {})
	for pair in [["style", "Art style"], ["detail", "Level of detail"], ["light", "Light"], ["colors", "Colors"], ["background", "Background description"]]:
		if not str(options.get(pair[1], "")).is_empty() and not values.has(pair[0]):
			values[pair[0]] = options[pair[1]]
	values.pixel_art = job.get("pixel_art", values.get("pixel_art", false))
	values.display = job.get("intended_display", values.get("display", ""))
	if job.has("history_id"):
		values.source_request = job.history_id
	return values
