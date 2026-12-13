extends RefCounted

const Coverage = preload("res://src/joint_coverage.gd")
const Fit = preload("res://src/equipment_fit.gd")
var fit_warnings := []
const Artwork = preload("res://src/artwork.gd")
const Selection = preload("res://src/art_selection.gd")
const Sprite = preload("res://src/sprite_motion.gd")
const Render = preload("res://src/animation_render.gd")
const Details = preload("res://src/component_details.gd")
const Project = preload("res://src/anatomy_project.gd")
const EXTENSION := "pixelrig"
const FILTER := "*.pixelrig ; Movable drawing"
const SIGNATURE := "PIXRIG1\n"
const CHUNK := 256 * 1024
const LIMIT := 72
const STARTERS := ["Human", "Fantasy humanoid", "Quadruped", "Winged", "Custom"]
const HUMAN := [
	["hips", "Hips", "", 0.50, 0.55, ""], ["waist", "Lower torso", "hips", 0.50, 0.43, "spine01"],
	["chest", "Upper torso", "waist", 0.50, 0.34, "spine03"], ["neck", "Neck", "chest", 0.50, 0.21, "neck01"],
	["head", "Head", "neck", 0.50, 0.155, "head"], ["hair", "Hair", "head", 0.50, 0.055, ""],
]
const LEFT := [
	["shoulder", "upper arm", "chest", 0.66, 0.28, "upperarm01"], ["elbow", "forearm", "shoulder", 0.74, 0.43, "lowerarm01"],
	["hand", "hand", "elbow", 0.81, 0.56, "wrist"], ["thigh", "upper leg", "hips", 0.59, 0.55, "upperleg01"],
	["knee", "lower leg", "thigh", 0.61, 0.73, "lowerleg01"], ["foot", "foot", "knee", 0.63, 0.92, "foot"],
]

var path := ""
var protected_path := ""
var connection_warning := ""
var source: Artwork
var pieces: Artwork
var state := {"name": "Movable character", "joints": [], "bindings": {}, "pose": {}, "view": "Front", "deform": 0, "smooth": false}
var _saved := {}
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []


func prepare(drawing: Artwork) -> bool:
	const SourceCopies := 2
	var cost := 0
	for layer in drawing.layers:
		cost += Artwork.pixel_bytes(Artwork.layer_bounds(layer).size)
	if not Artwork.memory_available(cost * SourceCopies):
		return false
	source = drawing.copy_for_variation(true)
	pieces = drawing.copy_for_variation(true)
	if not source or not pieces:
		return false
	protected_path = drawing.path if not drawing.path.is_empty() else drawing.protected_path
	Sprite.identify_layers(pieces)
	state.name = drawing.title + " · movable"
	return true


func title() -> String:
	return state.name


func connected_count() -> int:
	var count := 0
	for layer in pieces.layers:
		var binding: Dictionary = state.bindings.get(layer.prep_id,{})
		if layer.visible and layer.opacity>0 and binding.get("visible",true) and not joint(binding.get("joint","")).is_empty() and Artwork.layer_ink_bounds(layer).has_area():
			count+=1
	return count


func dirty() -> bool:
	return state != _saved


