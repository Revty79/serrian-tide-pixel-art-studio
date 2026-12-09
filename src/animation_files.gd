extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/animation_art.gd")
const Project = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Details = preload("res://src/component_details.gd")
const MANIFEST := ".frames.json"
const MAX_MANIFEST := 512 * 1024
const MAX_ANIMATED_BYTES := 192 * 1024 * 1024
const PNG_SIGNATURE := "89504e470d0a1a0a"


static func indices(frames: Array, selection: Array, reversed: bool, include_disabled := false) -> Array[int]:
	var result: Array[int] = []
	for index in frames.size():
		if (selection.is_empty() or index in selection) and (include_disabled or frames[index].get("enabled", true)):
			result.append(index)
	if reversed:
		result.reverse()
	return result


static func jobs(project: Project, all: bool, selection: Array, reversed: bool, include_disabled := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var movements: Array = project.sequences if all else [project.sequence()]
	for movement in movements:
		if Project.is_placeholder(movement):
			continue
		for index in indices(movement.frames, [] if all else selection, reversed, include_disabled):
			result.append({"movement": movement, "index": index, "ms": movement.frames[index].ms})
	return result


static func play_count(movement: Dictionary) -> int:
	return int(movement.get("plays", 0)) if movement.get("loop", true) else 1


static func with_playback(movement: Dictionary, mode: String) -> Dictionary:
	if mode == "authored":
		return movement
	var repeat := mode == "repeat"
	return movement.merged({"loop": repeat, "plays": 0 if repeat else 1}, true)


static func frame_metadata(job: Dictionary) -> Dictionary:
	var movement: Dictionary = job.movement
	var frame: Dictionary = movement.frames[job.index]
	return {"movement": movement.name, "direction": movement.direction, "movement_id": movement.id, "frame": job.index + 1,
		"frame_id": frame.get("id", ""), "enabled": frame.get("enabled", true), "duration_ms": job.ms, "plays": play_count(movement)}


static func layout(extent: Vector2i, count: int, options: Dictionary) -> Dictionary:
	var cell: Vector2i = options.get("frame_size", extent)
	var padding: int = options.get("padding", 0)
	var gap: int = options.get("gap", 0)
	var fixed: Vector2i = options.get("sheet_size", Vector2i.ZERO)
	if not Artwork.valid_size(cell) or count < 1 or padding < 0 or gap < 0 or padding > 512 or gap > 512 or (fixed != Vector2i.ZERO and not Artwork.valid_size(fixed)):
		return {"error": "Choose a valid picture size, spacing, and sheet size."}
	var limit := fixed if fixed != Vector2i.ZERO else Vector2i.ONE * Artwork.MAX_SIDE
	var available := limit - Vector2i.ONE * (2 * padding)
	var capacity := (available + Vector2i.ONE * gap) / (cell + Vector2i.ONE * gap)
	if capacity.x <= 0 or capacity.y <= 0:
		return {"error": "One picture does not fit at this size. Reduce the empty border or export pictures individually."}
	var columns := int(options.get("columns", 4))
	var rows := int(options.get("rows", 0))
	var by_columns: bool = options.get("by_columns", false)
	columns = clampi(columns, 1, capacity.x) if columns > 0 else capacity.x
	rows = clampi(rows, 1, capacity.y) if rows > 0 else capacity.y
	if count <= columns * rows:
		if by_columns:
			columns = mini(columns, ceili(float(count) / rows))
			rows = mini(rows, count)
		else:
			columns = mini(columns, count)
			rows = mini(rows, ceili(float(count) / columns))
	return {"cell": cell, "padding": padding, "gap": gap, "columns": columns, "rows": rows, "per_page": columns * rows, "fixed": fixed, "by_columns": by_columns}


static func render_sheet(extent: Vector2i, pictures: Array[Dictionary], plan: Dictionary, page: int, opaque: bool, background := Color.WHITE) -> Dictionary:
	var columns: int = plan.columns
	var rows: int = plan.rows
	var start: int = page * plan.per_page
	var count := mini(pictures.size() - start, plan.per_page)
	if count <= 0:
		return {"error": "There are no pictures on this page."}
	var cell: Vector2i = plan.cell
	var step := cell + Vector2i.ONE * int(plan.gap)
	var wide := mini(columns, ceili(float(count) / rows)) if plan.by_columns else mini(columns, count)
	var high := mini(rows, count) if plan.by_columns else ceili(float(count) / columns)
	var dimensions := Vector2i(wide, high) * step - Vector2i.ONE * int(plan.gap) + Vector2i.ONE * int(plan.padding) * 2
	if plan.fixed != Vector2i.ZERO:
		dimensions = plan.fixed
	if not Artwork.valid_size(dimensions) or not Artwork.memory_available(Artwork.pixel_bytes(dimensions) * 3 + Artwork.pixel_bytes(extent) * 2):
		return {"error": "This sheet needs more memory. Split it into smaller sheets or export the pictures individually."}
	var sheet := Artwork.blank(dimensions)
	if opaque:
		sheet.fill(background)
	var frames: Array[Dictionary] = []
	for index in count:
		var job := pictures[start + index]
		var pix := Render.picture(job.movement, job.index, extent)
		if not pix:
			return {"error": "A picture could not be rendered. Try smaller artwork or close another app."}
		if pix.get_size() != cell:
			pix.resize(cell.x, cell.y, Image.INTERPOLATE_NEAREST)
		var grid := Vector2i(index / rows, index % rows) if plan.by_columns else Vector2i(index % columns, index / columns)
		var at := Vector2i.ONE * int(plan.padding) + grid * step
		if opaque:
			sheet.blend_rect(pix, Rect2i(Vector2i.ZERO, cell), at)
		else:
			sheet.blit_rect(pix, Rect2i(Vector2i.ZERO, cell), at)
		frames.append(frame_metadata(job).merged({"x": at.x, "y": at.y, "width": cell.x, "height": cell.y, "sheet": page}))
	return {"image": sheet, "frames": frames}


static func sheet_names(path: String, count: int) -> Array[String]:
	if count <= 1:
		return [path]
	var result: Array[String] = []
	for index in count:
		result.append("%s-%02d.png" % [path.get_basename(), index + 1])
	return result


static func save_sheet(path: String, extent: Vector2i, pictures: Array[Dictionary], plan: Dictionary, opaque: bool, guides: Dictionary, background := Color.WHITE) -> String:
	var paths := sheet_names(path, ceili(float(pictures.size()) / int(plan.per_page)))
	var companion := path.get_basename() + MANIFEST
	if paths.size() > 1 and (paths.any(func(file: String) -> bool: return FileAccess.file_exists(file)) or FileAccess.file_exists(companion)):
		return "A sheet with that name is already there. Choose a different file name for this set."
	var manifest := {"format": "pixel-art-studio-sprite-sheet", "version": 1, "sheets": [], "frames": []}
	var scale := Vector2(plan.cell) / Vector2(extent)
	manifest.origin = Details.packed(Vector2i((Vector2(Details.pair(guides.get("origin"))) * scale).round()))
	manifest.ground = roundi(float(guides.get("ground", 0)) * scale.y)
	for page in paths.size():
		var report := render_sheet(extent, pictures, plan, page, opaque, background)
		if report.has("error"):
			return report.error
		var image: Image = report.image
		if Artwork.write_local(paths[page], image.save_png_to_buffer()) != OK:
			return "A sheet could not be saved. Check free space and try again with a new file name."
		manifest.sheets.append({"file": paths[page].get_file(), "width": image.get_width(), "height": image.get_height()})
		manifest.frames.append_array(report.frames)
	if Artwork.write_local(companion, JSON.stringify(manifest, "\t").to_utf8_buffer()) != OK:
		return "The pictures were saved, but the studio could not write their timing and positions."
	return ""


static func save_frames(path: String, extent: Vector2i, pictures: Array[Dictionary]) -> String:
	var paths: Array[String] = []
	if pictures.size() == 1:
		paths.append(path)
	if paths.is_empty():
		for index in pictures.size():
			paths.append("%s-%03d.png" % [path.get_basename(), index + 1])
		if paths.any(func(file: String) -> bool: return FileAccess.file_exists(file)):
			return "One of those picture names already exists. Choose a new name for this set."
	for index in pictures.size():
		var item := pictures[index]
		var result := Render.picture(item.movement, item.index, extent)
		if not result or Artwork.write_local(paths[index], result.save_png_to_buffer()) != OK:
			return "A picture could not be saved. Check available space and memory."
	return ""


static func grid_cells(extent: Vector2i, frame: Vector2i, columns: int, rows: int, margin: Vector2i, gap: Vector2i, by_column: bool, reversed: bool) -> Array[Rect2i]:
	var result: Array[Rect2i] = []
	if not Artwork.valid_size(frame) or columns < 1 or rows < 1 or columns * rows > Project.MAX_FRAMES or margin.x < 0 or margin.y < 0 or gap.x < 0 or gap.y < 0:
		return result
	for index in columns * rows:
		var grid := Vector2i(index / rows, index % rows) if by_column else Vector2i(index % columns, index / columns)
		var area := Rect2i(margin + grid * (frame + gap), frame)
		if not Rect2i(Vector2i.ZERO, extent).encloses(area):
			result.clear()
			return result
		result.append(area)
	if reversed:
		result.reverse()
	return result


static func extract(image: Image, cells: Array[Rect2i], duration: Array[int] = []) -> Dictionary:
	if cells.is_empty() or cells.size() > Project.MAX_TOTAL_FRAMES:
		return {"error": "Choose between one and 720 pictures from the sheet."}
	var dimensions := Vector2i.ZERO
	for cell in cells:
		if not Artwork.valid_size(cell.size) or not Rect2i(Vector2i.ZERO, image.get_size()).encloses(cell):
			return {"error": "One selected rectangle extends past the edge of the sheet."}
		dimensions = dimensions.max(cell.size)
	var frames: Array[Dictionary] = []
	var bytes := 0
	for index in cells.size():
		var cell := cells[index]
		var drawing := Artwork.new(dimensions)
		drawing.layers[0] = Artwork.make_layer("Imported picture", image.get_region(cell))
		var captured := Art.capture(drawing)
		if captured.has("error"):
			return captured
		bytes += captured.art.bytes
		if bytes > Project.MAX_MEMORY:
			return {"error": "The selected pictures need too much working memory. Import fewer pictures."}
		frames.append({"art": captured.art, "ms": duration[index] if index < duration.size() else Project.DEFAULT_MS})
	return {"size": dimensions, "frames": frames}


static func read_companion(path: String) -> Dictionary:
	var read := Artwork.read_local(path, MAX_MANIFEST)
	if read.has("error"):
		return read
	var metadata: Variant = JSON.parse_string(read.bytes.get_string_from_utf8())
	if not metadata is Dictionary or metadata.get("format") != "pixel-art-studio-sprite-sheet" or metadata.get("version") != 1 or not metadata.get("sheets") is Array or not metadata.get("frames") is Array or metadata.frames.is_empty() or metadata.frames.size() > Project.MAX_TOTAL_FRAMES or metadata.sheets.is_empty() or metadata.sheets.size() > Project.MAX_TOTAL_FRAMES:
		return {"error": "This companion file is incomplete or uses an unsupported version."}
	return metadata


static func import_companion(path: String) -> Dictionary:
	var data := read_companion(path)
	if data.has("error"):
		return data
	var motions := {}
	var extent := Vector2i.ZERO
	var storage := 0
	var lists: Array[Array] = []
	var sources: Array[String] = []
	for entry in data.sheets:
		if not entry is Dictionary or not entry.get("file") is String or entry.file != entry.file.get_file() or entry.file.get_extension().to_lower() != "png" or entry.file.contains(":") or entry.file.contains("\\"):
			return {"error": "A sheet in this companion file has an invalid file name."}
		lists.append([])
	for entry in data.frames:
		if not entry is Dictionary or not Details.valid_id(entry.get("movement_id")) or not Details.whole(entry.get("sheet")):
			return {"error": "A companion frame is missing its movement or sheet number."}
		var page := int(entry.sheet)
		if page < 0 or page >= lists.size():
			return {"error": "There is a frame for a missing sheet."}
		lists[page].append(entry)
		if not motions.has(entry.movement_id):
			if motions.size() >= Project.MAX_SEQUENCES:
				return {"error": "This companion file has more than 24 movements."}
			var title := Details.label(entry.get("movement"))
			var direction := Details.label(entry.get("direction"), 40)
			if title.is_empty() or direction.is_empty():
				return {"error": "A companion movement is missing its name or viewing direction."}
			var plays := int(Details.number(entry.get("plays"), 0, 0, 65536))
			motions[entry.movement_id] = {"name": title, "direction": direction, "frames": [], "plays": plays}
	for page in lists.size():
		if lists[page].is_empty():
			continue
		var local := path.get_base_dir().path_join(data.sheets[page].file)
		sources.append(local)
		var source := Artwork.read_local(local, Artwork.MAX_PNG_BYTES)
		if source.has("error"):
			return {"error": "Put the companion file beside every PNG sheet before importing."}
		var picture := Artwork.decode_png(source.bytes)
		if not picture:
			return {"error": "A companion PNG sheet could not be opened."}
		for entry in lists[page]:
			if not Details.whole(entry.get("x")) or not Details.whole(entry.get("y")) or not Details.whole(entry.get("width")) or not Details.whole(entry.get("height")) or not Details.whole(entry.get("duration_ms")):
				return {"error": "One frame has incomplete coordinates or timing."}
			var cell := Rect2i(int(entry.x), int(entry.y), int(entry.width), int(entry.height))
			if extent == Vector2i.ZERO:
				extent = cell.size
			if extent != cell.size or not Artwork.valid_size(cell.size) or cell.position.x < 0 or cell.position.y < 0 or cell.position.x > picture.get_width() - cell.size.x or cell.position.y > picture.get_height() - cell.size.y:
				return {"error": "Frame dimensions do not match or an entered frame extends beyond its sheet."}
			var move: Dictionary = motions[entry.movement_id]
			if move.frames.size() >= Project.MAX_FRAMES:
				return {"error": "A companion movement has more than 120 pictures."}
			var extracted := extract(picture, [cell], [int(entry.duration_ms)])
			if extracted.has("error"):
				return extracted
			storage += extracted.frames[0].art.bytes
			if storage > Project.MAX_MEMORY:
				return {"error": "This imported animation needs more room. Try importing fewer pictures."}
			var frame: Dictionary = extracted.frames[0]
			frame.enabled = entry.get("enabled", true) == true
			move.frames.append(frame)
	for movement in motions.values():
		if Project.active_indices(movement.frames).is_empty():
			movement.frames[0].enabled = true
	return {"size": extent, "movements": motions.values(), "origin": data.get("origin"), "ground": data.get("ground"), "sources": sources}


static func _png_parts(image: Image) -> Dictionary:
	var bytes := image.save_png_to_buffer()
	if bytes.size() < 45 or bytes.slice(0, 8).hex_encode() != PNG_SIGNATURE:
		return {}
	var sections: Array[PackedByteArray] = []
	var header := PackedByteArray()
	var position := 8
	while position + 12 <= bytes.size():
		var length := (int(bytes[position]) << 24) | (int(bytes[position + 1]) << 16) | (int(bytes[position + 2]) << 8) | int(bytes[position + 3])
		if length < 0 or position + 12 + length > bytes.size():
			return {}
		var type := bytes.slice(position + 4, position + 8).get_string_from_ascii()
		if type == "IHDR":
			header = bytes.slice(position + 8, position + 8 + length)
		elif type == "IDAT":
			sections.append(bytes.slice(position + 8, position + 8 + length))
		position += 12 + length
	return {"header": header, "blocks": sections} if header.size() == 13 and not sections.is_empty() else {}


static func _crc_table() -> PackedInt64Array:
	var values := PackedInt64Array()
	for index in 256:
		var bits := index
		for _step in 8:
			bits = (bits >> 1) ^ (0xedb88320 if bits & 1 else 0)
		values.append(bits)
	return values


static func _chunk(file: FileAccess, type: String, parts: Array[PackedByteArray], table: PackedInt64Array) -> void:
	var count := 0
	for part in parts:
		count += part.size()
	file.store_32(count)
	var label := type.to_ascii_buffer()
	file.store_buffer(label)
	var checksum := int(0xffffffff)
	for byte: int in label:
		checksum = (checksum >> 8) ^ table[(checksum ^ byte) & 255]
	for part in parts:
		for byte: int in part:
			checksum = (checksum >> 8) ^ table[(checksum ^ byte) & 255]
		file.store_buffer(part)
	file.store_32(checksum ^ 0xffffffff)


static func _numbers() -> StreamPeerBuffer:
	var values := StreamPeerBuffer.new()
	values.big_endian = true
	return values


# Reuse Godot's lossless PNG compressor. APNG wraps the same IDAT data with
# timing and sequence chunks defined by the W3C PNG specification.
static func save_animated(path: String, extent: Vector2i, pictures: Array[Dictionary], loop: bool, output_size := Vector2i.ZERO, background := Color.TRANSPARENT) -> String:
	if pictures.is_empty() or pictures.size() > Project.MAX_FRAMES:
		return "Export one movement at a time as an animated PNG."
	var target := extent if output_size == Vector2i.ZERO else output_size
	if not Artwork.valid_size(target):
		return "Choose an output size from 1 to 4,096 pixels per side."
	var writing := Artwork.write_atomic(path, func(file: FileAccess) -> Error:
		file.big_endian = true
		file.store_buffer(PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10]))
		var table := _crc_table()
		var header := PackedByteArray()
		var order := 0
		for index in pictures.size():
			var item := pictures[index]
			var image := Render.picture(item.movement, item.index, extent)
			if not image:
				return ERR_OUT_OF_MEMORY
			if target != extent or background.a > 0:
				if not Artwork.memory_available(Artwork.pixel_bytes(target) * 3):
					return ERR_OUT_OF_MEMORY
				if target != extent:
					image.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
				if background.a > 0:
					var flat := Artwork.blank(target)
					flat.fill(background)
					flat.blend_rect(image, Rect2i(Vector2i.ZERO, target), Vector2i.ZERO)
					image = flat
			var parts := _png_parts(image)
			if parts.is_empty():
				return ERR_CANT_CREATE
			if index == 0:
				header = parts.header
				_chunk(file, "IHDR", [header], table)
				var animation := _numbers()
				animation.put_u32(pictures.size())
				animation.put_u32(int(item.movement.get("plays", 0)) if loop else 1)
				_chunk(file, "acTL", [animation.data_array], table)
			elif parts.header != header:
				return ERR_INVALID_DATA
			var control := _numbers()
			control.put_u32(order)
			order += 1
			for number in [target.x, target.y, 0, 0]:
				control.put_u32(number)
			var long_delay: bool = item.ms > 65535
			control.put_u16(roundi(item.ms / 10.0) if long_delay else item.ms)
			control.put_u16(100 if long_delay else 1000)
			control.put_u8(0)
			control.put_u8(0)
			_chunk(file, "fcTL", [control.data_array], table)
			for block in parts.blocks:
				if file.get_position() + block.size() > MAX_ANIMATED_BYTES:
					return ERR_OUT_OF_MEMORY
				if index == 0:
					_chunk(file, "IDAT", [block], table)
				else:
					var sequence := _numbers()
					sequence.put_u32(order)
					order += 1
					_chunk(file, "fdAT", [sequence.data_array, block], table)
			if file.get_error() != OK:
				return file.get_error()
		_chunk(file, "IEND", [], table)
		return file.get_error()
	)
	if writing == OK:
		return ""
	return "This animated PNG exceeds the size or memory limit. Export a shorter movement or save individual frames." if writing == ERR_OUT_OF_MEMORY else "The animated PNG could not be saved. Check the destination folder and try again."
