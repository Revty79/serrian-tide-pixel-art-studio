extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Files = preload("res://src/library_files.gd")
const MAX_ITEMS := 10000
const MAX_INDEX := 32 * 1024 * 1024
const MAX_PROJECTS := 128
const MAX_COLLECTIONS := 512
const MAX_REVISIONS := 16
const HISTORY_LIMIT := 2 * 1024 * 1024 * 1024
const DATE_MAX := 4102444800
const SETTINGS := ["palette", "viewpoint", "lighting", "character_size", "tile_size", "scale", "directions", "timing", "transparency", "naming", "notes"]
const PROFILE_STARTERS := {
	"game": "General game artwork", "godot": "Godot", "phaser": "Phaser", "website": "Website", "atlas": "Atlas-ready package",
}

var directory: String
var items: Dictionary = {}
var projects: Array = []
var collections: Array = []
var profiles: Array = []
var issue := ""
var healthy := true
var _paths: Dictionary = {}
var _search: Dictionary = {}


func _init(folder: String) -> void:
	directory = ProjectSettings.globalize_path(folder)
	_load()


func _load() -> void:
	var path := directory.path_join("artwork.json")
	if not FileAccess.file_exists(path):
		return
	var bytes := Artwork.read_local(path, MAX_INDEX)
	var data: Variant = JSON.parse_string(bytes.bytes.get_string_from_utf8()) if bytes.has("bytes") else null
	if not data is Dictionary or data.get("version") != 1 or not data.get("items") is Dictionary or data.items.size() > MAX_ITEMS or not data.get("projects") is Array or not data.get("collections") is Array or not data.get("profiles") is Array:
		healthy = false
		issue = "The local artwork index could not be read. Restore to a separate library or recover an earlier copy."
		return
	items = data.items
	projects = data.projects
	collections = data.collections
	profiles = data.profiles
	_index()


func snapshot() -> Dictionary:
	return {"version": 1, "items": items.duplicate(true), "projects": projects.duplicate(true), "collections": collections.duplicate(true), "profiles": profiles.duplicate(true)}


func _restore(data: Dictionary) -> void:
	items = data.items
	projects = data.projects
	collections = data.collections
	profiles = data.profiles
	_index()


func _index() -> void:
	_paths.clear()
	_search.clear()
	for id in items:
		var item: Dictionary = items[id]
		if item.get("path") is String:
			_paths[Files.key(item.path)] = id
		_index_item(item)


func _index_item(item: Dictionary) -> void:
	var terms := PackedStringArray()
	for key in ["name", "description", "category", "type", "source", "use"]:
		terms.append(str(item.get(key, "")))
	terms.append_array(PackedStringArray(item.get("tags", [])))
	terms.append_array(PackedStringArray(item.get("directions", [])))
	_search[item.id] = " ".join(terms).to_lower()


func persist(before: Dictionary = {}) -> bool:
	if not healthy:
		if not before.is_empty():
			_restore(before)
		return false
	var data := {"version": 1, "items": items, "projects": projects, "collections": collections, "profiles": profiles}
	var bytes := JSON.stringify(data).to_utf8_buffer()
	if bytes.size() > MAX_INDEX or items.size() > MAX_ITEMS or DirAccess.make_dir_recursive_absolute(directory) != OK or Artwork.write_local(directory.path_join("artwork.json"), bytes) != OK:
		if not before.is_empty():
			_restore(before)
		issue = "Could not save the artwork index. Check the available space and use a writable library folder."
		return false
	issue = ""
	return true


func identified(path: String) -> String:
	return _paths.get(Files.key(path), "")


func reset_index() -> String:
	if not healthy:
		issue = "The index could not be read. Restore its backup before resetting it."
		return ""
	var before := snapshot()
	var archive := directory.path_join("artwork-before-reset-" + Details.new_id().left(10) + ".json")
	if DirAccess.make_dir_recursive_absolute(directory) != OK or Artwork.write_local(archive, JSON.stringify(before).to_utf8_buffer()) != OK:
		issue = "A backup of the index could not be saved. Check the folder and try again."
		return ""
	items = {}
	projects = []
	collections = []
	_index()
	return archive if persist(before) else ""