func seed(index: int) -> void:
	var bounds := Rect2i()
	for layer in pieces.layers:
		if layer.visible:
			var ink := Artwork.layer_ink_bounds(layer)
			if ink.has_area():
				bounds = bounds.merge(ink) if bounds.has_area() else ink
	if not bounds.has_area():
		bounds = Rect2i(Vector2i.ZERO, pieces.dimensions)
	var next := state.duplicate(true)
	next.family = STARTERS[index]
	next.starter = index
	next.customized = false
	if next.has("profile"):
		next.profile.family = next.family
	next.joints.clear()
	next.bindings.clear()
	next.erase("coverage")
	if next.deform==3:
		next.deform=0
	next.pose.clear()
	var rows := HUMAN.duplicate(true)
	if index < 2 or index == 3:
		for side in ["L", "R"]:
			for spec in LEFT:
				var axial: bool = spec[2] in ["chest", "hips"]
				rows.append([spec[0] + "." + side, ("Left " if side == "L" else "Right ") + spec[1],
					spec[2] if axial else spec[2] + "." + side, spec[3] if side == "L" else 1.0 - spec[3], spec[4], spec[5] + "." + side])
	if index == 1:
		rows.append_array([["tail", "Tail base", "hips", 0.55, 0.58, ""], ["tail_tip", "Tail end", "tail", 0.73, 0.78, ""]])
	if index == 2:
		rows = [["hips", "Hindquarters", "", 0.30, 0.49, ""], ["chest", "Chest", "hips", 0.68, 0.48, ""],
			["neck", "Neck", "chest", 0.74, 0.36, ""], ["head", "Head", "neck", 0.80, 0.24, ""], ["tail", "Tail", "hips", 0.13, 0.39, ""]]
		for side in ["L", "R"]:
			var depth := -0.035 if side == "L" else 0.04
			for leg in ["fore", "hind"]:
				var x := (0.68 if leg == "fore" else 0.32) + depth
				rows.append_array([["%s.%s" % [leg, side], "%s upper leg · %s" % [leg.capitalize(), side], "chest" if leg == "fore" else "hips", x, 0.55, ""],
					["%s_knee.%s" % [leg, side], "%s leg bend · %s" % [leg.capitalize(), side], "%s.%s" % [leg, side], x - 0.02, 0.72, ""],
					["%s_foot.%s" % [leg, side], "%s paw · %s" % [leg.capitalize(), side], "%s_knee.%s" % [leg, side], x + 0.01, 0.90, ""]])
		if not next.get("view_confirmed",false) and next.view in ["Front","Unconfirmed"]:
			next.view = "Side"
	if index == 3:
		rows.append_array([["wing.L", "Left wing base", "chest", 0.65, 0.29, ""], ["wing_tip.L", "Left wing bend", "wing.L", 0.81, 0.16, ""],
			["wing.R", "Right wing base", "chest", 0.35, 0.29, ""], ["wing_tip.R", "Right wing bend", "wing.R", 0.19, 0.16, ""]])
	if index == 4:
		rows = [["base", "Main part", "", 0.50, 0.50, ""]]
	for row in rows:
		var point := Vector2(bounds.position) + Vector2(bounds.size) * Vector2(row[3], row[4])
		next.joints.append(_joint(row[0], row[1], row[2], point, row[5]))
	_change(next)


static func _joint(id: String, label: String, parent: String, point: Vector2, link: String) -> Dictionary:
	return {"id": id, "label": label, "parent": parent, "point": [point.x, point.y], "link": link, "locked": false,
		"min": -150.0 if "elbow" not in id and "knee" not in id else -100.0, "max": 150.0 if "elbow" not in id and "knee" not in id else 100.0}


func _change(next: Dictionary, new_pieces: Artwork = null) -> bool:
	if next == state and not new_pieces:
		return false
	_undo.append({"state": state, "pieces": pieces})
	if _undo.size() > 24:
		_undo.pop_front()
	_redo.clear()
	state = next
	if new_pieces:
		pieces = new_pieces
	return true


func history(forward: bool) -> bool:
	var from := _redo if forward else _undo
	var to := _undo if forward else _redo
	if from.is_empty():
		return false
	to.append({"state": state, "pieces": pieces})
	var latest: Dictionary = from.pop_back()
	state = latest.state
	pieces = latest.pieces
	return true


func add_joint(label: String, parent: String, point: Vector2) -> String:
	if state.joints.size() >= LIMIT:
		return ""
	var id := Details.new_id()
	var next := state.duplicate(true)
	next.customized = true
	next.joints.append(_joint(id, label.strip_edges().left(64), parent, point, ""))
	_change(next)
	return id


func joint(id: String) -> Dictionary:
	for item in state.joints:
		if item.id == id:
			return item
	return {}


func edit_joint(id: String, field: String, value: Variant) -> bool:
	var next := state.duplicate(true)
	if field == "parent":
		var ancestor := str(value)
		while not ancestor.is_empty():
			if ancestor == id:
				return false
			ancestor = str(joint(ancestor).get("parent", ""))
	for item in next.joints:
		if item.id == id and field in ["point", "label", "locked", "parent", "min", "max"]:
			item[field] = value
			next.customized = true
			return _change(next)
	return false


