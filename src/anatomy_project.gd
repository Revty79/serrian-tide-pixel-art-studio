extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const EXTENSION := "pixelanatomy"
const POSE_EXTENSION := "pixelpose"
const FILTER := "*.pixelanatomy ; Editable 3D character\n*.pixelpose ; Reusable body pose"
const MAX_FILE := 2 * 1024 * 1024
const VERSION := 1
const BODY := {
	"height": "Height", "weight": "Build", "muscle": "Muscle", "fat": "Softness at the waist",
	"shoulders": "Shoulder width", "chest": "Chest depth", "torso": "Torso length",
	"waist": "Waist shape", "hips": "Hip width", "neck": "Neck size",
	"face": "Face width", "jaw": "Chin width", "nose": "Nose depth",
	"l_arm": "Left arm length", "r_arm": "Right arm length",
	"l_leg": "Left leg length", "r_leg": "Right leg length",
	"l_hand": "Left hand size", "r_hand": "Right hand size",
	"l_foot": "Left foot size", "r_foot": "Right foot size",
}
const PARTS := {
	"root": ["Hips and whole body", Vector3(-60, -180, -45), Vector3(60, 180, 45)],
	"spine01": ["Lower back", Vector3(-25, -25, -20), Vector3(35, 25, 20)],
	"spine03": ["Upper back", Vector3(-30, -30, -25), Vector3(35, 30, 25)],
	"neck01": ["Neck", Vector3(-45, -50, -35), Vector3(50, 50, 35)],
	"head": ["Head", Vector3(-40, -65, -35), Vector3(45, 65, 35)],
	"jaw": ["Jaw", Vector3(0, -8, -5), Vector3(30, 8, 5)],
}
const SIDE_PARTS := {
	"shoulder01": ["shoulder", Vector3(-30, -30, -30), Vector3(30, 30, 30)],
	"upperarm01": ["upper arm", Vector3(-120, -110, -55), Vector3(105, 105, 145)],
	"lowerarm01": ["elbow", Vector3(-150, -95, -20), Vector3(25, 100, 25)],
	"wrist": ["hand", Vector3(-65, -65, -60), Vector3(65, 65, 80)],
	"upperleg01": ["thigh", Vector3(-120, -50, -30), Vector3(60, 55, 65)],
	"lowerleg01": ["knee", Vector3(-8, -12, -8), Vector3(149, 12, 8)],
	"foot": ["ankle and foot", Vector3(-40, -30, -28), Vector3(55, 30, 28)],
	"toe1-1": ["big toe", Vector3(-55, -12, -10), Vector3(45, 12, 10)],
}
const STYLES := ["Classic retro", "Detailed RPG", "High detail", "Realistic proportions", "Illustrated"]
const STYLE_DEFAULTS := [[0.7, 16, 1, 0.0, 2], [1.0, 32, 1, 0.0, 3], [1.35, 64, 1, 0.16, 5], [1.25, 96, 0, 0.22, 7], [1.5, 0, 0, 0.45, 0]]
const OUTFITS := ["training_clothes", "casual_clothes"]
const HAIR := ["none", "crop", "bob", "curls"]
const HELD := ["none", "staff", "lantern", "sword"]
const MAX_KEYS := 24
const MOTIONS := ["Idle", "Walk", "Run", "Jump", "Sit", "Stand up", "Turn", "Crouch", "Attack", "Take damage", "Dance", "Custom"]
const TEMPLATES := {
	"Idle": [[0.0, {}], [0.5, {"spine03": [-4, 0, 0], "head": [2, 0, 0]}]],
	"Walk": [[0.0, {"upperleg01.L": [-27, 0, 0], "upperleg01.R": [25, 0, 0], "lowerleg01.L": [5, 0, 0], "lowerleg01.R": [20, 0, 0], "upperarm01.L": [21, 0, -12], "upperarm01.R": [-23, 0, 12], "spine03": [0, -7, 0]}],
		[0.25, {"upperleg01.L": [-8, 0, 0], "upperleg01.R": [-8, 0, 0], "lowerleg01.R": [57, 0, 0], "lowerarm01.L": [-12, 0, 0]}],
		[0.5, {"upperleg01.R": [-27, 0, 0], "upperleg01.L": [25, 0, 0], "lowerleg01.R": [5, 0, 0], "lowerleg01.L": [20, 0, 0], "upperarm01.R": [21, 0, 12], "upperarm01.L": [-23, 0, -12], "spine03": [0, 7, 0]}],
		[0.75, {"upperleg01.R": [-8, 0, 0], "upperleg01.L": [-8, 0, 0], "lowerleg01.L": [57, 0, 0], "lowerarm01.R": [-12, 0, 0]}]],
	"Run": [[0.0, {"upperleg01.L": [-52, 0, 0], "upperleg01.R": [38, 0, 0], "lowerleg01.R": [80, 0, 0], "upperarm01.R": [-58, 0, 14], "upperarm01.L": [40, 0, -14], "lowerarm01.L": [-48, 0, 0], "lowerarm01.R": [-48, 0, 0], "spine01": [11, 0, 0]}],
		[0.5, {"upperleg01.R": [-52, 0, 0], "upperleg01.L": [38, 0, 0], "lowerleg01.L": [80, 0, 0], "upperarm01.L": [-58, 0, -14], "upperarm01.R": [40, 0, 14], "lowerarm01.L": [-48, 0, 0], "lowerarm01.R": [-48, 0, 0], "spine01": [11, 0, 0]}]],
	"Jump": [[0.0, {}], [0.24, {"upperleg01.L": [-50, 0, 0], "upperleg01.R": [-50, 0, 0], "lowerleg01.L": [90, 0, 0], "lowerleg01.R": [90, 0, 0]}],
		[0.55, {"upperleg01.L": [-42, 0, 0], "upperleg01.R": [-19, 0, 0], "lowerleg01.L": [30, 0, 0], "lowerleg01.R": [42, 0, 0], "upperarm01.L": [-52, 0, 80], "upperarm01.R": [-52, 0, -80]}], [1.0, {}]],
	"Sit": [[0.0, {}], [1.0, {"upperleg01.L": [-85, 0, 8], "upperleg01.R": [-85, 0, -8], "lowerleg01.L": [92, 0, 0], "lowerleg01.R": [92, 0, 0], "upperarm01.L": [-29, 0, -9], "upperarm01.R": [-29, 0, 9]}]],
	"Turn": [[0.0, {}], [0.35, {"root": [0, 35, 0], "head": [0, 22, 0]}], [1.0, {"root": [0, 90, 0]}]],
	"Crouch": [[0.0, {}], [1.0, {"upperleg01.L": [-58, 0, 7], "upperleg01.R": [-58, 0, -7], "lowerleg01.L": [105, 0, 0], "lowerleg01.R": [105, 0, 0], "spine01": [28, 0, 0]}]],
	"Attack": [[0.0, {"spine03": [0, -18, 0], "upperarm01.R": [25, -25, -60], "lowerarm01.R": [-65, 15, 0]}], [0.45, {"root": [6, 18, 0], "upperarm01.R": [-80, 12, -18], "lowerarm01.R": [-14, 0, 0]}], [1.0, {}]],
	"Take damage": [[0.0, {}], [0.24, {"spine03": [-28, 13, 13], "head": [-30, 0, 0], "upperarm01.L": [-20, 0, 32], "upperarm01.R": [-20, 0, -32]}], [1.0, {}]],
	"Dance": [[0.0, {"upperarm01.L": [-20, 0, 82], "upperarm01.R": [-18, 0, -16], "spine03": [0, 0, -12]}],
		[0.5, {"upperarm01.R": [-20, 0, -82], "upperarm01.L": [-18, 0, 16], "spine03": [0, 0, 12]}]],
	"Custom": [[0.0, {}], [1.0, {}]],
}

