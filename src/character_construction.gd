extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const EXTENSION := "pixelbuild"
const VERSION := 1
const POSITION_STEP := 1.0 / 64.0
const PARTS := ["Head", "Neck", "Torso", "Left arm", "Left hand", "Right arm", "Right hand", "Left leg", "Left foot", "Right leg", "Right foot"]
const DRAW_ORDER := ["Right leg", "Right foot", "Left leg", "Left foot", "Right arm", "Right hand", "Neck", "Torso", "Left arm", "Left hand", "Head"]
const OPPOSITE := {"Left arm": "Right arm", "Left hand": "Right hand", "Left leg": "Right leg", "Left foot": "Right foot", "Right arm": "Left arm", "Right hand": "Left hand", "Right leg": "Left leg", "Right foot": "Left foot"}
const PROPORTIONS := ["Balanced", "Longer legs", "Compact"]
const ANGLES := ["Front", "Turn slightly left", "Turn slightly right"]
const LIGHTS := ["Upper left", "From above", "Upper right", "From the side"]
const PALETTES := [
	["#d69d7b", "#d69d7b", "#527b82", "#527b82", "#d69d7b", "#527b82", "#d69d7b", "#4b4965", "#44323f", "#4b4965", "#44323f"],
	["#af765b", "#af765b", "#855486", "#855486", "#af765b", "#855486", "#af765b", "#3e4157", "#362c3c", "#3e4157", "#362c3c"],
	["#805341", "#805341", "#718155", "#718155", "#805341", "#718155", "#805341", "#41465b", "#503b42", "#41465b", "#503b42"],
]
const BASE_PARTS := [
	[50, 22, 23, 25, 0], [50, 37, 11, 15, 0], [50, 61, 39, 45, 0],
	[27, 62, 13, 43, 15], [22, 85, 12, 14, 13],
	[73, 63, 13, 44, -13], [78, 86, 12, 14, -12],
	[40, 104, 17, 53, 5], [38, 131, 21, 11, 0],
	[60, 104, 17, 53, -5], [62, 131, 21, 11, 0],
]
const DEFAULT_NAME := "Untitled original character"

var state := {"name": "", "width": 128, "height": 192, "proportions": 0, "view": 0, "parts": {}, "outline": 1, "shade": 35, "highlight": true, "light": 0, "built": false}
var path := ""
var protected_path := ""
var _saved: Dictionary
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []


func _init() -> void:
	_saved = state.duplicate(true)


func dimensions() -> Vector2i:
	return Vector2i(state.width, state.height)


func title() -> String:
	return DEFAULT_NAME if state.name.is_empty() else String(state.name)


func dirty() -> bool:
	return state != _saved


func mark_saved(file_path: String) -> void:
	path = file_path
	_saved = state.duplicate(true)


func remember() -> void:
	_undo.append(state.duplicate(true))
	if _undo.size() > 48:
		_undo.pop_front()
	_redo.clear()


func set_value(key: String, value: Variant) -> void:
	if state[key] != value:
		remember()
		state[key] = value


func set_dimensions(value: Vector2i) -> void:
	if Artwork.valid_size(value) and value != dimensions():
		remember()
		state.width = value.x
		state.height = value.y


func copy_for_variation():
	var copy = new()
	copy.state = state.duplicate(true)
	copy.state.name = title().left(71) + " copy"
	copy.protected_path = path if not path.is_empty() else protected_path
	return copy


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> void:
	if can_undo():
		_redo.append(state)
		state = _undo.pop_back()


func redo() -> void:
	if can_redo():
		_undo.append(state)
		state = _redo.pop_back()


func place_shapes() -> void:
	if not state.parts.is_empty():
		return
	remember()
	for index in range(PARTS.size()):
		var part: String = PARTS[index]
		var base: Array = BASE_PARTS[index]
		var shape := {"x": float(base[0]), "y": float(base[1]), "width": float(base[2]), "length": float(base[3]), "tilt": float(base[4]), "color": PALETTES[0][index]}
		if state.proportions == 1:
			if part.contains("leg"):
				shape.length += 8
				shape.y += 2
			elif part.contains("foot"):
				shape.y += 6
			elif part == "Head":
				shape.width -= 2
		elif state.proportions == 2:
			if part.contains("leg"):
				shape.length -= 8
				shape.y -= 4
			elif part.contains("foot"):
				shape.y -= 8
			elif part == "Head":
				shape.width += 3
		state.parts[part] = shape


