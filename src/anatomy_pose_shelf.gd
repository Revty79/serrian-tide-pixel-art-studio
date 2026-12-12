extends RefCounted

const Project = preload("res://src/anatomy_project.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const STARTERS := {
	"Standing": ["Everyday", {}],
	"Seated": ["Sitting", Project.TEMPLATES.Sit[1][1]],
	"Walking stride": ["Walking", Project.TEMPLATES.Walk[0][1]],
	"Running stride": ["Running", Project.TEMPLATES.Run[0][1]],
	"In the air": ["Jumping", Project.TEMPLATES.Jump[2][1]],
	"Low crouch": ["Crouching", Project.TEMPLATES.Crouch[1][1]],
	"Ready stance": ["Combat", Project.TEMPLATES.Attack[0][1]],
	"Side step": ["Dancing", Project.TEMPLATES.Dance[0][1]],
	"Half kneel": ["Kneeling", {"upperleg01.L": [-69, 0, 6], "upperleg01.R": [-14, 0, 0], "lowerleg01.L": [70, 0, 0], "lowerleg01.R": [101, 0, 0], "foot.R": [-34, 0, 0]}],
	"Reach to a shelf": ["Working", {"upperarm01.R": [-68, 0, -55], "lowerarm01.R": [-34, 0, 0], "spine03": [-7, 7, 0]}],
	"Overhead stretch": ["Exercise", {"upperarm01.L": [-20, 0, 126], "upperarm01.R": [-20, 0, -126], "head": [-9, 0, 0]}],
	"Wave hello": ["Expressive gestures", {"upperarm01.L": [-35, 0, 47], "lowerarm01.L": [-84, 0, 17], "head": [0, 14, -8]}],
	"Weight on one leg": ["Figure drawing", {"root": [0, 0, -6], "upperleg01.L": [-12, 0, 10], "spine01": [0, 0, 9], "head": [0, 22, -8]}],
}

var home := ""


func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for label in STARTERS:
		rows.append({"name": label, "category": STARTERS[label][0], "pose": Project.clean_pose(STARTERS[label][1]), "mode": 0, "path": "", "favorite": false, "collection": "Starter poses"})
	var directory := DirAccess.open(home)
	if directory:
		for name in directory.get_files():
			if name.get_extension() == Project.POSE_EXTENSION:
				var record := read(home.path_join(name))
				if not record.has("error"):
					rows.append(record)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.favorite if a.favorite != b.favorite else a.name.naturalnocasecmp_to(b.name) < 0)
	return rows


static func read(path: String) -> Dictionary:
	var content := Artwork.read_local(path, Project.MAX_FILE)
	var parsed: Variant = JSON.parse_string(content.bytes.get_string_from_utf8()) if content.has("bytes") else null
	if parsed is Dictionary and parsed.get("kind") == "flat_pose" and parsed.get("version") == 1:
		if not parsed.get("pose") is Dictionary or parsed.pose.size() > 72:
			return {"error": "This movable drawing pose could not be read."}
		var pose := {}
		for key in parsed.pose:
			if key.length() <= 80:
				pose[key] = Project.number(parsed.pose[key], 0, -180, 180)
		return _metadata(parsed, pose, path, 1)
	var result := Project.read(path, "pose")
	return result if result.has("error") else _metadata(parsed, result.pose, path, 0)


static func _metadata(parsed: Dictionary, pose: Dictionary, path: String, mode: int) -> Dictionary:
	return {"name": Details.label(parsed.get("name"), 100), "category": Details.label(parsed.get("category")),
		"collection": Details.label(parsed.get("collection")), "favorite": parsed.get("favorite") == true, "pose": pose, "mode": mode,
		"path": path, "view": "Side" if parsed.get("view") == "Side" else "Front", "rig_signature": Details.label(parsed.get("rig_signature"), 80)}


func write(record: Dictionary, path := "") -> String:
	if path.is_empty():
		if DirAccess.make_dir_recursive_absolute(home) != OK:
			return "The pose folder could not be created. Check that your artwork folder is writable."
		path = home.path_join(Details.new_id() + "." + Project.POSE_EXTENSION)
	var output := {"kind": "pose" if record.mode == 0 else "flat_pose", "version": 1, "asset_revision": 1,
		"name": record.name, "category": record.category, "collection": record.get("collection", ""), "favorite": record.get("favorite", false),
		"pose": record.pose, "view": record.get("view", "Front"), "rig_signature": record.get("rig_signature", "")}
	var error := Artwork.write_local(path, JSON.stringify(output).to_utf8_buffer())
	return "" if error == OK else "The pose could not be saved. Check that the folder is writable."
