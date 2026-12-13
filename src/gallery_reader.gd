extends RefCounted

const Files = preload("res://src/library_files.gd")
const Art = preload("res://src/artwork.gd")
const Gif = preload("res://src/gif_decoder.gd")
const Model = preload("res://src/anatomy_project.gd")
const Motion = preload("res://src/animation_project.gd")
const Pixels = preload("res://src/specialty_pixels.gd")
const Details = preload("res://src/component_details.gd")
const ATTACHMENTS := {"pixelpack": "Artwork package", "pixelbackup": "Backup", "json": "Settings or layout", "gguf": "Model", "safetensors": "Model", "zip": "Archive"}
const TYPES := {"gif": "Animated GIF", "pixelskeleton": "Skeleton", "pixelappearance": "Appearance", "pixelfit": "Equipment or outfit"}
const LARGE := 64 * 1024 * 1024


static func kind(path: String) -> String:
	var ext := Files.extension(path)
	return TYPES.get(ext, ATTACHMENTS.get(ext, Files.TYPE.get(ext, "Artwork")))


static func stamp(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return ""
	return "%s/%s" % [FileAccess.get_modified_time(path), file.get_length()]


static func scan(directory: String, extensions: Array, guard: RefCounted) -> Dictionary:
	var folder := DirAccess.open(directory)
	var rows := []
	if not folder or folder.list_dir_begin() != OK:
		return {"error": "This folder is unavailable. Choose another folder or return to Artwork."}
	var name := folder.get_next()
	while not name.is_empty():
		if not guard.update():
			return {}
		var is_folder := folder.current_is_dir()
		if not folder.is_link(name) and (is_folder or Files.extension(name) in extensions):
			var path := directory.path_join(name)
			rows.append({"path": path, "name": name, "folder": is_folder, "time": FileAccess.get_modified_time(path) if not is_folder else 0})
		if rows.size() >= 20000:
			break
		name = folder.get_next()
	folder.list_dir_end()
	return {"rows": rows}


static func load_picture(path: String, detail: bool, guard: RefCounted) -> Dictionary:
	var ext := Files.extension(path)
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {"error": "This file moved or is unavailable. Refresh or choose another file."}
	if ATTACHMENTS.has(ext):
		return {"notes": "%s · %s\nThis file has no picture preview." % [kind(path), String.humanize_size(file.get_length())]}
	if file.get_length() > LARGE:
		return {"error": "Preview skipped for a file over 64 MiB. Open it in its workspace to check it."}
	var limit := 0 if detail else 160
	var source := {}
	var label := kind(path)
	var notes := PackedStringArray()
	var frames := []
	var times := []
	var extent := Vector2i.ZERO
	var still: Image
	if ext == "gif":
		var read := Art.read_local(path, Gif.MAX_FILE)
		if read.has("bytes"):
			var decoded := Gif.decode(read.bytes)
			if decoded.has("frames"):
				extent = decoded.size
				for frame in decoded.frames:
					frames.append(Pixels.fit_image(frame.image.duplicate() if detail and frames.is_empty() else frame.image, 256 if detail else limit))
					times.append(maxi(20, frame.ms))
					if not detail:
						break
				still = decoded.frames[0].image if detail else frames[0]
	else:
		if ext == "pixelskeleton":
			return {"error": "Open this template on a drawing to see the joints."}
		source = Model.read(path, "character") if ext == "pixelappearance" else Files.open_artwork(path)
		if source.has("error"):
			return {"error": source.error}
		if ext in ["pixelanatomy", "pixelpose", "pixelappearance"]:
			if ext == "pixelpose" and source.get("mode", 0) == 1:
				return {"error": "Open this pose on its matching movable drawing to see how it looks."}
			var state: Dictionary = source.project.state if source.has("project") else Model.new().state
			if ext == "pixelpose":
				state.pose = source.pose
			var target := 400 if detail else 150
			var factor := float(target) / maxi(state.render.width, state.render.height)
			state.render.width = maxi(2, int(factor * state.render.width))
			state.render.height = maxi(2, int(factor * state.render.height))
			state.render.detail = 1
			state.render.transparent = true
			return {"model": state, "notes": label + " · rendered preview"}
		if source.has("items"):
			if source.items.size() > 1:
				var edge := 96 if detail else 40
				var columns := mini(source.items.size(), 4)
				var sheet := Art.blank(Vector2i(columns * edge, ceili(float(source.items.size()) / columns) * edge))
				for index in source.items.size():
					var piece_image := Files.Fit.picture(source.items[index].views.values()[0])
					var icon := Pixels.fit_image(piece_image, edge - 4)
					var at := Vector2i(index % columns, index / columns) * edge + (Vector2i.ONE * edge - icon.get_size()) / 2
					sheet.blit_rect(icon, Rect2i(Vector2i.ZERO,icon.get_size()),at)
				source.image = sheet
				label = "%d pieces · overview" % source.items.size()
			for piece in source.items:
				notes.append("%s · %s · %s" % [piece.name, piece.family, ", ".join(piece.views.keys())])
		if source.has("rig"):
			var rig = source.rig
			source.document = rig.pose_image(rig.state.pose)
			if not source.document:
				return {"error": "This drawing needs more memory for a preview."}
			notes.append("%s · %s · %d joints" % [rig.state.get("profile", {}).get("family", rig.state.get("family", "Movable")), rig.state.view, rig.state.joints.size()])
			for piece in rig.state.get("equipment", []):
				var point: Dictionary = rig.joint(piece.joint)
				notes.append("%s · %s" % [piece.name, point.get("label", "Check attachment")])
		if source.has("motion"):
			var motion: Motion = source.motion
			extent = motion.dimensions
			var movement := motion.sequence()
			if not motion.character_name.is_empty():
				label = "Character Production"
			notes.append(", ".join(motion.directions))
			notes.append(", ".join(motion.sequences.map(func(m): return m.name)))
			var indices := Motion.active_indices(movement.frames)
			var duration := 0
			for i in indices:
				duration += int(movement.frames[i].ms)
			notes.append("%s · %d frames · %.2f s" % [movement.name, indices.size(), duration / 1000.0])
			if Motion.is_placeholder(movement) and not motion.master.is_empty():
				still = motion.master_picture()
			else:
				for i in indices:
					if not guard.update():
						return {}
					var image := Files.image(source, 256 if detail else limit, i)
					if not image:
						break
					frames.append(image)
					times.append(movement.frames[i].ms)
					if not detail or (i > 0 and extent.x * extent.y * frames.size() >= 32000000):
						break
				if not frames.is_empty():
					still = Files.image(source, 0, indices[0]) if detail else frames[0]
					if detail and frames.size() < indices.size():
						notes.append("Large animation · first %d shown" % frames.size())
		else:
			still = Files.image(source, limit)
			if detail and source.has("document"):
				var info: Dictionary = source.document.asset
				if info.get("view", "") != "":
					notes.append(info.view)
				for point in info.get("points", []):
					notes.append(str(point.get("name", "")))
			if ext == "png" and FileAccess.file_exists(path.get_basename() + ".frames.json"):
				label = "Sprite sheet"
	if not still:
		return {"error": "No preview available. The file may be damaged, too large or need a matching character."}
	if extent == Vector2i.ZERO:
		extent = still.get_size()
	if ext == "gif":
		notes.append("%d frames · %.2f s" % [times.size(), float(times.reduce(func(a,b): return a+b, 0)) / 1000.0])
	notes.insert(0, "%s · %d × %d · %s" % [label, extent.x, extent.y, "Opaque" if still.detect_alpha() == Image.ALPHA_NONE else "Transparency"])
	return {"image": still if detail else Pixels.fit_image(still, 160), "frames": frames, "times": times, "notes": "\n".join(notes)}