func remove_joint(id: String) -> void:
	var selected := joint(id)
	if selected.is_empty():
		return
	var next := state.duplicate(true)
	next.customized = true
	next.pose.erase(id)
	next.joints = next.joints.filter(func(row: Dictionary) -> bool: return row.id != id)
	for row in next.joints:
		if row.parent == id:
			row.parent = selected.parent
	for layer in next.bindings:
		if next.bindings[layer].joint == id:
			next.bindings[layer].joint = selected.parent
	_change(next)


func bind_layer(index: int, id: String, changes := {}) -> void:
	if index < 0 or index >= pieces.layers.size():
		return
	var key: String = pieces.layers[index].prep_id
	var next := state.duplicate(true)
	var binding: Dictionary = next.bindings.get(key, {"joint": id, "order": 0, "visible": true})
	binding.joint = id
	binding.merge(changes, true)
	next.bindings[key] = binding
	_change(next)


func mark(index: int, corners: PackedVector2Array, label: String, id: String) -> String:
	if corners.size() < 3:
		return "Mark a shape around the part first."
	var area: Selection = Selection.polygon(corners, Rect2i(Vector2i.ZERO, pieces.dimensions))
	var made := Sprite.separate(pieces, index, area, label)
	if made.has("error"):
		return made.error
	var drawing: Artwork = made.drawing
	var key: String = drawing.layers[drawing.selected].prep_id
	var next := state.duplicate(true)
	next.bindings[key] = {"joint": id, "order": 0, "visible": true}
	_change(next, drawing)
	return ""


func set_pose(pose: Dictionary) -> void:
	var next := state.duplicate(true)
	next.pose.clear()
	for item in state.get("equipment", []):
		if item.mode == 3 and pose.has(item.id):
			next.pose[item.id] = Project.number(pose[item.id], 0, -180, 180)
	for row in next.joints:
		var value := Project.number(pose.get(row.id), 0, row.min, row.max)
		if not is_zero_approx(value):
			next.pose[row.id] = value
	_change(next)


func turn(id: String, value: float) -> void:
	if joint(id).get("locked", true):
		return
	var pose: Dictionary = state.pose.duplicate()
	pose[id] = value
	set_pose(pose)


func world(pose: Dictionary) -> Dictionary:
	var result := {}
	for item in state.joints:
		_world(item, pose, result)
	return result


func _world(item: Dictionary, pose: Dictionary, result: Dictionary) -> Transform2D:
	if result.has(item.id):
		return result[item.id]
	var own := Transform2D(deg_to_rad(float(pose.get(item.id, 0.0))), Vector2.ZERO)
	var point := Vector2(item.point[0], item.point[1])
	own.origin = point - own.basis_xform(point)
	var parent := joint(item.parent)
	if not parent.is_empty():
		own = _world(parent, pose, result) * own
	result[item.id] = own
	return own


func drag(id: String, destination: Vector2, follow: bool, from: Dictionary) -> Dictionary:
	var item := joint(id)
	if item.is_empty() or item.locked:
		return from
	var pose := from.duplicate()
	var point := Vector2(item.point[0], item.point[1])
	if not follow:
		var transforms := world(pose)
		var pivot: Vector2 = transforms[id] * point
		var parent: Transform2D = transforms.get(item.parent, Transform2D.IDENTITY)
		var base_direction := parent.basis_xform(Vector2.DOWN)
		pose[id] = clampf(rad_to_deg(base_direction.angle_to(destination - pivot)), item.min, item.max)
		return pose
	for iteration in 7:
		var linked: Dictionary = joint(item.parent)
		var count := 0
		while not linked.is_empty() and count < 3:
			if count > 0 and (linked.id in ["hips", "chest", "waist", "neck"] or linked.parent.is_empty()):
				break
			if not linked.locked:
				var transforms := world(pose)
				var pivot: Vector2 = transforms[linked.id] * Vector2(linked.point[0], linked.point[1])
				var end: Vector2 = transforms[id] * point
				var delta := rad_to_deg((end - pivot).angle_to(destination - pivot))
				pose[linked.id] = clampf(float(pose.get(linked.id, 0)) + delta, linked.min, linked.max)
			linked = joint(linked.parent)
			count += 1
	return pose


func apply_compatible_pose(values: Dictionary) -> int:
	var target: Dictionary = state.pose.duplicate()
	var count := 0
	for item in state.joints:
		if values.has(item.link) and not item.locked:
			var angles: Array = values[item.link]
			target[item.id] = angles[0] if state.view == "Side" else -float(angles[2])
			count += 1
	if count > 0:
		set_pose(target)
	return count