func forget_missing(ids: Array) -> bool:
	var before := snapshot()
	var removed := []
	for id in ids:
		if items.has(id) and not FileAccess.file_exists(str(items[id].get("path", ""))):
			items.erase(id)
			removed.append(id)
	if removed.is_empty():
		issue = "Only missing artwork links can be removed this way."
		return false
	for group in projects + collections:
		for id in removed:
			group.items.erase(id)
			if group.get("cover") == id:
				group.cover = ""
			for list in ["recent", "style_refs"]:
				if group.get(list) is Array:
					group[list].erase(id)
	_index()
	return persist(before)


static func now() -> int:
	return int(Time.get_unix_time_from_system())


func register(path: String, options := {}, write := true) -> String:
	var data := Files.describe(path)
	if data.is_empty():
		issue = "Choose a supported, readable artwork file."
		return ""
	var before := snapshot() if write else {}
	var existing := identified(path)
	if existing.is_empty() and items.size() >= MAX_ITEMS:
		issue = "This library holds up to %d artwork entries. Create another library or transfer a project to make room." % MAX_ITEMS
		return ""
	var id := Details.new_id() if existing.is_empty() else existing
	var old: Dictionary = items.get(id, {})
	var row := data.duplicate()
	row.merge(old, true)
	# Refresh real artwork properties when a drawing is saved again.
	for field in ["size", "type", "identity", "points", "layers", "frames", "movements", "revision", "modified", "origin", "companions", "relationship_count", "tiles", "sections"]:
		if data.has(field):
			row[field] = data[field]
	row.merge(clean_details(options), true)
	row.path = ProjectSettings.globalize_path(path)
	row.id = id
	row.added = old.get("added", now())
	row.recent = old.get("recent", 0)
	row.favorite = old.get("favorite", false)
	row.archived = old.get("archived", false)
	row.revisions = old.get("revisions", [])
	row.exports = old.get("exports", [])
	items[id] = row
	_paths[Files.key(path)] = id
	_index_item(row)
	if write and not persist(before):
		return ""
	return id


func register_many(paths: Array, options := {}) -> Dictionary:
	var before := snapshot()
	var ids: Array[String] = []
	var skipped := 0
	for path in paths:
		var id := register(path, options, false)
		if id.is_empty():
			skipped += 1
		elif id not in ids:
			ids.append(id)
	if ids.is_empty():
		return {"ids": ids, "skipped": skipped}
	if not persist(before):
		return {"error": issue}
	return {"ids": ids, "skipped": skipped}


static func clean_details(input: Dictionary) -> Dictionary:
	var result := {}
	for field in ["name", "description", "category", "use", "source", "viewpoint"]:
		if input.has(field):
			var value := Details.label(input[field], 500 if field == "description" else 100)
			if field != "name" or not value.is_empty():
				result[field] = value
	if input.has("tags"):
		result.tags = Details.labels(input.tags)
	return result


func edit(id: String, values: Dictionary) -> bool:
	if not items.has(id):
		return false
	var before := snapshot()
	var row: Dictionary = items[id]
	row.merge(clean_details(values), true)
	for field in ["favorite", "archived"]:
		if values.has(field):
			row[field] = values[field] == true
	row.touched = now()
	_index_item(row)
	return persist(before)


func opened(id: String, project_id := "") -> bool:
	if not items.has(id):
		return false
	var before := snapshot()
	items[id].recent = now()
	var project := group(project_id, true)
	if not project.is_empty() and id in project_items(project_id):
		project.recent.erase(id)
		project.recent.push_front(id)
		project.recent.resize(mini(20, project.recent.size()))
	return persist(before)


