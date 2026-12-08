extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Files = preload("res://src/library_files.gd")
const Catalog = preload("res://src/library_catalog.gd")
const Task = preload("res://src/library_task.gd")
const SIGNATURE := "PXPACK1\n"
const FILTER := "*.pixelpack, *.pixelbackup ; Portable artwork and backups"
const CAPACITY := 3 * 1024 * 1024 * 1024
const MAX_FILE := Artwork.MAX_PORTABLE_BYTES
const MAX_ENTRIES := 12000
const CHUNK := 1024 * 1024


static func prepare(snapshot: Dictionary, selection: Array, project_id: String, collection_id: String, backup: bool, revisions: bool) -> Dictionary:
	var items: Dictionary = snapshot.items
	var wanted := {}
	for id in (items.keys() if backup else selection):
		if items.has(id):
			wanted[id] = true
	var records: Array = []
	var entries: Array = []
	var byte_count := 0
	for id in wanted:
		var row: Dictionary = items[id]
		var entry := _row_file(row.path, id)
		if entry.is_empty():
			return {"error": "An artwork file is missing or too large. Locate it before building this package.", "name": row.name}
		entries.append(entry)
		byte_count += entry.bytes
		var meta := Catalog.clean_details(row)
		meta.id = id
		meta.file = entry.name
		meta.added = row.added
		meta.favorite = row.favorite
		meta.archived = row.archived
		meta.revisions = []
		meta.derived = row.get("derived", "")
		if revisions:
			for version in row.revisions:
				var saved := _row_file(version.path, Details.new_id())
				if saved.is_empty():
					return {"error": "One named revision is unavailable. Locate it or turn off revision history for this package.", "name": row.name}
				entries.append(saved)
				byte_count += saved.bytes
				meta.revisions.append({"file": saved.name, "name": version.name, "date": version.date, "approved": version.approved, "bytes": saved.bytes})
		if entries.size() > MAX_ENTRIES or byte_count > CAPACITY:
			return {"error": "This package is too large for one transfer. Choose fewer artwork items or omit revision history."}
		records.append(meta)
	var groups: Array = []
	var leaves: Array = []
	for project in snapshot.projects:
		if backup or project.id == project_id:
			var data: Dictionary = project.duplicate(true)
			data.items = project.items.filter(func(id: String) -> bool: return wanted.has(id))
			data.recent = project.recent.filter(func(id: String) -> bool: return wanted.has(id))
			data.style_refs = Array(project.get("style_refs", [])).filter(func(id: String) -> bool: return wanted.has(id))
			data.cover = project.cover if wanted.has(project.cover) else ""
			groups.append(data)
	for collection in snapshot.collections:
		if backup or (not collection_id.is_empty() and (_is_child(snapshot.collections, collection, collection_id))) or (collection_id.is_empty() and not project_id.is_empty() and collection.project == project_id):
			var data: Dictionary = collection.duplicate(true)
			data.items = collection.items.filter(func(id: String) -> bool: return wanted.has(id))
			if collection.id == collection_id:
				data.parent = ""
			leaves.append(data)
	if wanted.is_empty() and groups.is_empty() and leaves.is_empty():
		return {"error": "Choose a project, collection, or saved artwork to package."}
	return {"entries": entries, "bytes": byte_count, "header": {
		"version": 1, "kind": "backup" if backup else "transfer", "date": Time.get_datetime_string_from_system(),
		"records": records, "projects": groups, "collections": leaves, "profiles": snapshot.profiles,
	}}


static func _is_child(all: Array, row: Dictionary, root: String) -> bool:
	var cursor: Dictionary = row
	for _index in all.size() + 1:
		if cursor.id == root:
			return true
		var parent: String = cursor.parent
		var index := all.find_custom(func(item: Dictionary) -> bool: return item.id == parent)
		if index < 0:
			return false
		cursor = all[index]
	return false


static func _row_file(path: String, identity: String) -> Dictionary:
	var extension := Files.extension(path)
	if not Files.TYPE.has(extension):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 1 or file.get_length() > MAX_FILE:
		return {}
	return {"name": identity + "." + extension, "path": path, "bytes": file.get_length()}