func pose_image(draft: Dictionary, base_only := false) -> Artwork:
	fit_warnings.clear()
	var transforms := world(draft)
	var extensions := []
	var bends := Coverage.zones(self,draft) if state.deform==3 else {}
	var out := Artwork.new(pieces.dimensions)
	out.title = state.name
	out.layers.clear()
	var order := []
	var resident := 0
	for i in pieces.layers.size():
		var layer: Dictionary = pieces.layers[i]
		var binding: Dictionary = state.bindings.get(layer.prep_id, {})
		order.append({"index": i, "order": i + int(binding.get("order", 0)), "binding": binding})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order if a.order != b.order else a.index < b.index)
	for row in order:
		var layer: Dictionary = pieces.layers[row.index].duplicate()
		var binding: Dictionary = row.binding
		layer.visible = layer.visible and binding.get("visible", true)
		var id: String = binding.get("joint", "")
		var transform_at: Transform2D = transforms.get(id, Transform2D.IDENTITY)
		var regions: Array = bends.get(layer.prep_id,[])
		var flex := _flex_joint(id, transforms, layer) if layer.image and state.deform in [1,2] else {}
		if layer.image and (transform_at != Transform2D.IDENTITY or not flex.is_empty() or not regions.is_empty()):
			var area := Coverage.bounds(layer,transform_at,regions).intersection(Rect2i(Vector2i.ZERO, pieces.dimensions))
			resident += Artwork.pixel_bytes(area.size)
			if resident > Artwork.LAYER_BYTES_LIMIT or not Artwork.memory_available(resident * 2):
				return null
			if not flex.is_empty():
				area = area.merge(Render.bounds(Artwork.layer_ink_bounds(layer), flex.transform)).intersection(Rect2i(Vector2i.ZERO, pieces.dimensions))
				resident += Artwork.pixel_bytes(area.size)
				if resident > Artwork.LAYER_BYTES_LIMIT or not Artwork.memory_available(resident * 2):
					return null
			var mesh_mode: bool = not flex.is_empty() or state.smooth
			if state.deform==3 and area.has_area() and (not regions.is_empty() or state.smooth):
				layer.image=Coverage.raster(self,layer,transform_at,area,regions,state.smooth)
				if layer.visible:
					for zone in regions:
						if zone.cap>0:
							extensions.append({"source":pieces.layers[row.index],"world":transform_at,"zone":zone,"layer":layer})
			else:
				layer.image = (_warp(layer, transform_at, area, flex, state.smooth) if mesh_mode else Render._raster(layer, transform_at, area)) if area.has_area() else null
			layer.offset = area.position if layer.image else Vector2i.ZERO
		out.layers.append(layer)
	for job in extensions:
		Coverage.extend(job.source,job.world,job.zone,job.layer,out.layers)
	if not base_only and not Fit.dress(self, out, transforms, draft, fit_warnings):
		return null
	return out


func _flex_joint(id: String, transforms: Dictionary, layer: Dictionary) -> Dictionary:
	var area := Artwork.layer_bounds(layer)
	for item in state.joints:
		if item.parent != id:
			continue
		if transforms[item.id] == transforms.get(id, Transform2D.IDENTITY):
			continue
		var point := Vector2(item.point[0], item.point[1])
		if Rect2(area).grow(2).has_point(point):
			var parent := joint(id)
			var start := Vector2(parent.point[0], parent.point[1])
			var axis := (point - start).normalized()
			if axis.is_zero_approx():
				axis = Vector2.DOWN
			return {"point": point, "axis": axis, "transform": transforms[item.id],
				"radius": maxf(3.0, minf(area.size.x, area.size.y) * (0.55 if state.deform == 2 else 0.28))}
	return {}


static func _bend(point: Vector2, transform_at: Transform2D, flex: Dictionary) -> Vector2:
	if flex.is_empty():
		return transform_at * point
	var offset: Vector2 = point - flex.point
	var along: float = offset.dot(flex.axis)
	var blend := smoothstep(-float(flex.radius), float(flex.radius), along)
	return (transform_at * point).lerp(flex.transform * point, blend)