func search(options: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var words := str(options.get("words", "")).strip_edges().to_lower().split(" ", false)
	var project_id: String = options.get("project", "")
	var collection_id: String = options.get("collection", "")
	var selected: Variant = null
	if not collection_id.is_empty():
		selected = _membership(collection_items(collection_id))
	elif not project_id.is_empty():
		selected = _membership(project_items(project_id))
	var order: String = options.get("sort", "name")
	var min_side: int = options.get("min_side", 0)
	var max_side: int = options.get("max_side", 4096)
	var tag := str(options.get("tag", "")).to_lower()
	for id in items if selected == null else selected:
		var row: Dictionary = items.get(id, {})
		if row.is_empty() or row.get("archived", false) != options.get("archived", false):
			continue
		if options.get("favorite", false) and not row.favorite or options.get("recent", false) and row.recent == 0:
			continue
		if not _matches(row, options, tag, min_side, max_side):
			continue
		var content: String = _search[id]
		var match_all := true
		for term in words:
			if not content.contains(term):
				match_all = false
				break
		if match_all:
			result.append(row)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if order in ["recent", "modified", "added"] and int(a.get(order, 0)) != int(b.get(order, 0)):
			return int(a.get(order, 0)) > int(b.get(order, 0))
		if order == "pixels":
			var one := Details.pair(a.size)
			var two := Details.pair(b.size)
			if one.x * one.y != two.x * two.y:
				return one.x * one.y > two.x * two.y
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0
	)
	return result


func _matches(row: Dictionary, options: Dictionary, tag: String, min_side: int, max_side: int) -> bool:
	if options.get("pieces", false) and not Files.is_reusable(row):
		return false
	for field in ["type", "category", "source", "use"]:
		var desired := str(options.get(field, ""))
		if not desired.is_empty() and desired.nocasecmp_to(str(row.get(field, ""))) != 0:
			return false
	var direction := str(options.get("direction", "")).to_lower()
	if not direction.is_empty() and direction not in "\n".join(PackedStringArray(Array(row.get("directions", [])) + [row.get("viewpoint", "")])).to_lower().split("\n"):
		return false
	if not tag.is_empty() and not Array(row.get("tags", [])).any(func(label: String) -> bool: return label.to_lower() == tag):
		return false
	var size := Details.pair(row.size)
	var largest := maxi(size.x, size.y)
	if largest < min_side or largest > max_side:
		return false
	for pair in [["added_after", "added"], ["modified_after", "modified"]]:
		if int(row.get(pair[1], 0)) < int(options.get(pair[0], 0)):
			return false
	return true


static func _membership(ids: Array) -> Dictionary:
	var result := {}
	for id in ids:
		result[id] = true
	return result


func group(id: String, is_project: bool) -> Dictionary:
	for node in projects if is_project else collections:
		if node.id == id:
			return node
	return {}


func project_items(id: String) -> Array:
	var project := group(id, true)
	if project.is_empty():
		return []
	var ids: Dictionary = _membership(project.items)
	for related in project.get("style_refs", []) + [project.get("cover", "")]:
		if items.has(related):
			ids[related] = true
	for collection in collections:
		if collection.project == id:
			ids.merge(_membership(collection.items))
	return ids.keys()


func collection_items(id: String) -> Array:
	var picked := group(id, false)
	if picked.is_empty():
		return []
	var ids: Dictionary = _membership(picked.items)
	for node in collections:
		if node.project != picked.project:
			continue
		var parent: String = node.parent
		var limit := collections.size()
		while not parent.is_empty() and limit > 0:
			if parent == id:
				ids.merge(_membership(node.items))
				break
			parent = group(parent, false).get("parent", "")
			limit -= 1
	return ids.keys()


static func clean_standards(values: Dictionary) -> Dictionary:
	var result := {}
	for key in SETTINGS:
		var value := Details.label(values.get(key), 400)
		if not value.is_empty():
			result[key] = value
	return result


func make_project(name: String, description := "", settings := {}, cover := "", profile := "") -> String:
	if projects.size() >= MAX_PROJECTS or name.strip_edges().is_empty():
		issue = "Give the project a name. This library holds up to %d projects." % MAX_PROJECTS
		return ""
	var before := snapshot()
	var id := Details.new_id()
	projects.append({"id": id, "name": name.left(100), "description": description.left(500), "settings": clean_standards(settings),
		"cover": cover if items.has(cover) else "", "profile": profile, "items": [], "recent": [], "style_refs": []})
	return id if persist(before) else ""