static func save(plan: Dictionary, target: String, task: Task) -> Dictionary:
	if plan.has("error"):
		return plan
	if Files.extension(target) not in ["pixelpack", "pixelbackup"]:
		return {"error": "Keep the suggested package or backup file ending."}
	var header: Dictionary = plan.header.duplicate(true)
	var files: Array = []
	var entries: Array = plan.entries
	for index in entries.size():
		if task.cancelled():
			return {"cancelled": true}
		var entry: Dictionary = entries[index]
		task.progress(index, entries.size() * 2, "Checking " + entry.path.get_file())
		var hash := Files.streaming_hash(entry.path)
		if hash.is_empty():
			return {"error": "An artwork file could not be read. The previous backup remains available."}
		files.append({"name": entry.name, "bytes": entry.bytes, "sha256": hash})
	header.files = files
	var buffer := JSON.stringify(header).to_utf8_buffer()
	if buffer.size() > Catalog.MAX_INDEX:
		return {"error": "The package description is too large."}
	var result := Artwork.write_atomic(target, func(out: FileAccess) -> Error:
		out.store_buffer(SIGNATURE.to_ascii_buffer())
		out.store_32(buffer.size())
		out.store_buffer(buffer)
		for index in entries.size():
			var entry: Dictionary = entries[index]
			task.progress(entries.size() + index, entries.size() * 2, "Packing " + entry.path.get_file())
			var source := FileAccess.open(entry.path, FileAccess.READ)
			if not source or source.get_length() != int(entry.bytes):
				return ERR_FILE_CANT_READ
			var sum := _transfer(source, entry.bytes, task, out)
			if sum != files[index].sha256:
				return ERR_FILE_CORRUPT
		return out.get_error()
	)
	if task.cancelled():
		return {"cancelled": true}
	if result != OK:
		return {"error": "The artwork changed during the backup or the destination could not be written. Try again."}
	var verified := read(target, task)
	if not verified.has("error") and not verified.has("cancelled"):
		return {"path": target, "entries": entries.size(), "bytes": FileAccess.open(target, FileAccess.READ).get_length(), "verified": true}
	return verified


static func read(path: String, task: Task = null) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var failed := {"error": "The artwork package is incomplete, too large, or uses an unsupported format."}
	if not file or file.get_length() > CAPACITY + Catalog.MAX_INDEX + 12 or file.get_buffer(8).get_string_from_ascii() != SIGNATURE:
		return failed
	var length := file.get_32()
	if length < 2 or length > Catalog.MAX_INDEX or length > file.get_length() - file.get_position():
		return failed
	var header: Variant = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	if not header is Dictionary or header.get("version") != 1 or not _valid_header(header):
		return failed
	var files := {}
	var bytes := 0
	for index in header.files.size():
		if task and task.cancelled():
			return {"cancelled": true}
		var entry: Dictionary = header.files[index]
		var name: String = entry.name
		var size := int(entry.bytes)
		bytes += size
		if files.has(name) or size > file.get_length() - file.get_position() or bytes > CAPACITY:
			return failed
		var at := file.get_position()
		if task:
			task.progress(index, header.files.size(), "Verifying artwork files…")
		if _transfer(file, size, task) != entry.sha256:
			return {"cancelled": true} if task and task.cancelled() else {"error": "An artwork file failed its integrity check. Choose another copy of the package."}
		files[name] = {"offset": at, "bytes": size, "sha256": entry.sha256}
	if file.get_position() != file.get_length() or not _valid_records(header, files):
		return failed
	return {"manifest": header, "files": files, "bytes": bytes, "path": path}


static func _safe_name(name: Variant) -> bool:
	return name is String and Details.valid_id(name.get_basename()) and Files.TYPE.has(Files.extension(name)) and name == name.get_file() and name == name.to_lower()