static func _warp(layer: Dictionary, transform_at: Transform2D, area: Rect2i, flex: Dictionary, filtered: bool) -> Image:
	var source_image: Image = layer.image
	var from := Rect2(Artwork.layer_ink_bounds(layer))
	var result := Artwork.blank(area.size)
	var step := clampi(ceili(maxf(from.size.x, from.size.y) / 20.0), 3, 48)
	for y in range(int(from.position.y), int(from.end.y), step):
		for x in range(int(from.position.x), int(from.end.x), step):
			var a := Vector2(x, y)
			var b := Vector2(minf(from.end.x, x + step), y)
			var c := Vector2(b.x, minf(from.end.y, y + step))
			var d := Vector2(x, c.y)
			_triangle(result, area, source_image, layer.offset, [a, b, c], [_bend(a, transform_at, flex), _bend(b, transform_at, flex), _bend(c, transform_at, flex)], filtered)
			_triangle(result, area, source_image, layer.offset, [a, c, d], [_bend(a, transform_at, flex), _bend(c, transform_at, flex), _bend(d, transform_at, flex)], filtered)
	return result


static func _triangle(result: Image, area: Rect2i, original: Image, offset: Vector2i, original_points: Array, new_points: Array, filtered: bool) -> void:
	var a: Vector2 = new_points[0]
	var b: Vector2 = new_points[1]
	var c: Vector2 = new_points[2]
	var matrix := Transform2D(b - a, c - a, a)
	if absf(matrix.determinant()) < 0.00001:
		return
	var inverse := matrix.affine_inverse()
	var low := Vector2i(a.min(b).min(c).floor()).max(area.position)
	var high := Vector2i(a.max(b).max(c).ceil()).min(area.end)
	for y in range(low.y, high.y):
		for x in range(low.x, high.x):
			var uv := inverse * Vector2(x + 0.5, y + 0.5)
			if uv.x < -0.0001 or uv.y < -0.0001 or uv.x + uv.y > 1.0001:
				continue
			var from: Vector2 = original_points[0] * (1.0 - uv.x - uv.y) + original_points[1] * uv.x + original_points[2] * uv.y - Vector2(offset)
			var sample := Vector2i(from.floor())
			if Rect2i(Vector2i.ZERO, original.get_size()).has_point(sample):
				var pixel := original.get_pixelv(sample)
				if filtered:
					pixel = _filtered(original, from - Vector2(0.5, 0.5))
				if pixel.a > 0.0:
					result.set_pixelv(Vector2i(x, y) - area.position, pixel)


static func _filtered(image: Image, point: Vector2) -> Color:
	var corner := Vector2i(point.floor())
	var fraction := point - Vector2(corner)
	var premultiplied := Vector4.ZERO
	for y in 2:
		for x in 2:
			var pixel := corner + Vector2i(x, y)
			if Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel):
				var shade := image.get_pixelv(pixel)
				var weight := (fraction.x if x else 1 - fraction.x) * (fraction.y if y else 1 - fraction.y) * shade.a
				premultiplied += Vector4(shade.r, shade.g, shade.b, 1.0) * weight
	if premultiplied.w <= 0:
		return Color.TRANSPARENT
	var color := premultiplied / premultiplied.w
	return Color(color.x, color.y, color.z, premultiplied.w)


func copy():
	var result = new()
	result.state = state.duplicate(true)
	result._saved = result.state.duplicate(true)
	result.source = source
	result.pieces = pieces
	return result


func packed_copy() -> PackedByteArray:
	var temp := _scratch()
	var result := PackedByteArray()
	if copy().save(temp) == OK:
		var file := FileAccess.open(temp, FileAccess.READ)
		if file and file.get_length() <= Artwork.MAX_PNG_BYTES:
			result = file.get_buffer(file.get_length())
		file = null
	_drop_files([temp])
	return result


static func from_packed(bytes: PackedByteArray) -> Dictionary:
	var temp := _scratch()
	if bytes.is_empty() or bytes.size() > Artwork.MAX_PNG_BYTES or Artwork.write_local(temp, bytes) != OK:
		return {"error": "The movement has no usable drawing. Open a saved movable drawing instead."}
	var loaded := read(temp)
	_drop_files([temp])
	if loaded.has("rig"):
		loaded.rig.path = ""
	return loaded


