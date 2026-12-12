extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Render = preload("res://src/animation_render.gd")
const FILTER := "*.pixelfit ; Prepared equipment and outfits"
const MODES := ["Rigid · keep the shape", "Fitted · follow body size", "Flexible · bend at a joint", "Loose · turn separately"]
const LIMIT := 1900000
const METHODS := ["Rigid", "Fitted", "Flexible", "Loose"]
const DEFAULTS := {"dx": 0, "dy": 0, "angle": 0, "width": 100, "height": 100, "limit": 35, "smooth": false, "original": false}
const SIDES := ["Either", "Left", "Right"]


static func profile(rig) -> Dictionary:
	var extent: Vector2i = rig.pieces.dimensions
	var setup: Dictionary = rig.pieces.preparation
	var area := Rect2i()
	for layer in rig.pieces.layers:
		var ink := Artwork.layer_ink_bounds(layer)
		if ink.has_area() and layer.visible:
			area = area.merge(ink) if area.has_area() else ink
	if not area.has_area():
		area = Rect2i(Vector2i.ZERO, extent)
	var ground: int = setup.get("ground", area.end.y - 1)
	var result := {"family": rig.state.get("family", "Human"), "scale": 100, "build": 100, "height": 100,
		"ground": ground, "origin": setup.get("origin", [area.get_center().x, ground]), "area": area}
	result.merge(rig.state.get("profile", {}), true)
	return result


static func snapshot(image: Image) -> Dictionary:
	if not image:
		return {}
	var area := image.get_used_rect()
	if not area.has_area() or area.get_area() > 4194304:
		return {}
	var bytes := image.get_region(area).save_png_to_buffer()
	if bytes.is_empty() or bytes.size() > LIMIT * 3 / 4:
		return {}
	return {"png": Marshalls.raw_to_base64(bytes), "size": Details.packed(area.size), "pivot": [50, 50]}


static func picture(view: Dictionary) -> Image:
	return Artwork.decode_png(Marshalls.base64_to_raw(view.png), Details.pair(view.size))


static func prepare(label: String, image: Image, direction: String, family: String, metadata := {}) -> Dictionary:
	var view := snapshot(image)
	if view.is_empty():
		return {}
	var item := {"id": Details.new_id(), "name": label.left(64), "category": "Accessory", "family": family,
		"joint": "", "region": "", "bend": "", "views": {direction: view}, "mode": 0, "side": 0,
		"visible": true, "order": 50, "tint": "ffffff", "rules": [], "adjust": DEFAULTS.duplicate()}
	var lower := label.to_lower()
	var side := ".R" if "right" in lower else ".L"
	for entry in [["helmet","head",1], ["hat","head",1], ["boot","foot",1], ["glove","hand",1], ["sleeve","shoulder",2],
			["trouser","thigh",2], ["shirt","chest",1], ["armor","chest",1], ["coat","chest",1], ["belt","waist",1],
			["cape","neck",3], ["skirt","hips",3], ["robe","chest",3], ["wrist","hand",0], ["sword","hand",0], ["shield","hand",0]]:
		if entry[0] in lower:
			item.category = str(entry[0]).capitalize()
			item.joint = entry[1]
			item.mode = entry[2]
			if item.joint in ["shoulder", "hand", "foot", "thigh"]:
				item.joint += side
				item.side = 2 if side == ".R" else 1
			if item.mode == 2:
				item.bend = ("elbow" if entry[1] == "shoulder" else "knee") + side
			if item.mode in [2, 3]:
				view.pivot[1] = 5
			if entry[0] == "cape":
				item.order = -1
			break
	item.region = item.joint.replace(".R", " · right").replace(".L", " · left").capitalize()
	if not metadata.get("points", []).is_empty():
		var mark: Dictionary = metadata.points[0]
		var pixel := Details.pair(mark.pixel) - image.get_used_rect().position
		var extent := Details.pair(view.size)
		view.pivot = [clampi(roundi(pixel.x * 100.0 / extent.x), 0, 100), clampi(roundi(pixel.y * 100.0 / extent.y), 0, 100)]
		var match_name: String = mark.get("match", "")
		if not match_name.is_empty():
			item.joint = match_name
	return item


