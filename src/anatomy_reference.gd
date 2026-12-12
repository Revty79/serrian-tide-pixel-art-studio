extends Node

const Artwork = preload("res://src/artwork.gd")
const Project = preload("res://src/anatomy_project.gd")
const Model = preload("res://src/anatomy_model.gd")
const MODEL_SHA256 := "59929e1d1ee95287735ddd833b19cf4ac46d29bc7afddbbf6753c459690d574a"
const LINKS := [
	["upperarm01.L", "lowerarm01.L", 11, 13], ["lowerarm01.L", "wrist.L", 13, 15], ["wrist.L", "finger3-1.L", 15, 19],
	["upperarm01.R", "lowerarm01.R", 12, 14], ["lowerarm01.R", "wrist.R", 14, 16], ["wrist.R", "finger3-1.R", 16, 20],
	["upperleg01.L", "lowerleg01.L", 23, 25], ["lowerleg01.L", "foot.L", 25, 27], ["foot.L", "toe1-1.L", 27, 31],
	["upperleg01.R", "lowerleg01.R", 24, 26], ["lowerleg01.R", "foot.R", 26, 28], ["foot.R", "toe1-1.R", 28, 32],
]
const OVERLAY := [[11, 12], [11, 23], [12, 24], [23, 24], [11, 13], [13, 15], [12, 14], [14, 16],
	[23, 25], [25, 27], [24, 26], [26, 28], [27, 31], [28, 32], [15, 19], [16, 20], [0, 11], [0, 12]]
const CUTOFF := 0.6

var folder := ""
var work_home := ""
var _pid := -1
var _input := ""
var _output := ""
var _cancel := false


func configure(home: String) -> void:
	work_home = home
	folder = OS.get_executable_path().get_base_dir().path_join("Pose recognition")
	var args := OS.get_cmdline_user_args()
	var index := args.find("--pose-runtime")
	if index >= 0 and index + 1 < args.size() and args.has("--testing-profile"):
		folder = args[index + 1]


func available() -> bool:
	return OS.get_name() == "Windows" and FileAccess.file_exists(folder.path_join("pythonw.exe")) and FileAccess.file_exists(folder.path_join("pose_reference.py")) and FileAccess.file_exists(folder.path_join("pose_landmarker_lite.task"))


func estimate(image: Image) -> Dictionary:
	if _pid > 0:
		return {"error": "A reference is already being checked."}
	if not available():
		return {"error": "The optional local pose reader is missing. Extract the full portable package, or mark the joints by hand."}
	var weight := folder.path_join("pose_landmarker_lite.task")
	if FileAccess.get_sha256(weight) != MODEL_SHA256:
		return {"error": "The pose reader model could not be verified. Re-extract the portable package or mark the joints by hand."}
	if DirAccess.make_dir_recursive_absolute(work_home) != OK:
		return {"error": "The studio could not prepare a private working copy. Check that your artwork folder is writable."}
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	_input = work_home.path_join(id + ".png")
	_output = work_home.path_join(id + ".json")
	var picture := image.duplicate()
	var max_side := maxi(image.get_width(), image.get_height())
	if max_side > 1180:
		var resize := Vector2i((Vector2(image.get_size()) * 1180.0 / max_side).round()).max(Vector2i.ONE)
		picture.resize(resize.x, resize.y, Image.INTERPOLATE_LANCZOS)
	if picture.save_png(_input) != OK:
		_clean()
		return {"error": "The reference picture could not be prepared. Try a smaller PNG or JPEG."}
	_cancel = false
	_pid = OS.create_process(folder.path_join("pythonw.exe"), PackedStringArray(["-B", folder.path_join("pose_reference.py"), _input, _output]), false)
	var deadline := Time.get_ticks_msec() + 28000
	while _pid > 0 and OS.is_process_running(_pid) and Time.get_ticks_msec() < deadline and not _cancel:
		await get_tree().create_timer(0.075).timeout
	var encoded := Artwork.read_local(_output, 12 * 1024)
	_clean()
	if _cancel:
		return {"cancelled": true}
	var parsed: Variant = JSON.parse_string(encoded.bytes.get_string_from_utf8()) if encoded.has("bytes") else null
	if parsed is Dictionary:
		match parsed.get("status"):
			"multiple":
				return {"error": "More than one person was found. Choose a picture with one clear subject, or mark the joints yourself."}
			"none":
				return {"error": "A person could not be found clearly. Try a full-body picture with good light, or mark the visible joints yourself."}
			"detected":
				var marks := clean_marks(parsed.get("marks"))
				if marks.size() == 33:
					return {"marks": marks}
	return {"error": "The local pose reader could not finish. Try another picture or mark the visible joints yourself."}