func update_project(id: String, changes: Dictionary) -> bool:
	var picked := group(id, true)
	if picked.is_empty() or str(changes.get("name", picked.name)).strip_edges().is_empty():
		issue = "Give the project a name."
		return false
	var checklists: Array[Dictionary] = []
	if changes.get("checklists") is Array:
		checklists = Artwork.Checklists.clean(changes.checklists)
		if JSON.stringify(checklists).to_utf8_buffer().size() > 20000:
			issue = "Shorten notes or use fewer tasks in this project's checklists."
			return false
	var before := snapshot()
	for field in ["name", "description", "profile"]:
		if changes.get(field) is String:
			picked[field] = Details.label(changes[field], 500 if field == "description" else 100)
	if changes.has("cover"):
		picked.cover = changes.cover if items.has(changes.cover) else ""
	if changes.get("settings") is Dictionary:
		picked.settings = clean_standards(changes.settings)
	if changes.get("style_refs") is Array:
		picked.style_refs = changes.style_refs.filter(func(id: Variant) -> bool: return items.has(id)).slice(0, 12)
	if changes.get("checklists") is Array:
		picked.checklists = checklists
	return persist(before)


func make_collection(name: String, project := "", parent := "", description := "", copy_ids: Array = []) -> String:
	var owner := group(parent, false)
	if collections.size() >= MAX_COLLECTIONS or name.strip_edges().is_empty() or (not project.is_empty() and group(project, true).is_empty()) or (not parent.is_empty() and (owner.is_empty() or owner.project != project)):
		issue = "Choose a name and an existing location for this collection."
		return ""
	var before := snapshot()
	var id := Details.new_id()
	collections.append({"id": id, "name": name.left(100), "description": description.left(500), "project": project, "parent": parent,
		"items": copy_ids.filter(func(item: Variant) -> bool: return items.has(item))})
	return id if persist(before) else ""


func rename_collection(id: String, name: String, description: String) -> bool:
	var picked := group(id, false)
	if picked.is_empty() or name.strip_edges().is_empty():
		issue = "Give the collection a name."
		return false
	var before := snapshot()
	picked.name = name.strip_edges().left(100)
	picked.description = description.left(500)
	return persist(before)


func move_collection(id: String, direction: int) -> bool:
	var picked := group(id, false)
	var index := collections.find(picked)
	if index < 0 or direction not in [-1, 1]:
		return false
	var target := index + direction
	while target >= 0 and target < collections.size():
		if collections[target].parent == picked.parent and collections[target].project == picked.project:
			var before := snapshot()
			collections.remove_at(index)
			collections.insert(target, picked)
			return persist(before)
		target += direction
	return false


func arrange(id: String, is_project: bool, chosen: Array, keep: bool) -> bool:
	var picked := group(id, is_project)
	if picked.is_empty():
		issue = "Choose a project or collection first."
		return false
	var before := snapshot()
	for entry in chosen:
		if not items.has(entry):
			continue
		if keep:
			if entry not in picked.items:
				picked.items.append(entry)
		else:
			picked.items.erase(entry)
	return persist(before)


func variation(id: String, name: String, project := "", revision_path := "") -> String:
	var row: Dictionary = items.get(id, {})
	if row.is_empty() or name.strip_edges().is_empty() or items.size() >= MAX_ITEMS:
		issue = "Choose a saved artwork item and give the separate version a name."
		return ""
	var prefix := directory.path_join("artwork")
	if DirAccess.make_dir_recursive_absolute(prefix) != OK:
		issue = "Could not open the library's artwork folder."
		return ""
	var path := prefix.path_join(Details.new_id() + "." + Files.extension(row.path))
	if Files.copy_file(row.path if revision_path.is_empty() else revision_path, path) != OK:
		issue = "Could not copy the artwork. Check whether the original is available."
		return ""
	var before := snapshot()
	var next := register(path, {"name": name, "category": row.category, "description": row.description, "use": row.use, "source": "Variation of " + str(row.name), "tags": row.tags}, false)
	if next.is_empty():
		DirAccess.remove_absolute(path)
		return ""
	items[next].derived = id
	var owner := group(project, true)
	if not owner.is_empty():
		owner.items.append(next)
	if not persist(before):
		DirAccess.remove_absolute(path)
		return ""
	return next