var path := ""
var protected_path := ""
var state := defaults()
var _saved := state.duplicate(true)
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []


static func defaults() -> Dictionary:
	return {"kind": "character", "version": VERSION, "asset_revision": 1, "name": "New 3D character", "foundation": 0, "body": {},
		"skin": "bf8972", "eyes": "71563e", "hair_color": "302723", "hair": "crop", "facial_hair": 0,
		"freckles": 0.0, "scar": 0.0, "outfit": "casual_clothes", "shoes": true, "hat": false,
		"helmet": false, "armor": false, "belt": false, "pendant": false, "left_glove": false, "right_glove": false,
		"left_hand": "none", "right_hand": "none", "left_band": false, "right_band": false, "pose": {}, "locks": [],
		"view": {"angle": 18.0, "tilt": 2.0, "zoom": 1.0, "shift_x": 0.0, "shift_y": 0.0, "perspective": false, "guides": true},
		"render": {"width": 128, "height": 256, "style": 1, "detail": 1.0, "size": 0.83, "light": -37.0,
			"energy": 0.78, "shadows": 3, "palette": 0, "colors": 32, "outline": 1, "softness": 0.0,
			"transparent": true, "background": "293449"},
		"movement": {"name": "Walk", "loop": true, "frames": 8, "ms": 110, "directions": 1, "keys": [], "timing": {}},
		"movements": []}