static func _valid_adjust(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for field in DEFAULTS:
		if DEFAULTS[field] is bool:
			if not data.get(field) is bool:
				return false
		elif not Details.whole(data.get(field)) or absf(data[field]) > 4096 or (field in ["width", "height"] and data[field] < 1):
			return false
	return true


static func validate(items: Variant) -> bool:
	if not items is Array or items.size() > Artwork.MAX_LAYERS:
		return false
	var ids := {}
	var cost := 0
	for item in items:
		if not item is Dictionary or not Details.valid_id(item.get("id")) or ids.has(item.id):
			return false
		ids[item.id] = true
		for key in ["name", "category", "family", "joint", "region", "bend", "tint"]:
			if not item.get(key) is String or item[key].length() > 100:
				return false
		if item.name.is_empty() or not Color.html_is_valid(item.tint) or not _valid_adjust(item.get("adjust")):
			return false
		if not Details.whole(item.get("mode")) or not Details.whole(item.get("side")):
			return false
		item.mode = int(item.mode)
		item.side = int(item.side)
		if item.mode not in [0,1,2,3] or item.side not in [0,1,2] or not Details.whole(item.get("order")) or not item.get("visible") is bool:
			return false
		if not item.get("views") is Dictionary or item.views.is_empty() or item.views.size() > 16:
			return false
		for name in item.views:
			var view: Variant = item.views[name]
			if name.is_empty() or name.length() > 40 or not view is Dictionary or not view.get("png") is String or not Details.valid_pair(view.get("pivot")) or not Details.valid_pair(view.get("size")):
				return false
			var extent := Details.pair(view.size)
			cost += extent.x * extent.y
			if not Artwork.valid_size(extent) or extent.x * extent.y > 4194304 or cost > 16777216 or not picture(view):
				return false
		if not item.get("rules") is Array or item.rules.size() > 32:
			return false
		for rule in item.rules:
			if not rule is Dictionary or not rule.get("family") is String or not rule.get("view") is String or not rule.get("character") is String or not _valid_adjust(rule.get("adjust")):
				return false
			if not Details.whole(rule.get("low")) or not Details.whole(rule.get("high")):
				return false
	return true


static func save(path: String, items: Array) -> Error:
	if path.get_extension().to_lower() != "pixelfit" or items.is_empty() or not validate(items) or FileAccess.file_exists(path):
		return ERR_INVALID_DATA
	var bytes := JSON.stringify({"kind": "equipment", "version": 1, "items": items}).to_utf8_buffer()
	return Artwork.write_local(path, bytes) if bytes.size() <= LIMIT else ERR_OUT_OF_MEMORY


static func read(path: String) -> Dictionary:
	var data := Artwork.read_local(path, LIMIT)
	var value: Variant = JSON.parse_string(data.bytes.get_string_from_utf8()) if data.has("bytes") else null
	if not value is Dictionary or value.get("version") != 1 or value.get("kind") != "equipment" or not validate(value.get("items")) or value.items.is_empty():
		return {"error": "Choose intact equipment saved by this studio, up to 1.9 MB."}
	var item: Dictionary = value.items[0]
	return {"items": value.items, "image": picture(item.views.values()[0])}


static func remember(item: Dictionary, rig, scope: int, low: int, high: int) -> void:
	var data := profile(rig)
	if item.rules.size() >= 32:
		item.rules.pop_front()
	item.rules.append({"family": data.family, "character": rig.state.get("fit_id", "") if scope == 0 else "",
		"view": rig.state.view if scope != 1 else "", "low": low if scope == 3 else 0, "high": high if scope == 3 else 4096,
		"adjust": item.adjust.duplicate()})


static func recall(item: Dictionary, rig) -> void:
	var data := profile(rig)
	var height: int = data.area.size.y
	var best := -1
	for rule in item.rules:
		if rule.family != data.family or (rule.view != "" and rule.view != rig.state.view) or (rule.character != "" and rule.character != rig.state.get("fit_id")):
			continue
		if height < rule.low or height > rule.high:
			continue
		var score := int(rule.character != "") * 4 + int(rule.view != "") + int(rule.low > 0 or rule.high < 4096)
		if score >= best:
			best = score
			item.adjust = rule.adjust.duplicate()


static func joint_for(rig, name: String) -> Dictionary:
	for joint in rig.state.joints:
		if not name.is_empty() and (joint.id == name or str(joint.label).to_lower() == name.to_lower()):
			return joint
	return {}


static func point(joint: Dictionary) -> Vector2:
	return Vector2(joint.point[0], joint.point[1])


static func _body_area(rig, id: String) -> Rect2i:
	var area := Rect2i()
	for layer in rig.pieces.layers:
		if rig.state.bindings.get(layer.prep_id, {}).get("joint") == id and layer.visible:
			var bounds := Artwork.layer_ink_bounds(layer)
			if bounds.has_area():
				area = area.merge(bounds) if area.has_area() else bounds
	return area


static func propose(rig, item: Dictionary) -> Dictionary:
	var data := profile(rig)
	var view: String = rig.state.view
	if not item.views.has(view):
		return {"error": "Missing view · add artwork for " + view + "."}
	if item.family != "" and item.family.to_lower() != str(data.family).to_lower():
		return {"error": "Different anatomy · needs " + item.family + ". Check the body family."}
	var joint := joint_for(rig, item.joint)
	if joint.is_empty() and item.get("attachment_name") is String:
		joint = joint_for(rig, item.attachment_name)
	if joint.is_empty():
		return {"error": "Missing attachment · choose a joint or add one to the drawing."}
	if (item.side == 1 and joint.id.ends_with(".R")) or (item.side == 2 and joint.id.ends_with(".L")):
		return {"error": "Check the side. The attachment is on the opposite limb."}
	var section: Dictionary = item.views[view]
	var size := Vector2(Details.pair(section.size))
	var pivot := Vector2(Details.pair(section.pivot)) * size / 100.0
	var adjust: Dictionary = item.adjust
	var anchor := point(joint)
	var factor := Vector2.ONE * float(data.scale) / 100.0
	var message := ""
	var angle := 0.0
	var bend := {}
	var area := _body_area(rig, joint.id)
	var body := Vector2(data.area.size) * Vector2(data.build, data.height) / 100.0
	if item.mode == 1:
		var target := Vector2.ZERO
		if area.has_area():
			anchor = Rect2(area).get_center()
			target = Vector2(area.size) * Vector2(data.build, data.height) / 100.0
		else:
			var left := rig.joint("shoulder.L") as Dictionary
			var right := rig.joint("shoulder.R") as Dictionary
			var shoulders := point(left).distance_to(point(right)) if not left.is_empty() and not right.is_empty() else body.x * 0.55
			var span := body.y * 0.1
			match joint.id:
				"head": span = minf(shoulders * 0.85, body.y * 0.26)
				"chest", "waist", "hips": span = shoulders
			target = size * maxf(1, span) / size.x
			message = "Review · estimated from joints. Connect a named body layer for a closer fit."
		var ratio := target / size
		var limit := 1.0 + clampf(adjust.limit, 0, 100) / 100.0
		var constrained := clampf(ratio.y, ratio.x / limit, ratio.x * limit)
		if not is_equal_approx(constrained, ratio.y):
			message = "Review · height limited to protect the shape."
		factor *= Vector2(ratio.x, constrained)
	elif item.mode == 2:
		bend = joint_for(rig, item.bend)
		if bend.is_empty() and item.get("bend_name") is String:
			bend = joint_for(rig, item.bend_name)
		if bend.is_empty() or bend.parent != joint.id:
			return {"error": "Missing bend · choose the next joint along this limb."}
		var axis := point(bend) - anchor
		if axis.length() < 1:
			return {"error": "Separate the two joint marks before fitting."}
		var length := axis.length() * 2.0
		for child in rig.state.joints:
			if child.parent == bend.id:
				length = axis.length() + point(child).distance_to(point(bend))
				break
		angle = Vector2.DOWN.angle_to(axis)
		factor.y *= length / maxf(1, size.y - pivot.y)
		factor.x = factor.y
		if area.has_area():
			factor.x = clampf(minf(area.size.x, area.size.y) / size.x, factor.y * 0.7, factor.y * 1.3)
		factor *= Vector2(data.build, data.height) / 100.0
	if adjust.original:
		factor = Vector2.ONE
		angle = 0
	elif factor.x < 0.2 or factor.y < 0.2 or factor.x > 5 or factor.y > 5:
		factor = Vector2.ONE
		message = "Review · very different sizes. Kept the original scale."
	factor *= Vector2(adjust.width, adjust.width if item.mode == 0 else adjust.height) / 100.0
	var transform := Transform2D(angle + deg_to_rad(adjust.angle), factor, 0.0, Vector2.ZERO)
	transform.origin = anchor + Vector2(adjust.dx, adjust.dy) - transform.basis_xform(pivot)
	return {"joint": joint.id, "bend": bend, "anchor": anchor, "local": transform, "message": message, "size": size, "section": section}

# Both transforms sample the same preserved artwork. The bend plane is expressed
# in the original garment's coordinates, before any movement of the parent.
static func render_item(rig, item: Dictionary, transforms: Dictionary, pose: Dictionary) -> Dictionary:
	var fit := propose(rig, item)
	if fit.has("error"):
		return fit
	var local: Transform2D = fit.local
	if item.mode == 3:
		var swing := Transform2D(deg_to_rad(pose.get(item.id, 0)), Vector2.ZERO)
		swing.origin = fit.anchor - swing.basis_xform(fit.anchor)
		local = swing * local
	var world: Transform2D = transforms[fit.joint] * local
	var flex := {}
	var source := Rect2i(Vector2i.ZERO, Vector2i(fit.size))
	var bounds := Render.bounds(source, world)
	if not fit.bend.is_empty():
		var next: Transform2D = transforms[fit.bend.id] * local
		if not next.is_equal_approx(world):
			flex = {"point": local.affine_inverse() * point(fit.bend), "axis": Vector2.DOWN,
				"radius": maxf(1.5, fit.size.x * 0.45), "transform": next}
			bounds = bounds.merge(Render.bounds(source, next))
	var canvas := Rect2i(Vector2i.ZERO, rig.pieces.dimensions)
	var area := bounds.intersection(canvas)
	if not canvas.encloses(bounds):
		fit.message = "Review · part of this piece may be outside the canvas."
	if not area.has_area():
		return {"error": "Outside the canvas · reset its position."}
	if not Artwork.memory_available(Artwork.pixel_bytes(source.size) * 3 + Artwork.pixel_bytes(area.size) * 3):
		return {"error": "Too large for the available memory. Try a smaller copy."}
	var image := picture(fit.section)
	if not image:
		return {"error": "The saved pixels could not be read."}
	if item.tint != "ffffff":
		var color := Color(item.tint)
		for y in image.get_height():
			for x in image.get_width():
				image.set_pixel(x, y, image.get_pixel(x, y) * color)
	var layer := Artwork.make_layer(item.name, image, item.visible, 1.0, false, Vector2i.ZERO, item.id)
	layer.image = rig._warp(layer, world, area, flex, item.adjust.smooth) if not flex.is_empty() or item.adjust.smooth else Render._raster(layer, world, area)
	layer.offset = area.position
	fit.layer = layer
	return fit


static func dress(rig, drawing: Artwork, transforms: Dictionary, pose: Dictionary, warnings: Array) -> bool:
	var items: Array = rig.state.get("equipment", [])
	if items.size() + drawing.layers.size() > Artwork.MAX_LAYERS:
		warnings.append("Too many layers. Remove a piece or combine some body layers on a copy.")
		return false
	var ordered := items.duplicate()
	ordered.sort_custom(func(a,b): return a.order < b.order)
	var count := 0
	var used := {}
	var total := drawing.allocated_bytes()
	for item in ordered:
		if not item.visible:
			continue
		var result := render_item(rig, item, transforms, pose)
		if result.has("error"):
			warnings.append(item.name + " · " + result.error)
			continue
		if not result.message.is_empty():
			warnings.append(item.name + " · " + result.message)
		var slot: String = item.region.to_lower() + "/" + result.joint
		if used.has(slot):
			warnings.append("Check overlap · " + item.name + " and " + used[slot])
		used[slot] = item.name
		total += Artwork.pixel_bytes(Artwork.layer_bounds(result.layer).size)
		if total > Artwork.LAYER_BYTES_LIMIT:
			return false
		drawing.layers.insert(clampi(int(item.order), 0, rig.pieces.layers.size()) + count, result.layer)
		count += 1
	return true


static func resolve_attachments(item: Dictionary, rig) -> void:
	for pair in [["joint", "attachment_name"], ["bend", "bend_name"]]:
		var joint := joint_for(rig, item[pair[0]])
		if joint.is_empty() and item.get(pair[1]) is String:
			joint = joint_for(rig, item[pair[1]])
		if not joint.is_empty():
			item[pair[0]] = joint.id
			item[pair[1]] = joint.label


static func ready(rig) -> bool:
	for item in rig.state.get("equipment", []):
		if item.visible and propose(rig, item).has("error"):
			return false
	return true


static func signature(rig) -> String:
	var values: Dictionary = rig.state.duplicate()
	values.erase("pose")
	values.erase("name")
	return JSON.stringify(values).sha256_text()