func cancel() -> void:
	_cancel = true
	_clean()


func _clean() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	for file in [_input, _output, _output.get_basename() + ".tmp" if not _output.is_empty() else ""]:
		if not file.is_empty() and FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	_input = ""
	_output = ""


func _exit_tree() -> void:
	cancel()


static func clean_marks(value: Variant) -> Array:
	var marks := []
	if not value is Array or value.size() != 33:
		return marks
	for row in value:
		if not row is Array or row.size() != 6:
			return []
		var clean: Array = []
		for i in 6:
			if not (row[i] is float or row[i] is int) or not is_finite(row[i]):
				return []
			clean.append(clampf(row[i], 0, 1) if i == 5 else clampf(row[i], -4, 4))
		marks.append(clean)
	return marks


static func trusted(marks: Array, index: int) -> bool:
	return marks[index][5] >= CUTOFF and marks[index][0] >= 0 and marks[index][0] <= 1 and marks[index][1] >= 0 and marks[index][1] <= 1


static func _point(row: Array) -> Vector3:
	return Vector3(row[2], -float(row[3]), -float(row[4]))


static func retarget(marks: Array, model: Model, current: Dictionary) -> Dictionary:
	var pose := current.duplicate(true)
	var skipped := PackedStringArray()
	var allowed := Project.parts()
	if marks.size() != 33 or model.bone_indices.is_empty():
		return {"pose": pose, "skipped": ["The character needs a visible reference posture."]}
	if trusted(marks, 11) and trusted(marks, 12) and trusted(marks, 23) and trusted(marks, 24):
		var shoulders := (_point(marks[11]) + _point(marks[12])) * 0.5
		var hips := (_point(marks[23]) + _point(marks[24])) * 0.5
		var up := (shoulders - hips).normalized()
		var right := (_point(marks[11]) - _point(marks[12])).normalized()
		var front := right.cross(up).normalized()
		if up.length_squared() > 0.8 and front.length_squared() > 0.8:
			var orientation := Basis(up.cross(front).normalized(), up, front).get_euler() * (180.0 / PI)
			pose.root = [orientation.x, orientation.y, orientation.z]
	else:
		skipped.append("hips and torso")
	for item in LINKS:
		var name: String = item[0]
		if not trusted(marks, item[2]) or not trusted(marks, item[3]):
			skipped.append(allowed[name][0])
			continue
		var direction := _point(marks[item[3]]) - _point(marks[item[2]])
		if direction.length_squared() < 0.0001:
			skipped.append(allowed[name][0])
			continue
		model.apply_pose(Project.clean_pose(pose))
		var bone: int = model.bone_indices[name]
		var end: int = model.bone_indices[item[1]]
		var parent := model.rig.get_bone_parent(bone)
		var target := model.rig.get_bone_global_pose(parent).basis.inverse() * direction.normalized()
		var neutral := (model.rest_heads[end] - model.rest_heads[bone]).normalized()
		if neutral.length_squared() > 0.8 and target.length_squared() > 0.8:
			var twist := Basis(Quaternion(neutral, target)).get_euler() * (180.0 / PI)
			pose[name] = [twist.x, twist.y, twist.z]
	model.apply_pose(current)
	return {"pose": Project.clean_pose(pose), "skipped": Array(skipped)}


static func flat_angles(marks: Array, rig, aspect: float) -> Dictionary:
	var pose: Dictionary = rig.state.pose.duplicate()
	var skipped := []
	for item in LINKS:
		var first := int(item[2])
		var last := int(item[3])
		for joint in rig.state.joints:
			if joint.link != item[0] or joint.locked:
				continue
			if not trusted(marks, first) or not trusted(marks, last):
				skipped.append(joint.label)
				continue
			var end: Dictionary = {}
			for child in rig.state.joints:
				if child.parent == joint.id:
					end = child
					break
			if not end.is_empty():
				var neutral := Vector2(end.point[0] - joint.point[0], end.point[1] - joint.point[1])
				var target := Vector2((marks[last][0] - marks[first][0]) * aspect, marks[last][1] - marks[first][1])
				var parents: Dictionary = rig.world(pose)
				var transform_at: Transform2D = parents.get(joint.parent, Transform2D.IDENTITY)
				var turn := rad_to_deg(transform_at.basis_xform(neutral).angle_to(target))
				pose[joint.id] = clampf(turn, joint.min, joint.max)
	return {"pose": pose, "skipped": skipped}