static func parts() -> Dictionary:
	var result := PARTS.duplicate()
	for side in ["L", "R"]:
		var prefix := "Left " if side == "L" else "Right "
		for key in SIDE_PARTS:
			var spec: Array = SIDE_PARTS[key]
			var low: Vector3 = spec[1]
			var high: Vector3 = spec[2]
			if side == "R":
				var other := Vector3(low.x, -high.y, -high.z)
				high = Vector3(high.x, -low.y, -low.z)
				low = other
			result["%s.%s" % [key, side]] = [prefix + spec[0], low, high]
		for finger in 5:
			for joint in 3:
				var label: String = ["thumb", "index finger", "middle finger", "ring finger", "little finger"][finger]
				result["finger%d-%d.%s" % [finger + 1, joint + 1, side]] = [prefix + label + " · joint %d" % (joint + 1),
					Vector3(-40, -36, -95 if side == "L" else -25), Vector3(45, 36, 25 if side == "L" else 95)]
	return result


static func number(value: Variant, fallback: float, low: float, high: float) -> float:
	return clampf(float(value), low, high) if (value is float or value is int) and is_finite(value) else fallback


static func color(value: Variant, fallback: String) -> String:
	if value is String and value.length() == 6 and value.is_valid_hex_number(false):
		return value.to_lower()
	return fallback


static func clean_pose(value: Variant) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	var allowed := parts()
	for key in allowed:
		var angles: Variant = value.get(key)
		if not angles is Array or angles.size() != 3:
			continue
		var low: Vector3 = allowed[key][1]
		var high: Vector3 = allowed[key][2]
		var row := [number(angles[0], 0, low.x, high.x), number(angles[1], 0, low.y, high.y), number(angles[2], 0, low.z, high.z)]
		if row != [0.0, 0.0, 0.0]:
			result[key] = row
	return result