func save(file_path: String) -> Error:
	var rows: Array = []
	for layer in pieces.layers:
		rows.append(layer.prep_id)
	# Never publish a rig whose connections would silently disappear when read.
	var checked := _clean(state,pieces.dimensions,rows)
	if checked.is_empty() or checked.bindings.size()!=state.bindings.size():
		return ERR_INVALID_DATA
	var scratch := _scratch()
	var original_file := scratch + "-source.tmp"
	var layers_file := scratch + "-parts.tmp"
	var original := source.copy_for_variation(true) as Artwork
	var cut := pieces.copy_for_variation(true) as Artwork
	if not original or not cut:
		return ERR_OUT_OF_MEMORY
	var result := original.save_project(original_file)
	if result == OK:
		result = cut.save_project(layers_file)
	var header := JSON.stringify({"version": 1, "parts": rows, "state": state}).to_utf8_buffer()
	if result == OK and header.size() > Project.MAX_FILE:
		result = ERR_INVALID_DATA
	if result == OK:
		result = Artwork.write_atomic(file_path, func(out: FileAccess) -> Error:
			out.store_buffer(SIGNATURE.to_ascii_buffer())
			out.store_32(header.size())
			out.store_buffer(header)
			for name in [original_file, layers_file]:
				var stream := FileAccess.open(name, FileAccess.READ)
				if not stream:
					return ERR_CANT_OPEN
				if stream.get_length() > Artwork.MAX_PORTABLE_BYTES:
					return ERR_OUT_OF_MEMORY
				out.store_64(stream.get_length())
				var code := _stream(stream, out, stream.get_length())
				if code != OK:
					return code
			return out.get_error()
		)
	_drop_files([original_file, layers_file])
	if result == OK:
		path = file_path
		_saved = state.duplicate(true)
	return result


static func read(file_path: String) -> Dictionary:
	var problem := {"error": "This is not a supported movable drawing or the file is incomplete."}
	var file := FileAccess.open(file_path, FileAccess.READ)
	if not file or file.get_buffer(SIGNATURE.length()).get_string_from_ascii() != SIGNATURE:
		return problem
	var length := file.get_32()
	if length < 2 or length > Project.MAX_FILE or file.get_position() + length > file.get_length():
		return problem
	var data: Variant = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	if not data is Dictionary or data.get("version") != 1 or not data.get("state") is Dictionary or not data.get("parts") is Array:
		return problem
	var scratch := _scratch()
	var parsed: Array[Artwork] = []
	for suffix in ["-source.tmp", "-parts.tmp"]:
		if file.get_position() + 8 > file.get_length():
			return problem
		var count := file.get_64()
		if count < 4 or count > Artwork.MAX_PORTABLE_BYTES or count > file.get_length() - file.get_position():
			return problem
		var temp: String = scratch + suffix
		var output := FileAccess.open(temp, FileAccess.WRITE)
		if not output:
			return {"error": "The studio could not open a private working copy. Check available disk space."}
		var status := _stream(file, output, count)
		output.close()
		var loaded := Artwork.load_project(temp) if status == OK else {}
		_drop_files([temp])
		if not loaded.has("document"):
			return problem
		parsed.append(loaded.document)
	if file.get_position() != file.get_length() or parsed[0].dimensions != parsed[1].dimensions or data.parts.size() != parsed[1].layers.size():
		return {"error": "The original and separated layers could not be recovered from this file."}
	var clean := _clean(data.state, parsed[0].dimensions, data.parts)
	if clean.is_empty():
		return {"error": "The saved joints are damaged or refer to missing parts."}
	var result = new()
	if clean.bindings.size()!=data.state.bindings.size():
		result.connection_warning="Some saved connections refer to missing layers or joints. Review the layers and save a new copy."
		result.protected_path=file_path
	result.source = parsed[0]
	result.pieces = parsed[1]
	result.source.path = ""
	result.pieces.path = ""
	for i in data.parts.size():
		result.pieces.layers[i].prep_id = data.parts[i]
	result.state = clean
	result._saved = clean.duplicate(true)
	result.path = file_path if result.connection_warning.is_empty() else ""
	return {"rig": result}


static func _scratch() -> String:
	var folder := OS.get_environment("TEMP")
	if folder.is_empty():
		folder = ProjectSettings.globalize_path("user://")
	return folder.path_join("pixel-studio-rig-" + Crypto.new().generate_random_bytes(16).hex_encode())


