extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Source = preload("res://src/library_files.gd")
const Catalog = preload("res://src/library_catalog.gd")
const Task = preload("res://src/library_task.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Sheet = preload("res://src/animation_files.gd")
const Collection = preload("res://src/specialty_project.gd")
const Specialty = preload("res://src/specialty_exports.gd")
const Pixels = preload("res://src/specialty_pixels.gd")
const MAX_SELECTION := 96
const MAX_OUTPUTS := 5120
const IMAGE_FORMATS := ["png", "jpg", "webp"]
const OUT_MODES := ["finished", "editable", "layers", "frames", "sheet", "animated", "game"]
const CONFLICTS := ["keep", "skip", "replace"]


static func defaults(profile: String) -> Dictionary:
	return {"profile": profile, "action": "game", "format": "webp" if profile == "website" else "png", "quality": 90, "lossless": true,
		"background": "#ffffff", "opaque": false, "sizes": "", "movement": "", "direction": "", "columns": 6, "rows": 0,
		"padding": 0, "spacing": 1, "names": "{name}", "folder": "", "metadata": true, "conflict": "keep", "include_disabled": false, "playback": "authored"}


static func normalize(profile: String, options: Dictionary) -> Dictionary:
	var data := defaults(profile)
	for key in data.keys():
		if not options.has(key) or key == "profile":
			continue
		var value: Variant = options[key]
		if typeof(value) == typeof(data[key]) or (data[key] is int and Details.whole(value)):
			data[key] = value
	if data.action not in OUT_MODES:
		data.action = "game"
	if data.format not in IMAGE_FORMATS:
		data.format = "png"
	if data.conflict not in CONFLICTS:
		data.conflict = "keep"
	if not options.has("playback") and options.get("loop", true) == false:
		data.playback = "once"
	if data.playback not in ["authored", "repeat", "once"]:
		data.playback = "authored"
	data.quality = clampi(int(data.quality), 1, 100)
	data.columns = clampi(int(data.columns), 1, 128)
	data.rows = clampi(int(data.rows), 0, 128)
	data.padding = clampi(int(data.padding), 0, 512)
	data.spacing = clampi(int(data.spacing), 0, 512)
	if not Color.html_is_valid(data.background):
		data.background = "#ffffff"
	for field in ["names", "folder", "sizes", "direction", "movement"]:
		data[field] = str(data[field]).left(256)
	return data


static func output_sizes(value: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for part in value.to_lower().replace("×", "x").replace(",", " ").split(" ", false):
		var pair := part.split("x", false)
		if pair.size() != 2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
			return []
		var extent := Vector2i(int(pair[0]), int(pair[1]))
		if not Artwork.valid_size(extent) or result.size() >= 6:
			return []
		if extent not in result:
			result.append(extent)
	return result


static func plan(selection: Array, root: String, settings: Dictionary, originals: Array, scope := "", standards := {}) -> Dictionary:
	if selection.is_empty() or selection.size() > MAX_SELECTION:
		return {"error": "Select between 1 and %d artwork items for this export." % MAX_SELECTION}
	var options := normalize(settings.get("profile", "game"), settings)
	options.output_sizes = output_sizes(options.sizes)
	if not options.sizes.strip_edges().is_empty() and options.output_sizes.is_empty():
		return {"error": "Use up to six sizes, such as 32x48 64x96, with sides from 1 to 4,096 pixels."}
	if root.is_empty():
		return {"error": "Choose a destination folder."}
	root = ProjectSettings.globalize_path(root).replace("\\", "/").simplify_path()
	var folder_name: String = options.folder.replace("{project}", scope)
	var directory: String = Source.slug(folder_name) + "/" if not folder_name.strip_edges().is_empty() else ""
	var reserved := {}
	var protected := {}
	for original in originals:
		protected[Source.key(original)] = true
	var result := {"root": root, "options": options, "jobs": [], "lines": [], "warnings": [], "conflicts": [], "skipped": [], "total": 0, "globals": []}
	for index in selection.size():
		var row: Dictionary = selection[index]
		if not FileAccess.file_exists(row.path):
			result.warnings.append(row.name + " is missing. Locate its file before exporting it.")
			continue
		var name: String = options.names.replace("{name}", row.name).replace("{index}", "%03d" % (index + 1)).replace("{type}", row.type).replace("{project}", scope)
		var base := directory + Source.slug(name)
		var entry := _layout(row, base, options)
		if entry.has("error"):
			result.warnings.append(row.name + " · " + entry.error)
			continue
		var first := ""
		var bump := 1
		while true:
			var duplicate := false
			var collision := false
			for relative in entry.files:
				var destination := Source.key(root.path_join(relative))
				duplicate = duplicate or reserved.has(destination) or protected.has(destination)
				collision = collision or FileAccess.file_exists(root.path_join(relative))
			if not duplicate and (not collision or options.conflict != "keep"):
				break
			if first.is_empty():
				first = entry.files[0]
			bump += 1
			entry = _layout(row, base + "-%02d" % bump, options)
			if bump > MAX_OUTPUTS:
				return {"error": "Too many conflicting names. Use a new folder or change your naming pattern."}
		if not first.is_empty():
			result.warnings.append("Kept both names by using " + str(entry.files[0]) + " for " + row.name + ".")
		var collisions: Array[String] = []
		for relative in entry.files:
			reserved[Source.key(root.path_join(relative))] = true
			if FileAccess.file_exists(root.path_join(relative)):
				collisions.append(relative)
		if not collisions.is_empty() and options.conflict == "skip":
			result.skipped.append(row.name)
			continue
		result.conflicts.append_array(collisions)
		entry.existing = collisions
		entry.row = row.duplicate(true)
		entry.modified = FileAccess.get_modified_time(row.path)
		result.jobs.append(entry)
		result.lines.append_array(entry.files)
		_check_standards(row, standards, result.warnings)
		result.warnings.append_array(entry.get("warnings", []))
	var needs_helper: bool = options.profile == "godot" and result.jobs.any(func(job: Dictionary) -> bool: return job.kind == "sheet")
	if needs_helper:
		result.globals.append({"kind": "godot", "file": _global_name(root, directory + "pixel-studio-import.gd", protected, reserved)})
	if options.profile == "website" and not result.jobs.is_empty():
		result.globals.append({"kind": "website", "file": _global_name(root, directory + "artwork-samples.css", protected, reserved)})
	if options.profile == "atlas" and not result.jobs.is_empty():
		result.globals.append({"kind": "atlas", "file": _global_name(root, directory + "atlas-manifest.json", protected, reserved)})
	for item in result.globals:
		result.lines.append(item.file)
	result.total = result.lines.size()
	if result.total > MAX_OUTPUTS:
		return {"error": "That batch creates too many files. Choose fewer items or a smaller animation selection."}
	return result


static func _global_name(root: String, relative: String, protected: Dictionary, reserved: Dictionary) -> String:
	var file := relative
	var next := 1
	while FileAccess.file_exists(root.path_join(file)) or protected.has(Source.key(root.path_join(file))) or reserved.has(Source.key(root.path_join(file))):
		next += 1
		file = relative.get_basename() + "-%02d." % next + relative.get_extension()
	reserved[Source.key(root.path_join(file))] = true
	return file


static func _check_standards(row: Dictionary, standards: Dictionary, output: Array) -> void:
	var expected := str(standards.get("character_size", ""))
	if (row.type in ["Original character", "Fashion character"] or "character" in str(row.category).to_lower()) and not expected.is_empty():
		var size := output_sizes(expected)
		if not size.is_empty() and Details.pair(row.size) not in size:
			output.append(row.name + " uses different drawing dimensions from the optional project suggestion.")
	var tile_size := output_sizes(str(standards.get("tile_size", "")))
	if int(row.get("tiles", 0)) > 0 and not tile_size.is_empty() and Details.pair(row.size) not in tile_size:
		output.append(row.name + " uses different tile dimensions from the optional project suggestion.")
	var viewpoint := str(standards.get("viewpoint", ""))
	if not viewpoint.is_empty() and not row.directions.is_empty() and viewpoint not in row.directions:
		output.append(row.name + " has a different recorded view from the optional project suggestion.")


static func _layout(row: Dictionary, base: String, options: Dictionary) -> Dictionary:
	var ext := Source.extension(row.path)
	var action: String = options.action
	var size := Details.pair(row.size)
	var files: Array[String] = []
	var result := {"base": base, "size": size, "files": files, "warnings": [], "kind": action}
	if action == "editable":
		files.append(base + "." + ext)
		return result
	if ext == "pixelmotion" and action in ["frames", "sheet", "animated", "game"]:
		var groups: Array = []
		var current := Source.describe(row.path)
		for movement in current.get("movements", row.movements):
			if (options.movement.is_empty() or options.movement.nocasecmp_to(movement.name) == 0) and (options.direction.is_empty() or options.direction.nocasecmp_to(movement.direction) == 0):
				groups.append(movement)
		var count := 0
		for movement in groups:
			count += int(movement.count if options.include_disabled else movement.get("enabled_count", movement.count))
		if count < 1:
			return {"error": "No animation movement or viewing direction matches."}
		result.groups = groups
		result.kind = ("animated" if options.profile == "website" else "sheet") if action == "game" else action
		result.count = count
		result.size = size if options.output_sizes.is_empty() else options.output_sizes[0]
		if options.output_sizes.size() > 1:
			result.warnings.append(row.name + " uses the first output size for its animation.")
		match result.kind:
			"frames":
				for index in count:
					files.append(base + "-%03d.png" % (index + 1))
				files.append(base + ".frames.json")
			"animated":
				for index in groups.size():
					files.append(base + ("-%02d" % (index + 1) if groups.size() > 1 else "") + ".png")
				if options.metadata:
					files.append(base + ".timing.json")
			_:
				var grid := Sheet.layout(size, count, {"frame_size": result.size, "columns": options.columns, "rows": options.rows, "padding": options.padding, "gap": options.spacing})
				if grid.has("error"):
					return grid
				var page_count := ceili(float(count) / grid.per_page)
				var pages := Sheet.sheet_names(base + ".png", page_count)
				files.append_array(pages)
				files.append(base + Sheet.MANIFEST)
				if options.profile == "phaser":
					for page in pages:
						files.append(page.get_basename() + ".atlas.json")
					files.append(base + ".phaser-animations.json")
				result.pages = pages
				result.grid = grid
		return result
	if ext == "pixelcollection" and action in ["game", "sheet"]:
		var opened := Collection.read(row.path)
		if opened.has("error"):
			return opened
		return _collection_layout(opened.project, result, options)
	if action in ["frames", "sheet", "animated"]:
		return {"error": "Choose an editable animation or a compatible collection for this export."}
	if action == "layers":
		if row.layers < 1:
			return {"error": "This item has no separate editable picture layers."}
		result.size = size if options.output_sizes.is_empty() else options.output_sizes[0]
		for index in int(row.layers):
			files.append(base + "-layer-%02d.png" % (index + 1))
		if options.metadata:
			files.append(base + ".layers.json")
		return result
	var sizes: Array = options.output_sizes if not options.output_sizes.is_empty() else [size]
	if size == Vector2i.ZERO:
		return {"error": "This item needs a specialized collection or editable file export."}
	result.kind = "picture"
	result.sizes = sizes
	result.pictures = []
	for target in sizes:
		var suffix := "-%dx%d" % [target.x, target.y] if sizes.size() > 1 else ""
		var filename := base + suffix + "." + str(options.format)
		files.append(filename)
		result.pictures.append(filename)
	if options.metadata and options.profile != "atlas":
		files.append(base + ".artwork.json")
	return result


static func _collection_layout(project: Collection, result: Dictionary, options: Dictionary) -> Dictionary:
	result.kind = "collection"
	var base: String = result.base
	var tiles := project.entries("tile")
	var sections := project.entries("section")
	var files: Array[String] = result.files
	if not tiles.is_empty():
		var grid := Sheet.layout(project.tile_size, tiles.size(), {"columns": options.columns, "rows": options.rows, "padding": options.padding, "gap": options.spacing})
		if grid.has("error"):
			return grid
		result.tiles = {"base": base + "-tiles.png", "grid": grid}
		files.append_array(Specialty.tile_sheet_paths(result.tiles.base, tiles.size(), grid))
		for at in project.conflicts():
			if not (base + ": some test cells have mismatched tile edge labels.") in result.warnings:
				result.warnings.append(base + ": some test cells have mismatched tile edge labels.")
		if options.profile == "atlas":
			result.clips = []
			for index in tiles.size():
				var tile: Dictionary = tiles[index]
				if not tile.clip.is_empty():
					var path := base + "-tile-%03d.png" % (index + 1)
					files.append(path)
					result.clips.append({"index": index, "path": path, "id": tile.id})
	if not sections.is_empty():
		result.sections = base + "-sections.json"
		files.append_array(Specialty.section_paths(result.sections, sections, true))
		var checks := Collection.section_checks(sections)
		if checks.gaps or checks.overlaps:
			result.warnings.append("%s: %d uncovered positions and %d overlapping section pairs." % [base, checks.gaps, checks.overlaps])
	result.records = []
	for index in project.records.size():
		var row: Dictionary = project.records[index]
		if row.kind not in ["picture", "object"]:
			continue
		var prefix := base + "-" + Source.slug(row.name) + "-%03d" % (index + 1)
		var filename := prefix + ".png"
		var record := {"index": index, "path": filename, "target_paths": []}
		files.append(filename)
		if not row.panel.is_empty():
			files.append(prefix + ".regions.json")
			if options.profile == "website":
				for target in options.output_sizes:
					if Pixels.valid_borders(target, row.panel.borders) and target != row.size:
						var path := prefix + "-%dx%d.png" % [target.x, target.y]
						files.append(path)
						record.target_paths.append({"path": path, "size": target})
					elif not Pixels.valid_borders(target, row.panel.borders):
						result.warnings.append("%s cannot fit its fixed corners at %d × %d." % [row.name, target.x, target.y])
		result.records.append(record)
	if files.is_empty():
		return {"error": "The artwork collection has no pieces to export."}
	return result


static func write(plan_data: Dictionary, task: Task) -> Dictionary:
	if plan_data.has("error"):
		return plan_data
	var root: String = plan_data.root
	var options: Dictionary = plan_data.options
	var output := {"files": [], "issues": [], "cancelled": false, "history": {}, "skipped": plan_data.skipped}
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		output.issues.append("The destination folder could not be opened.")
		return output
	var staged := root.path_join("pixel-studio-temp-" + Details.new_id())
	if DirAccess.make_dir_recursive_absolute(staged) != OK:
		output.issues.append("The temporary export folder could not be opened.")
		return output
	var finished: Array = []
	for entry in plan_data.jobs:
		if task.cancelled():
			break
		task.progress(output.files.size(), plan_data.total, "Preparing " + str(entry.row.name))
		var folder := staged.path_join(entry.base.get_base_dir())
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			output.issues.append("A temporary export folder could not be created.")
			break
		var issue := _write_job(entry, staged, options, task)
		var completed: Array[String] = []
		var bytes := 0
		if issue.is_empty() and not task.cancelled():
			for relative in entry.files:
				if task.cancelled():
					break
				var from := staged.path_join(relative)
				var to := root.path_join(relative)
				var opened := FileAccess.open(from, FileAccess.READ)
				if not opened:
					issue = "One of the planned export files was missing."
					break
				if (FileAccess.file_exists(to) and relative not in entry.existing) or DirAccess.make_dir_recursive_absolute(to.get_base_dir()) != OK:
					issue = "A destination changed after the preview. Earlier outputs are still available."
					break
				var size := opened.get_length()
				opened.close()
				if Source.copy_file(from, to) != OK:
					issue = "The destination could not be written. Check available space or whether an export is open."
					break
				completed.append(relative)
				output.files.append(relative)
				bytes += size
				task.progress(output.files.size(), plan_data.total, "Saved " + relative.get_file())
		if not completed.is_empty():
			output.history[entry.row.id] = {"date": Catalog.now(), "folder": root, "files": completed, "bytes": bytes, "profile": options.profile}
		if not issue.is_empty() and not task.cancelled():
			output.issues.append(str(entry.row.name) + " · " + issue)
		elif completed.size() == entry.files.size():
			finished.append(entry)
		for relative in entry.files:
			var from := staged.path_join(relative)
			if FileAccess.file_exists(from):
				DirAccess.remove_absolute(from)
		if folder != staged:
			DirAccess.remove_absolute(folder)
	for item in plan_data.globals:
		if task.cancelled() or finished.is_empty():
			break
		var write_to := root.path_join(item.file)
		if FileAccess.file_exists(write_to) or DirAccess.make_dir_recursive_absolute(write_to.get_base_dir()) != OK:
			output.issues.append("An export helper path changed after preview.")
			continue
		var okay := false
		match item.kind:
			"godot": okay = Source.copy_file("res://tools/godot_artwork_import.gd.txt", write_to) == OK
			"website": okay = Artwork.write_local(write_to, _css(root, finished).to_utf8_buffer()) == OK
			"atlas": okay = Specialty.write_json(write_to, _atlas_manifest(root, finished))
		if okay:
			output.files.append(item.file)
		else:
			output.issues.append("A profile companion could not be written.")
	DirAccess.remove_absolute(staged)
	output.cancelled = task.cancelled()
	return output


static func _write_job(entry: Dictionary, root: String, options: Dictionary, task: Task) -> String:
	var path: String = entry.row.path
	if FileAccess.get_modified_time(path) != int(entry.modified):
		return "The source was saved again after the preview. Review the updated export first."
	var base := root.path_join(entry.base)
	if entry.kind == "editable":
		return "" if Source.copy_file(path, root.path_join(entry.files[0])) == OK else "The editable copy could not be saved."
	var loaded := Source.open_artwork(path)
	if loaded.has("error"):
		return loaded.error
	match entry.kind:
		"frames", "sheet", "animated": return _animation(loaded.motion, entry, root, options, task)
		"collection": return _collection(loaded.collection, entry, root, options, task)
		"layers":
			var drawing: Artwork = loaded.document
			if drawing.layers.size() != entry.row.layers:
				return "The layers changed after planning. Preview this export again."
			var metadata: Array = []
			for index in drawing.layers.size():
				if task.cancelled():
					return ""
				var pix := drawing.layer_full_image(index)
				if not pix:
					pix = Artwork.blank(drawing.dimensions) if Artwork.memory_available(Artwork.pixel_bytes(drawing.dimensions) * 2) else null
				var file := root.path_join(entry.files[index])
				if _write_image(file, pix, entry.size, {"opaque": false, "format": "png"}) < 1:
					return "A layer needed more memory or disk space."
				metadata.append({"file": file.get_file(), "name": drawing.layers[index].name, "visible": drawing.layers[index].visible, "opacity": drawing.layers[index].opacity})
			if options.metadata and not Specialty.write_json(base + ".layers.json", {"version": 1, "format": "pixel-art-studio-layers", "images": metadata, "size": Details.packed(entry.size)}):
				return "The layer descriptions could not be written."
		_:
			var image := Source.image(loaded)
			var descriptions: Array = []
			for index in entry.pictures.size():
				if task.cancelled():
					return ""
				var picture := root.path_join(entry.pictures[index])
				var size: Vector2i = entry.sizes[index]
				var bytes := _write_image(picture, image, size, options)
				if bytes < 1:
					return "There was not enough room to save the finished picture."
				descriptions.append({"file": picture.get_file(), "size": Details.packed(size), "bytes": bytes, "alpha": options.format != "jpg" and not options.opaque})
			if options.metadata and options.profile != "atlas" and not Specialty.write_json(base + ".artwork.json", {"version": 1, "name": entry.row.name, "source_size": entry.row.size, "images": descriptions}):
				return "The finished picture description could not be written."
	return ""


static func _write_image(path: String, source: Image, target: Vector2i, options: Dictionary) -> int:
	if not source or not Artwork.valid_size(target) or not Artwork.memory_available(Artwork.pixel_bytes(target) * 4):
		return -1
	var image := source.duplicate()
	if image.get_size() != target:
		image.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
	var ext: String = options.format
	if ext == "jpg" or options.get("opaque", false):
		var flat := Artwork.blank(target)
		flat.fill(_matte(options))
		flat.blend_rect(image, Rect2i(Vector2i.ZERO, target), Vector2i.ZERO)
		image = flat
	var encoded: PackedByteArray
	match ext:
		"jpg": encoded = image.save_jpg_to_buffer(float(options.quality) / 100.0)
		"webp": encoded = image.save_webp_to_buffer(not options.lossless, float(options.quality) / 100.0)
		_: encoded = image.save_png_to_buffer()
	return encoded.size() if not encoded.is_empty() and Artwork.write_local(path, encoded) == OK else -1


static func _matte(options: Dictionary) -> Color:
	var shade := Color.html(options.get("background", "#ffffff"))
	shade.a = 1
	return shade


static func _animation(motion: Motion, entry: Dictionary, root: String, options: Dictionary, task: Task) -> String:
	var groups: Array = []
	var all: Array[Dictionary] = []
	for movement in motion.sequences:
		if Motion.is_placeholder(movement):
			continue
		if (not options.movement.is_empty() and options.movement.nocasecmp_to(movement.name) != 0) or (not options.direction.is_empty() and options.direction.nocasecmp_to(movement.direction) != 0):
			continue
		var published := Sheet.with_playback(movement, options.playback)
		var jobs: Array[Dictionary] = []
		for index in Sheet.indices(movement.frames, [], false, options.include_disabled):
			jobs.append({"movement": published, "index": index, "ms": movement.frames[index].ms})
		groups.append(jobs)
		all.append_array(jobs)
	if all.size() != int(entry.count) or groups.size() != entry.groups.size():
		return "The animation changed after preview. Review the current movement and try again."
	var base := root.path_join(entry.base)
	var timing: Array = []
	var guides := _scale_guides(motion.guides, motion.dimensions, entry.size)
	match entry.kind:
		"sheet":
			var issue := Sheet.save_sheet(base + ".png", motion.dimensions, all, entry.grid, options.opaque, motion.guides, _matte(options))
			if not issue.is_empty():
				return issue
			if options.profile == "phaser":
				return _phaser(base)
		"frames":
			for index in all.size():
				if task.cancelled():
					return ""
				var item := all[index]
				var pix := Render.picture(item.movement, item.index, motion.dimensions)
				var export_options := {"format": "png", "opaque": options.opaque, "background": options.background}
				var name: String = entry.files[index]
				if _write_image(root.path_join(name), pix, entry.size, export_options) < 1:
					return "Could not write a frame at the selected size."
				timing.append(Sheet.frame_metadata(item).merged({"file": name.get_file()}))
			if not Specialty.write_json(base + ".frames.json", {"format": "pixel-art-studio-frame-images", "version": 1, "size": Details.packed(entry.size), "frames": timing, "origin": guides.origin, "ground": guides.ground}):
				return "Could not save the frame timings."
		"animated":
			for index in groups.size():
				if task.cancelled():
					return ""
				var list: Array[Dictionary] = groups[index]
				var name: String = entry.files[index]
				var movement: Dictionary = list[0].movement
				var issue := Sheet.save_animated(root.path_join(name), motion.dimensions, list, Sheet.play_count(movement) != 1, entry.size, _matte(options) if options.opaque else Color.TRANSPARENT)
				if not issue.is_empty():
					return issue
				timing.append({"file": name.get_file(), "movement": movement.name, "direction": movement.direction, "movement_id": movement.id, "plays": Sheet.play_count(movement),
					"durations_ms": list.map(func(job: Dictionary) -> int: return int(job.ms)), "frames": list.map(Sheet.frame_metadata)})
			if options.metadata and not Specialty.write_json(base + ".timing.json", {"format": "pixel-art-studio-animated-png", "version": 1, "size": Details.packed(entry.size), "movements": timing, "origin": guides.origin, "ground": guides.ground}):
				return "Could not save the animation descriptions."
	return ""


static func _scale_guides(guides: Dictionary, old: Vector2i, target: Vector2i) -> Dictionary:
	var factor := Vector2(target) / Vector2(old)
	return {"origin": Details.packed(Vector2i((Vector2(Details.pair(guides.get("origin"))) * factor).round())), "ground": roundi(float(guides.get("ground", 0)) * factor.y)}


static func _phaser(base: String) -> String:
	var data := Sheet.read_companion(base + Sheet.MANIFEST)
	if data.has("error"):
		return data.error
	var pages: Array = []
	for _index in data.sheets:
		pages.append({})
	var animations := {}
	for index in data.frames.size():
		var row: Dictionary = data.frames[index]
		var stem := Source.slug(row.movement + "-" + row.direction)
		var key := "frame-%04d" % (index + 1)
		var sheet: Dictionary = data.sheets[int(row.sheet)]
		var name: String = sheet.file.get_basename()
		var dimensions := {"w": row.width, "h": row.height}
		var origin := Vector2(Details.pair(data.get("origin"))) / Vector2(row.width, row.height)
		pages[int(row.sheet)][key] = {"frame": {"x": row.x, "y": row.y, "w": row.width, "h": row.height}, "rotated": false, "trimmed": false,
			"spriteSourceSize": {"x": 0, "y": 0, "w": row.width, "h": row.height}, "sourceSize": dimensions, "pivot": {"x": origin.x, "y": origin.y}}
		if not animations.has(row.movement_id):
			var plays := int(row.get("plays", 0))
			animations[row.movement_id] = {"key": stem + "-" + row.movement_id.left(8), "frames": [], "frameRate": 50, "repeat": plays - 1, "showOnStart": true}
		animations[row.movement_id].frames.append({"key": name, "frame": key, "duration": int(row.duration_ms) - 20})
	var list: Array = []
	for index in data.sheets.size():
		var sheet: Dictionary = data.sheets[index]
		var name: String = sheet.file.get_basename()
		var filename := name + ".atlas.json"
		if not Specialty.write_json(base.get_base_dir().path_join(filename), {"frames": pages[index], "meta": {"app": "Pixel Art Studio", "image": sheet.file, "size": {"w": sheet.width, "h": sheet.height}, "scale": "1"}}):
			return "Could not write the Phaser atlas."
		list.append({"key": name, "image": sheet.file, "data": filename})
	var state := {"anims": animations.values(), "globalTimeScale": 1, "atlases": list, "origin": data.origin, "ground": data.ground}
	return "" if Specialty.write_json(base + ".phaser-animations.json", state) else "Could not write the Phaser movement descriptions."


static func _collection(project: Collection, entry: Dictionary, root: String, options: Dictionary, task: Task) -> String:
	var tiles := project.entries("tile")
	if entry.has("tiles"):
		var issue := Specialty.tiles(root.path_join(entry.tiles.base), tiles, project.tile_size, entry.tiles.grid)
		if not issue.is_empty():
			return issue
	if entry.has("sections"):
		var issue := Specialty.sections(root.path_join(entry.sections), project.entries("section"), true)
		if not issue.is_empty():
			return issue
	for clip in entry.get("clips", []):
		if task.cancelled():
			return ""
		var tile: Dictionary = tiles[clip.index]
		var motion := Motion.new(tile.size)
		var movement := motion.sequence()
		movement.frames.clear()
		for frame in tile.clip:
			movement.frames.append(Motion._frame(frame.art, frame.ms))
		var issue := Sheet.save_animated(root.path_join(clip.path), tile.size, Sheet.jobs(motion, false, [], false), true)
		if not issue.is_empty():
			return issue
	for picture in entry.records:
		if task.cancelled():
			return ""
		var row: Dictionary = project.records[picture.index]
		var issue := Specialty.panel(root.path_join(picture.path), row, Vector2i.ZERO)
		if not issue.is_empty():
			return issue
		for resized in picture.target_paths:
			issue = Specialty.panel(root.path_join(resized.path), row, resized.size)
			if not issue.is_empty():
				return issue
	return ""


static func _css(root: String, jobs: Array) -> String:
	var result := "/* Pixel Art Studio. Apply these classes to your own elements. */\n"
	for job in jobs:
		for relative in job.files:
			if relative.ends_with(".regions.json"):
				var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(root.path_join(relative)))
				if not data is Dictionary or not data.get("borders") is Dictionary:
					continue
				var b: Dictionary = data.borders
				var px := "%d %d %d %d" % [b.top, b.right, b.bottom, b.left]
				var width := "%dpx %dpx %dpx %dpx" % [b.top, b.right, b.bottom, b.left]
				var label := Source.slug(relative.get_file().get_basename().trim_suffix(".regions"))
				result += ".panel-%s { border-style: solid; border-width: %s; border-image-source: url(\"%s\"); border-image-slice: %s%s; border-image-repeat: %s; image-rendering: pixelated; }\n" % [label, width, data.picture, px, " fill" if data.edges == data.center else "", data.edges]
			elif Source.extension(relative) in IMAGE_FORMATS:
				var label := Source.slug(relative.get_file().get_basename())
				result += ".texture-%s { background-image: url(\"%s\"); background-repeat: repeat; image-rendering: pixelated; }\n" % [label, relative.get_file()]
	return result


static func _atlas_manifest(root: String, jobs: Array) -> Dictionary:
	var entries: Array = []
	for job in jobs:
		var row: Dictionary = job.row
		var item := {"id": row.id, "name": row.name, "type": row.type, "dimensions": row.size, "origin": row.origin, "physical": row.physical,
			"category": row.category, "tags": row.tags, "description": row.description, "files": [], "animated_tiles": []}
		for relative in job.files:
			var suffix := Source.extension(relative)
			var file := {"path": relative.get_file(), "kind": suffix}
			if suffix == "png":
				var read := FileAccess.open(root.path_join(relative), FileAccess.READ)
				file.size = Details.packed(Artwork.png_dimensions(read.get_buffer(33))) if read else []
			item.files.append(file)
		if job.has("tiles"):
			item.tiles = str(job.tiles.base).get_file().get_basename() + ".tiles.json"
			var opened := Collection.read(row.path)
			if opened.has("project"):
				var tiles: Array = opened.project.entries("tile")
				for clip in job.get("clips", []):
					var tile: Dictionary = tiles[clip.index]
					item.animated_tiles.append({"id": tile.id, "tile_name": tile.name, "file": str(clip.path).get_file(), "size": Details.packed(tile.size), "durations_ms": tile.clip.map(func(frame: Dictionary) -> int: return int(frame.ms))})
		if job.has("sections"):
			item.sections = str(job.sections).get_file()
		if job.has("groups") and job.kind == "sheet":
			item.frame_count = job.count
			item.sprite_sheet = str(job.base).get_file() + Sheet.MANIFEST
		entries.append(item)
	return {"format": "pixel-art-studio-atlas-interchange", "version": 1, "profile": "Atlas-ready artwork", "items": entries}