static func clean(value: Dictionary) -> Dictionary:
	var result := defaults()
	result.name = Details.label(value.get("name"), 100)
	if result.name.is_empty():
		result.name = "New 3D character"
	result.foundation = int(number(value.get("foundation"), 0, 0, 1))
	var body: Variant = value.get("body")
	if body is Dictionary:
		for key in BODY:
			var amount := number(body.get(key), 0, -1, 1)
			if not is_zero_approx(amount):
				result.body[key] = amount
	for key in ["skin", "eyes", "hair_color"]:
		result[key] = color(value.get(key), result[key])
	for pair in [["hair", HAIR], ["outfit", OUTFITS], ["left_hand", HELD], ["right_hand", HELD]]:
		if value.get(pair[0]) in pair[1]:
			result[pair[0]] = value[pair[0]]
	for key in ["shoes", "hat", "helmet", "armor", "belt", "pendant", "left_band", "right_band", "left_glove", "right_glove"]:
		if value.get(key) is bool:
			result[key] = value[key]
	for key in ["freckles", "scar", "facial_hair"]:
		result[key] = number(value.get(key), 0, 0, 1)
	if value.get("locks") is Array:
		for key in BODY:
			if key in value.locks:
				result.locks.append(key)
	result.pose = clean_pose(value.get("pose"))
	var view: Variant = value.get("view")
	if view is Dictionary:
		for spec in [["angle", -180, 180], ["tilt", -55, 65], ["zoom", 0.55, 2.6], ["shift_x", -1.0, 1.0], ["shift_y", -1.0, 1.0]]:
			result.view[spec[0]] = number(view.get(spec[0]), result.view[spec[0]], spec[1], spec[2])
		for key in ["perspective", "guides"]:
			if view.get(key) is bool:
				result.view[key] = view[key]
	var render: Variant = value.get("render")
	if render is Dictionary:
		for spec in [["width", 1, 4096], ["height", 1, 4096], ["style", 0, 4], ["colors", 0, 128],
				["palette", 0, 3], ["outline", 0, 3], ["shadows", 0, 9]]:
			result.render[spec[0]] = int(number(render.get(spec[0]), result.render[spec[0]], spec[1], spec[2]))
		for spec in [["detail", 0.5, 2.0], ["size", 0.15, 1.1], ["light", -180, 180], ["energy", 0.0, 2.0], ["softness", 0.0, 1.0]]:
			result.render[spec[0]] = number(render.get(spec[0]), result.render[spec[0]], spec[1], spec[2])
		result.render.background = color(render.get("background"), result.render.background)
		if render.get("transparent") is bool:
			result.render.transparent = render.transparent
	result.movement = clean_movement(value.get("movement"))
	if value.get("movements") is Array:
		var names := {}
		for movement in value.movements.slice(0, 18):
			if movement is Dictionary:
				var spec := clean_movement(movement)
				var label: String = spec.name.to_lower()
				if not names.has(label):
					names[label] = true
					result.movements.append(spec)
	return result


static func clean_movement(movement: Variant) -> Dictionary:
	var spec: Dictionary = defaults().movement
	if not movement is Dictionary:
		return spec
	spec.name = Details.label(movement.get("name"), 100)
	if spec.name.is_empty():
		spec.name = "Custom"
	spec.frames = int(number(movement.get("frames"), 8, 2, 120))
	spec.ms = int(number(movement.get("ms"), 110, 20, 5000))
	if movement.get("directions") in [1, 4, 8]:
		spec.directions = int(movement.directions)
	if movement.get("loop") is bool:
		spec.loop = movement.loop
	spec.keys = clean_keys(movement.get("keys"))
	if movement.get("timing") is Dictionary:
		for frame in spec.frames:
			var duration := int(number(movement.timing.get(str(frame)), 0, 0, 5000))
			if duration >= 20:
				spec.timing[str(frame)] = duration
	return spec


static func clean_keys(value: Variant) -> Array:
	var result: Array = []
	if not value is Array:
		return result
	var times := {}
	for row in value.slice(0, MAX_KEYS):
		if row is Array and row.size() == 2 and row[1] is Dictionary:
			var moment := snappedf(number(row[0], 0, 0, 1), 0.001)
			if not times.has(moment):
				result.append([moment, clean_pose(row[1])])
				times[moment] = true
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return result