static func _valid_header(data: Dictionary) -> bool:
	if data.get("kind") not in ["transfer", "backup"]:
		return false
	for field in [["files", MAX_ENTRIES], ["records", Catalog.MAX_ITEMS], ["projects", Catalog.MAX_PROJECTS], ["collections", Catalog.MAX_COLLECTIONS], ["profiles", 128]]:
		if not data.get(field[0]) is Array or data[field[0]].size() > field[1]:
			return false
	for file in data.files:
		if not file is Dictionary or not _safe_name(file.get("name")) or not Details.whole(file.get("bytes")) or file.bytes <= 0 or file.bytes > MAX_FILE:
			return false
		if not file.get("sha256") is String or file.sha256.length() != 64 or not file.sha256.is_valid_hex_number(false):
			return false
	for field in ["projects", "collections", "profiles"]:
		var seen := {}
		for row in data[field]:
			if not row is Dictionary or not Details.valid_id(row.get("id")) or seen.has(row.id) or Details.label(row.get("name")).is_empty():
				return false
			seen[row.id] = true
			if field != "profiles" and (not row.get("items") is Array or row.items.size() > Catalog.MAX_ITEMS or not row.items.all(Details.valid_id)):
				return false
	return true


static func _valid_records(data: Dictionary, files: Dictionary) -> bool:
	var seen := {}
	var used := {}
	for row in data.records:
		if not row is Dictionary or not Details.valid_id(row.get("id")) or seen.has(row.id) or not files.has(row.get("file")) or used.has(row.file) or not row.get("revisions") is Array or row.revisions.size() > Catalog.MAX_REVISIONS:
			return false
		seen[row.id] = true
		used[row.file] = true
		for version in row.revisions:
			if not version is Dictionary or not files.has(version.get("file")) or used.has(version.file):
				return false
			used[version.file] = true
	return used.size() == files.size()


static func _transfer(file: FileAccess, remaining: int, task: Task, output: FileAccess = null) -> String:
	var checksum := HashingContext.new()
	checksum.start(HashingContext.HASH_SHA256)
	while remaining > 0:
		if task and task.cancelled():
			return ""
		var count := mini(CHUNK, remaining)
		var chunk := file.get_buffer(count)
		if chunk.size() != count:
			return ""
		checksum.update(chunk)
		if output:
			output.store_buffer(chunk)
			if output.get_error() != OK:
				return ""
		remaining -= count
	return checksum.finish().hex_encode()