func revision_bytes() -> int:
	var bytes := 0
	for row: Dictionary in items.values():
		for version in row.revisions:
			bytes += int(version.bytes)
	return bytes


func save_revision(id: String, label: String, approved: bool) -> bool:
	var row: Dictionary = items.get(id, {})
	if row.is_empty() or label.strip_edges().is_empty() or row.revisions.size() >= MAX_REVISIONS:
		issue = "Give the revision a name. Each item can keep up to %d named revisions." % MAX_REVISIONS
		return false
	var file := FileAccess.open(row.path, FileAccess.READ)
	if not file:
		issue = "The original file could not be opened."
		return false
	var size := file.get_length()
	file.close()
	if revision_bytes() + size > HISTORY_LIMIT:
		issue = "Revision storage is full. Remove an unwanted revision or back up the library."
		return false
	var folder := directory.path_join("revisions")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		issue = "Could not open the revision folder."
		return false
	var path := folder.path_join(Details.new_id() + "." + Files.extension(row.path))
	if Files.copy_file(row.path, path) != OK:
		issue = "Could not save a revision. Check the source and available space."
		return false
	var before := snapshot()
	row.revisions.append({"name": label.strip_edges().left(100), "path": path, "date": now(), "bytes": size, "approved": approved})
	if not persist(before):
		DirAccess.remove_absolute(path)
		return false
	return true


func drop_revision(id: String, index: int, allow_approved := false) -> bool:
	var row: Dictionary = items.get(id, {})
	if row.is_empty() or index < 0 or index >= row.revisions.size():
		return false
	var entry: Dictionary = row.revisions[index]
	if entry.approved and not allow_approved:
		issue = "This revision was marked approved. Confirm its removal explicitly."
		return false
	var before := snapshot()
	row.revisions.remove_at(index)
	if not persist(before):
		return false
	var parent := Files.key(entry.path).get_base_dir()
	var managed := Files.key(directory)
	if parent == managed.path_join("revisions") or (parent.get_base_dir() == managed and parent.get_file().begins_with("import-") and Details.valid_id(parent.get_file().trim_prefix("import-"))):
		DirAccess.remove_absolute(entry.path)
	return true


func restore_revision(id: String, index: int) -> String:
	var row: Dictionary = items.get(id, {})
	if row.is_empty() or index < 0 or index >= row.revisions.size():
		return ""
	return variation(id, str(row.name) + " · " + str(row.revisions[index].name), "", row.revisions[index].path)


func log_exports(rows: Dictionary) -> bool:
	var before := snapshot()
	for id in rows:
		if not items.has(id):
			continue
		items[id].exports.push_front(rows[id])
		items[id].exports.resize(mini(20, items[id].exports.size()))
	return persist(before)


func save_profile(name: String, mode: String, options: Dictionary, id := "") -> String:
	if name.strip_edges().is_empty() or not PROFILE_STARTERS.has(mode) or (id.is_empty() and profiles.size() >= 128):
		issue = "Give this export profile a name."
		return ""
	var before := snapshot()
	var key := Details.new_id() if id.is_empty() else id
	var entry := {"id": key, "name": name.strip_edges().left(100), "mode": mode, "options": options.duplicate(true)}
	var index := profiles.find_custom(func(value: Dictionary) -> bool: return value.id == key)
	if index >= 0:
		profiles[index] = entry
	else:
		profiles.append(entry)
	return key if persist(before) else ""


func storage() -> Dictionary:
	var total := 0
	var exported := 0
	for row: Dictionary in items.values():
		var file := FileAccess.open(row.path, FileAccess.READ)
		if file:
			total += file.get_length()
		for export in row.exports:
			exported += int(export.get("bytes", 0))
	return {"artwork": total, "exports": exported, "revisions": revision_bytes(), "records": items.size()}