static func starter(name: String) -> Array:
	if name == "Stand up":
		return [[0.0, TEMPLATES.Sit[1][1].duplicate(true)], [1.0, {}]]
	return TEMPLATES.get(name, TEMPLATES.Custom).duplicate(true)


static func pose_at(keys: Array, moment: float, looping: bool) -> Dictionary:
	if keys.is_empty():
		return {}
	var first: Array = keys[0]
	var last: Array = keys[-1]
	var before: Array = [float(last[0]) - 1.0, last[1]] if looping else first
	var after: Array = [float(first[0]) + 1.0, first[1]] if looping else last
	for key in keys:
		if key[0] <= moment:
			before = key
		else:
			after = key
			break
	if is_equal_approx(before[0], after[0]):
		return before[1].duplicate(true)
	var blend := clampf(inverse_lerp(before[0], after[0], moment), 0, 1)
	var result := {}
	var joined: Dictionary = before[1].duplicate()
	joined.merge(after[1])
	for key in joined:
		var a: Array = before[1].get(key, [0, 0, 0])
		var b: Array = after[1].get(key, [0, 0, 0])
		result[key] = [lerpf(a[0], b[0], blend), lerpf(a[1], b[1], blend), lerpf(a[2], b[2], blend)]
	return result


static func mirror(pose: Dictionary) -> Dictionary:
	var result := {}
	for key: String in pose:
		var side := key.get_extension()
		var match_key := key.get_basename() + (".R" if side == "L" else ".L") if side in ["L", "R"] else key
		result[match_key] = [pose[key][0], -pose[key][1], -pose[key][2]]
	return clean_pose(result)


func title() -> String:
	return state.name


func dirty() -> bool:
	return state != _saved


func change(next: Dictionary) -> bool:
	next = clean(next)
	if next == state:
		return false
	_undo.append(state)
	if _undo.size() > 64:
		_undo.pop_front()
	state = next
	_redo.clear()
	return true


func undo() -> bool:
	if _undo.is_empty():
		return false
	_redo.append(state)
	state = _undo.pop_back()
	return true


func redo() -> bool:
	if _redo.is_empty():
		return false
	_undo.append(state)
	state = _redo.pop_back()
	return true


func copy():
	var result = new()
	result.state = state.duplicate(true)
	result._saved = result.state.duplicate(true)
	return result


func save(file_path: String) -> Error:
	var contents := JSON.stringify(state).to_utf8_buffer()
	if contents.size() > MAX_FILE:
		return ERR_OUT_OF_MEMORY
	var result := Artwork.write_local(file_path, contents)
	if result == OK:
		path = file_path
		_saved = state.duplicate(true)
	return result


static func write_pose(path_value: String, name: String, category: String, pose: Dictionary) -> Error:
	return Artwork.write_local(path_value, JSON.stringify({"kind": "pose", "version": VERSION, "asset_revision": 1,
		"name": Details.label(name, 100), "category": Details.label(category), "pose": clean_pose(pose)}).to_utf8_buffer())


static func read(path_value: String, kind: String) -> Dictionary:
	var stored := Artwork.read_local(path_value, MAX_FILE)
	if not stored.has("bytes"):
		return {"error": "The file could not be read. Check that it is available and try an earlier copy if needed."}
	var parsed: Variant = JSON.parse_string(stored.bytes.get_string_from_utf8())
	if not parsed is Dictionary or parsed.get("kind") != kind or parsed.get("version") != VERSION or parsed.get("asset_revision") != 1:
		return {"error": "This file uses an unsupported or damaged character or pose format."}
	if kind == "pose":
		if not parsed.get("pose") is Dictionary:
			return {"error": "The file does not contain an editable pose."}
		return {"pose": clean_pose(parsed.pose), "name": Details.label(parsed.get("name"), 100), "category": Details.label(parsed.get("category"))}
	var result = new()
	result.state = clean(parsed)
	result._saved = result.state.duplicate(true)
	result.path = path_value
	return {"project": result}