func edit_part(part: String, key: String, value: Variant, mirror: bool, save_undo := true) -> void:
	if key != "color":
		value = snappedf(float(value), POSITION_STEP)
	if not state.parts.has(part) or state.parts[part][key] == value:
		return
	if save_undo:
		remember()
	state.parts[part][key] = value
	if mirror and OPPOSITE.has(part):
		var reflected: Variant = value
		if key == "x":
			reflected = 100 - value
		elif key == "tilt":
			reflected = -value
		state.parts[OPPOSITE[part]][key] = reflected


func use_palette(index: int) -> void:
	if state.parts.is_empty():
		return
	remember()
	for part_index in range(PARTS.size()):
		state.parts[PARTS[part_index]].color = PALETTES[index][part_index]


func clear_light() -> void:
	if state.shade != 0 or state.highlight:
		remember()
		state.shade = 0
		state.highlight = false


func join_body() -> void:
	if state.parts.is_empty():
		return
	remember()
	var torso: Dictionary = state.parts.Torso
	var head: Dictionary = state.parts.Head
	var neck: Dictionary = state.parts.Neck
	var upper: float = torso.y - torso.length * 0.5
	var lower: float = head.y + head.length * 0.5
	neck.y = clampf((upper + lower) * 0.5, 0, 150)
	neck.x = (float(torso.x) + float(head.x)) * 0.5
	neck.length = minf(120.0, maxf(7.0, absf(upper - lower) + 7.0))
	neck.width = maxf(7.0, minf(24.0, absf(torso.x - head.x) + 6.0))
	for side in ["Left", "Right"]:
		var sign_value := -1.0 if side == "Left" else 1.0
		var arm: Dictionary = state.parts[side + " arm"]
		var hand: Dictionary = state.parts[side + " hand"]
		var leg: Dictionary = state.parts[side + " leg"]
		var foot: Dictionary = state.parts[side + " foot"]
		_attach(arm, Vector2(torso.x + torso.width * 0.39 * sign_value, upper + 7), 4.0)
		_attach(hand, _end_of(arm), 4.0)
		_attach(leg, Vector2(torso.x + torso.width * 0.25 * sign_value, torso.y + torso.length * 0.5), 7.0)
		_attach(foot, _end_of(leg), 5.0)


func _attach(part: Dictionary, joint: Vector2, overlap: float) -> void:
	var center: Vector2 = joint + Vector2.DOWN.rotated(deg_to_rad(part.tilt)) * (part.length * 0.5 - overlap)
	part.x = snappedf(clampf(center.x, 0.0, 100.0), POSITION_STEP)
	part.y = snappedf(clampf(center.y, 0.0, 150.0), POSITION_STEP)


func _end_of(part: Dictionary) -> Vector2:
	return Vector2(part.x, part.y) + Vector2.DOWN.rotated(deg_to_rad(part.tilt)) * (part.length * 0.5)


func layout(pixels: Vector2i) -> Transform2D:
	var scale := minf(pixels.x / 100.0, pixels.y / 150.0)
	return Transform2D(0.0, Vector2.ONE * scale, 0.0, (Vector2(pixels) - Vector2(100, 150) * scale) * 0.5)