static func restore(verified: Dictionary, target: Catalog, task: Task) -> Dictionary:
	if not verified.has("manifest") or not target.healthy:
		return {"error": "Verify the package and choose a readable destination library first."}
	var metadata: Dictionary = verified.manifest
	if target.items.size() + metadata.records.size() > Catalog.MAX_ITEMS or target.projects.size() + metadata.projects.size() > Catalog.MAX_PROJECTS or target.collections.size() + metadata.collections.size() > Catalog.MAX_COLLECTIONS:
		return {"error": "This package would exceed the current library limits. Restore it into a separate library."}
	var history_total := target.revision_bytes()
	for row in metadata.records:
		for version in row.revisions:
			history_total += int(verified.files[version.file].bytes)
	if history_total > Catalog.HISTORY_LIMIT:
		return {"error": "This restore would exceed the library’s revision storage limit."}
	var directory := target.directory.path_join("import-" + Details.new_id())
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return {"error": "Choose a writable destination library."}
	var written: Array[String] = []
	var file := FileAccess.open(verified.path, FileAccess.READ)
	for name in verified.files:
		var entry: Dictionary = verified.files[name]
		task.progress(written.size(), verified.files.size(), "Restoring editable artwork…")
		if not file or not _safe_name(name) or task.cancelled():
			return _cleanup(written, directory, "The source package could not be read.", task)
		file.seek(entry.offset)
		var path := directory.path_join(name)
		var saved := Artwork.write_atomic(path, func(out: FileAccess) -> Error:
			return OK if _transfer(file, entry.bytes, task, out) == entry.sha256 else ERR_FILE_CORRUPT
		)
		if saved != OK:
			return _cleanup(written, directory, "The package changed or a file could not be extracted.", task)
		written.append(path)
		if Files.describe(path).is_empty():
			return _cleanup(written, directory, "The package contains an unreadable artwork file.", task)
	if task.cancelled():
		return _cleanup(written, directory, "", task)
	var before := target.snapshot()
	var ids := {}
	for row in metadata.records:
		var id := target.register(directory.path_join(row.file), row, false)
		if id.is_empty():
			target._restore(before)
			return _cleanup(written, directory, target.issue, task)
		ids[row.id] = id
		var item: Dictionary = target.items[id]
		item.added = int(Details.number(row.get("added"), Catalog.now(), 0, Catalog.DATE_MAX))
		item.favorite = row.get("favorite") == true
		item.archived = row.get("archived") == true
		for version in row.revisions:
			item.revisions.append({"name": Details.label(version.get("name"), 100), "path": directory.path_join(version.file),
				"date": int(Details.number(version.get("date"), Catalog.now(), 0, Catalog.DATE_MAX)), "approved": version.get("approved") == true, "bytes": verified.files[version.file].bytes})
	for row in metadata.records:
		if ids.has(row.get("derived", "")):
			target.items[ids[row.id]].derived = ids[row.derived]
	var profile_ids := {}
	for profile in metadata.profiles:
		if target.profiles.size() < 128 and Catalog.PROFILE_STARTERS.has(profile.get("mode")) and profile.get("options") is Dictionary:
			var next := Details.new_id()
			target.profiles.append({"id": next, "name": Details.label(profile.name, 100), "mode": profile.mode, "options": profile.options})
			profile_ids[profile.id] = next
	var project_ids := {}
	for row in metadata.projects:
		var next := Details.new_id()
		project_ids[row.id] = next
		target.projects.append({"id": next, "name": Details.label(row.name, 100), "description": Details.label(row.get("description"), 500),
			"settings": Catalog.clean_standards(row.settings) if row.get("settings") is Dictionary else {}, "cover": ids.get(row.get("cover", ""), ""),
			"profile": profile_ids.get(row.get("profile", ""), ""), "items": _members(row.items, ids),
			"recent": _members(row.recent, ids).slice(0, 20) if row.get("recent") is Array else [],
			"style_refs": _members(row.style_refs, ids).slice(0, 12) if row.get("style_refs") is Array else [],
			"checklists": _remap_checklists(row.get("checklists", []), ids)})
	var collection_ids := {}
	for row in metadata.collections:
		collection_ids[row.id] = Details.new_id()
	for row in metadata.collections:
		var parent: String = row.get("parent", "") if row.get("parent") is String else ""
		if not parent.is_empty() and _cycle(row.id, parent, metadata.collections):
			parent = ""
		target.collections.append({"id": collection_ids[row.id], "name": Details.label(row.name, 100), "description": Details.label(row.get("description"), 500),
			"project": project_ids.get(row.get("project", ""), ""), "parent": collection_ids.get(parent, ""), "items": _members(row.items, ids)})
	if not target.persist(before):
		return _cleanup(written, directory, target.issue, task)
	return {"items": ids.values(), "projects": project_ids.values(), "collections": collection_ids.values(), "bytes": verified.bytes, "library": target}


static func _remap_checklists(value: Variant, ids: Dictionary) -> Array[Dictionary]:
	var lists := Artwork.Checklists.clean(value)
	for list in lists:
		for task in list.tasks:
			task.artwork = ids.get(task.artwork, "")
	return lists


static func _cycle(id: String, parent: String, list: Array) -> bool:
	for _index in list.size():
		if id == parent:
			return true
		var next := list.find_custom(func(row: Dictionary) -> bool: return row.id == parent)
		if next < 0:
			return false
		var row: Dictionary = list[next]
		parent = row.parent if row.get("parent") is String else ""
	return not parent.is_empty()


static func _members(values: Array, ids: Dictionary) -> Array:
	var result: Array = []
	for id in values:
		if ids.has(id) and ids[id] not in result:
			result.append(ids[id])
	return result


static func _cleanup(written: Array[String], directory: String, message: String, task: Task) -> Dictionary:
	for path in written:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(directory)
	return {"cancelled": true} if task.cancelled() else {"error": message}