static func _stream(source_file: FileAccess, target: FileAccess, count: int) -> Error:
	while count > 0:
		var size := mini(count, CHUNK)
		var bytes := source_file.get_buffer(size)
		if bytes.size() != size:
			return ERR_FILE_CORRUPT
		target.store_buffer(bytes)
		if target.get_error() != OK:
			return target.get_error()
		count -= size
	return OK


static func _drop_files(files: Array) -> void:
	for path in files:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _clean(data: Dictionary, extent: Vector2i, parts_value: Array) -> Dictionary:
	if not data.get("joints") is Array or data.joints.size() > LIMIT or not data.get("bindings") is Dictionary or not data.get("pose") is Dictionary:
		return {}
	var positions := {}
	var result := {"name": Details.label(data.get("name"), 100), "joints": [], "bindings": {}, "pose": {},
		"view": Details.label(data.get("view", "Front"), 40), "deform": int(Project.number(data.get("deform"), 0, 0, 3)),
		"smooth": data.get("smooth") == true}
	if result.view.is_empty():
		result.view = "Front"
	for key in ["customized","view_confirmed"]:
		if data.has(key):
			result[key] = data[key]==true
	if data.has("starter") and Details.whole(data.starter) and data.starter>=0 and data.starter<STARTERS.size():
		result.starter = int(data.starter)
	if data.has("parts_revision") and Details.valid_id(data.parts_revision):
		result.parts_revision = data.parts_revision
	if data.has("family"):
		result.family = Details.label(data.family)
	if data.has("fit_id") and Details.valid_id(data.fit_id):
		result.fit_id = data.fit_id
	if data.has("profile"):
		var setup: Variant = data.profile
		if not setup is Dictionary or not Details.valid_pair(setup.get("origin")):
			return {}
		result.profile = {"family": Details.label(setup.get("family")), "ground": int(Details.number(setup.get("ground"), extent.y-1, 0, extent.y-1)),
			"origin": Details.packed(Details.pair(setup.origin).clamp(Vector2i.ZERO, extent - Vector2i.ONE))}
		for key in ["scale", "build", "height"]:
			result.profile[key] = int(Details.number(setup.get(key), 100, 10, 400))
	if data.has("equipment"):
		if not Fit.validate(data.equipment):
			return {}
		result.equipment = data.equipment
		for item in result.equipment:
			if item.mode == 3 and data.pose.has(item.id):
				result.pose[item.id] = Project.number(data.pose[item.id], 0, -180, 180)
	for row in data.joints:
		if not row is Dictionary or not row.get("id") is String or row.id.is_empty() or row.id.length() > 80 or positions.has(row.id):
			return {}
		var point: Variant = row.get("point")
		if not point is Array or point.size() != 2 or not row.get("parent") is String:
			return {}
		var joint_data := _joint(row.id, Details.label(row.get("label"), 64), row.parent,
			Vector2(Project.number(point[0], 0, 0, extent.x - 1), Project.number(point[1], 0, 0, extent.y - 1)), Details.label(row.get("link"), 40))
		joint_data.locked = row.get("locked") == true
		joint_data.min = Project.number(row.get("min"), -150, -180, 0)
		joint_data.max = Project.number(row.get("max"), 150, 0, 180)
		positions[row.id] = joint_data
		result.joints.append(joint_data)
		var turn_value := Project.number(data.pose.get(row.id), 0, joint_data.min, joint_data.max)
		if not is_zero_approx(turn_value):
			result.pose[row.id] = turn_value
	for item in result.joints:
		var seen := {item.id: true}
		var id: String = item.parent
		while not id.is_empty():
			if not positions.has(id) or seen.has(id):
				return {}
			seen[id] = true
			id = positions[id].parent
	var unique := {}
	for id in parts_value:
		if not id is String or id.is_empty() or id.length() > 80 or unique.has(id):
			return {}
		unique[id] = true
		var row: Variant = data.bindings.get(id)
		if row is Dictionary and (positions.has(row.get("joint")) or row.get("joint") == ""):
			result.bindings[id] = {"joint": row.joint, "order": int(Project.number(row.get("order"), 0, -100, 100)), "visible": row.get("visible") != false}
	if data.has("coverage"):
		result.coverage=Coverage.clean(data.coverage,positions,result.bindings)
	return result