func part_polygon(part_name: String, pixels: Vector2i, margin := 0.0) -> PackedVector2Array:
	var part: Dictionary = state.parts[part_name]
	var mapping := layout(pixels)
	var unit := mapping.get_scale().x
	var center := Vector2(part.x, part.y)
	var half := Vector2(part.width, part.length) * 0.5 + Vector2.ONE * (margin / unit)
	if state.view != 0:
		var direction := -1.0 if state.view == 1 else 1.0
		center.x = 50.0 + (center.x - 50.0) * 0.83 + direction * (3.0 if part_name == "Head" else 0.0)
		half.x *= 0.86 if direction * (part.x - 50.0) < 0.0 else 0.97
	var shape := PackedVector2Array()
	if part_name == "Head":
		shape = PackedVector2Array([Vector2(-0.78,-0.82),Vector2(-0.3,-1),Vector2(0.34,-1),Vector2(0.86,-0.75),Vector2(1,-0.22),Vector2(0.86,0.46),Vector2(0.49,0.87),Vector2(0.14,1),Vector2(-0.35,0.94),Vector2(-0.74,0.67),Vector2(-0.95,0.11),Vector2(-1,-0.43)])
	elif part_name == "Torso":
		shape = PackedVector2Array([Vector2(-0.66,-1),Vector2(0.66,-1),Vector2(1,-0.66),Vector2(0.87,-0.17),Vector2(0.65,0.34),Vector2(0.77,0.83),Vector2(0.42,1),Vector2(-0.42,1),Vector2(-0.77,0.83),Vector2(-0.65,0.34),Vector2(-0.87,-0.17),Vector2(-1,-0.66)])
	elif part_name.contains("foot"):
		shape = PackedVector2Array([Vector2(-0.47,-1),Vector2(0.52,-1),Vector2(0.63,-0.42),Vector2(1,-0.17),Vector2(1,0.62),Vector2(0.74,1),Vector2(-0.76,1),Vector2(-1,0.54),Vector2(-0.81,-0.35)])
	else:
		shape = PackedVector2Array([Vector2(-0.65,-1),Vector2(0.62,-1),Vector2(1,-0.57),Vector2(0.84,0.16),Vector2(0.65,0.8),Vector2(0.32,1),Vector2(-0.49,1),Vector2(-0.72,0.7),Vector2(-1,-0.36)])
	for index in range(shape.size()):
		shape[index] = mapping * (center + (shape[index] * half).rotated(deg_to_rad(part.tilt)))
	return shape


func preview(max_side: int, painted: bool, effects: bool, show_outline := false) -> Image:
	var requested := dimensions()
	var factor := minf(1.0, float(max_side) / maxi(requested.x, requested.y))
	var pixels := Vector2i((Vector2(requested) * factor).round()).max(Vector2i.ONE)
	var picture := Artwork.blank(pixels)
	if state.parts.is_empty():
		return picture
	if (effects or show_outline) and state.outline > 0:
		_outline(picture)
	for part in DRAW_ORDER:
		_paint_part(picture, part, painted, effects)
	return picture


func to_artwork() -> Artwork:
	var pixels := dimensions()
	var doc := Artwork.new(pixels)
	doc.title = title() + " drawing"
	if not state.built or state.parts.is_empty():
		return doc
	var separate: bool = Artwork.pixel_bytes(pixels) * (PARTS.size() + 1) <= Artwork.HISTORY_BYTES_LIMIT
	var bytes := Artwork.pixel_bytes(pixels) * (PARTS.size() + 1 if separate else 4)
	if not Artwork.memory_available(bytes):
		return null
	doc.layers.clear()
	if state.outline > 0:
		var edges := Artwork.blank(pixels)
		_outline(edges)
		doc.layers.append(Artwork.make_layer("Outline", edges))
	if separate:
		for part in DRAW_ORDER:
			var layer := Artwork.blank(pixels)
			_paint_part(layer, part, true, true)
			doc.layers.append(Artwork.make_layer(part, layer))
	else:
		# A construction file still keeps every part editable at the largest drawing sizes.
		for group in [["Right leg", "Right foot", "Left leg", "Left foot", "Right arm", "Right hand"], ["Neck", "Torso", "Left arm", "Left hand"], ["Head"]]:
			var layer := Artwork.blank(pixels)
			for part in group:
				_paint_part(layer, part, true, true)
			doc.layers.append(Artwork.make_layer("Lower body" if group.size() == 6 else ("Upper body" if group.size() == 4 else "Head"), layer))
	doc.selected = doc.layers.size() - 1
	return doc


func _outline(image: Image) -> void:
	var margin := maxf(1.0, state.outline * layout(image.get_size()).get_scale().x * 0.55)
	for part in DRAW_ORDER:
		_scan_shape(image, part_polygon(part, image.get_size(), margin), Color("#211d2d"), 0.0, false)


func _paint_part(image: Image, part: String, painted: bool, effects: bool) -> void:
	var color := Color(state.parts[part].color) if painted else Color("#8cabba") if state.built else Color("#6c859e")
	_scan_shape(image, part_polygon(part, image.get_size()), color, state.shade * 0.01 if effects else 0.0, effects and state.highlight)


func _scan_shape(image: Image, points: PackedVector2Array, ink: Color, strength: float, highlight: bool) -> void:
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var lit := ink.lightened(0.34 if highlight else 0.0)
	var dark := ink.darkened(strength)
	for y in range(maxi(0, floori(bounds.position.y)), mini(image.get_height(), ceili(bounds.end.y))):
		var sample := y + 0.5
		var start := INF
		var end := -INF
		for edge in range(points.size()):
			var a := points[edge]
			var b := points[(edge + 1) % points.size()]
			if (a.y <= sample and b.y > sample) or (b.y <= sample and a.y > sample):
				var x := lerpf(a.x, b.x, (sample - a.y) / (b.y - a.y))
				start = minf(start, x)
				end = maxf(end, x)
		if start >= end:
			continue
		var left := maxi(0, ceili(start - 0.5))
		var right := mini(image.get_width(), ceili(end - 0.5))
		if right <= left:
			continue
		var width := right - left
		image.fill_rect(Rect2i(left, y, width, 1), ink)
		if strength == 0.0 and not highlight:
			continue
		var proportion := (sample - bounds.position.y) / maxf(bounds.size.y, 1.0)
		if state.light == 1:
			if proportion > 0.65:
				image.fill_rect(Rect2i(left, y, width, 1), dark)
			elif proportion < 0.18:
				image.fill_rect(Rect2i(left, y, width, 1), lit)
		else:
			var shadow := clampi(roundi(width * (0.20 + proportion * (0.22 if state.light != 3 else 0.05))), 0, width)
			var glint := clampi(roundi(width * (0.16 - proportion * 0.12)), 0, width - shadow)
			var from_right: bool = state.light == 2
			if shadow > 0:
				image.fill_rect(Rect2i(left if from_right else right - shadow, y, shadow, 1), dark)
			if glint > 0:
				image.fill_rect(Rect2i(right - glint if from_right else left, y, glint, 1), lit)


static func load_source(data: Variant):
	if not data is Dictionary or data.get("version") != VERSION or not data.get("state") is Dictionary:
		return null
	var saved: Dictionary = data.state
	if not saved.get("name") is String or saved.name.length() > 80 or not saved.get("built") is bool or not saved.get("highlight") is bool:
		return null
	for field in [["width", 1, Artwork.MAX_SIDE], ["height", 1, Artwork.MAX_SIDE], ["proportions", 0, PROPORTIONS.size() - 1], ["view", 0, ANGLES.size() - 1], ["outline", 0, 4], ["shade", 0, 75], ["light", 0, LIGHTS.size() - 1]]:
		var value: Variant = saved.get(field[0])
		if not _within(value, field[1], field[2]) or float(value) != floorf(float(value)):
			return null
		saved[field[0]] = int(value)
	if not saved.get("parts") is Dictionary:
		return null
	if saved.parts.is_empty():
		if saved.built:
			return null
	elif saved.parts.size() != PARTS.size():
		return null
	for part in saved.parts:
		if not part in PARTS:
			return null
		var shape: Variant = saved.parts[part]
		if not shape is Dictionary or not shape.get("color") is String or not Color.html_is_valid(shape.color):
			return null
		for field in [["x", 0.0, 100.0], ["y", 0.0, 150.0], ["width", 1.0, 120.0], ["length", 1.0, 120.0], ["tilt", -80.0, 80.0]]:
			if not _within(shape.get(field[0]), field[1], field[2]):
				return null
			shape[field[0]] = snappedf(float(shape[field[0]]), POSITION_STEP)
	var profile = new()
	profile.state = saved.duplicate(true)
	return profile


static func _within(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and value >= low and value <= high
