extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Art = preload("res://src/animation_art.gd")
const Pixels = preload("res://src/specialty_pixels.gd")
const EXTENSION := "pixelcollection"
const SIGNATURE := "PIXCOL1\n"
const MAX_RECORDS := 128
const MAX_FRAMES := 24
const MAX_CLIP_FRAMES := 96
const MAX_BYTES := 80 * 1024 * 1024
const MAX_UNDO := 40 * 1024 * 1024
const MAX_HEADER := 3 * 1024 * 1024
const MAX_BOARD := 24
const KINDS := ["tile", "section", "picture", "object"]
const NEIGHBORS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const NOTE_KEYS := ["colors", "viewpoint", "light", "intended_size", "style"]

var name := "Artwork studies"
var path := ""
var protected_path := ""
var tile_size := Vector2i(32, 32)
var board_size := Vector2i(10, 7)
var records: Array[Dictionary] = []
var board: Dictionary = {}
var objects: Dictionary = {}
var notes: Dictionary = {}
var revision := 0
var saved_revision := 0
var issue := ""
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _next := 1
var _batch: Dictionary = {}


func is_dirty() -> bool:
	return saved_revision != revision


func entries(kind: String) -> Array:
	return records.filter(func(item: Dictionary) -> bool: return item.kind == kind)


func item(id: String) -> Dictionary:
	for record in records:
		if record.id == id:
			return record
	return {}


static func entry(kind: String, title: String, extent: Vector2i, art: Art, position := Vector2i.ZERO) -> Dictionary:
	return {"id": Details.new_id(), "kind": kind, "name": title.strip_edges().left(80), "size": extent, "art": art,
		"rect": Rect2i(position, extent), "tag": "", "description": "", "edges": ["", "", "", ""], "clip": [], "panel": {}}


func _snapshot() -> Dictionary:
	return {"name": name, "tiles": tile_size, "board_size": board_size, "records": records.duplicate(true), "board": board.duplicate(), "objects": objects.duplicate(), "notes": notes.duplicate(), "revision": revision}


func _restore(state: Dictionary) -> void:
	name = state.name
	tile_size = state.tiles
	board_size = state.board_size
	records.assign(state.records)
	board = state.board
	objects = state.objects
	notes = state.notes
	revision = state.revision


static func _art_records(state: Array) -> Dictionary:
	var result := {}
	for row in state:
		var art: Art = row.art
		result[art.get_instance_id()] = art.bytes
		for frame in row.clip:
			art = frame.art
			result[art.get_instance_id()] = art.bytes
	return result


func resident_bytes() -> int:
	return _sum(_art_records(records))


static func _sum(counts: Dictionary) -> int:
	var total := 0
	for value in counts.values():
		total += value
	return total


func _trim() -> void:
	var current := _art_records(records)
	var history := {}
	for stack in [_undo, _redo]:
		for state in stack:
			history.merge(_art_records(state.records))
	for id in current:
		history.erase(id)
	while _undo.size() + _redo.size() > 24 or _sum(history) > MAX_UNDO:
		if not _undo.is_empty():
			_undo.pop_front()
		else:
			_redo.pop_front()
		history.clear()
		for stack in [_undo, _redo]:
			for state in stack:
				history.merge(_art_records(state.records))
		for id in current:
			history.erase(id)


func _commit(before: Dictionary) -> bool:
	issue = ""
	var frames := 0
	for row in records:
		frames += row.clip.size()
	if records.size() > MAX_RECORDS or frames > MAX_CLIP_FRAMES or resident_bytes() > MAX_BYTES:
		_restore(before)
		issue = "This collection is full. Save a separate collection for more artwork or use smaller pieces."
		return false
	_undo.append(before)
	_redo.clear()
	revision = _next
	_next += 1
	_trim()
	return true


func undo() -> bool:
	if _undo.is_empty() or not _batch.is_empty():
		return false
	_redo.append(_snapshot())
	_restore(_undo.pop_back())
	_trim()
	return true


func redo() -> bool:
	if _redo.is_empty() or not _batch.is_empty():
		return false
	_undo.append(_snapshot())
	_restore(_redo.pop_back())
	_trim()
	return true


func variation():
	var copy = new()
	copy._restore(_snapshot())
	copy.name = (name + " copy").left(100)
	copy.protected_path = path if not path.is_empty() else protected_path
	copy._next = revision + 1
	copy.revision = copy._next
	copy._next += 1
	return copy


func add_many(values: Array) -> bool:
	var before := _snapshot()
	return _add_records(values, before)


func add_tiles_at_size(values: Array, extent: Vector2i) -> bool:
	if not Artwork.valid_size(extent) or (not entries("tile").is_empty() and extent != tile_size):
		issue = "Imported tiles must use the same size as the tiles in this collection."
		return false
	var before := _snapshot()
	tile_size = extent
	return _add_records(values, before)


func _add_records(values: Array, before: Dictionary) -> bool:
	if values.is_empty() or values.size() + records.size() > MAX_RECORDS:
		_restore(before)
		issue = "Choose fewer pieces to fit the collection."
		return false
	for value in values:
		if not _valid_row(value) or not item(value.id).is_empty():
			_restore(before)
			issue = "Check that each piece has valid dimensions and that every tile matches the tile size."
			return false
		records.append(value.duplicate(true))
	return _commit(before)


func change(id: String, changes: Dictionary) -> bool:
	for index in records.size():
		if records[index].id != id:
			continue
		var next: Dictionary = records[index].duplicate(true)
		next.merge(changes, true)
		if not _valid_row(next) or next.id != id or next.kind != records[index].kind:
			issue = "Check this piece's name, position and dimensions. Tiles must keep their original size."
			return false
		if records[index] == next:
			return true
		var before := _snapshot()
		records[index] = next
		return _commit(before)
	issue = "This piece was removed."
	return false


func reorder(id: String, direction: int) -> bool:
	for index in records.size():
		if records[index].id != id:
			continue
		var target := index + direction
		while target >= 0 and target < records.size():
			if records[target].kind == records[index].kind:
				var before := _snapshot()
				var row: Dictionary = records.pop_at(index)
				records.insert(target, row)
				return _commit(before)
			target += direction
		return false
	return false


func remove(id: String) -> bool:
	var found := item(id)
	if found.is_empty():
		return false
	var before := _snapshot()
	records.erase(found)
	for layer in [board, objects]:
		for at in layer.keys():
			if layer[at] == id:
				layer.erase(at)
	return _commit(before)


func set_tile_size(extent: Vector2i) -> bool:
	if not Artwork.valid_size(extent) or not entries("tile").is_empty():
		issue = "Choose a tile size before adding tiles. Start another collection to use a different size."
		return false
	var before := _snapshot()
	tile_size = extent
	return _commit(before)


func set_board_size(extent: Vector2i) -> bool:
	if extent.x < 1 or extent.y < 1 or extent.x > MAX_BOARD or extent.y > MAX_BOARD:
		return false
	for layer in [board, objects]:
		for at in layer:
			if not Rect2i(Vector2i.ZERO, extent).has_point(at):
				issue = "Erase artwork outside the new test area before making it smaller."
				return false
	var before := _snapshot()
	board_size = extent
	return _commit(before)


func set_notes(title: String, values: Dictionary) -> bool:
	var cleaned := Details.label(title, 100)
	if cleaned.is_empty():
		issue = "Give your collection a name."
		return false
	var before := _snapshot()
	name = cleaned
	notes = clean_notes(values)
	return _commit(before)


static func clean_notes(values: Dictionary) -> Dictionary:
	var result := {}
	for key in NOTE_KEYS:
		var value := Details.label(values.get(key), 360)
		if not value.is_empty():
			result[key] = value
	return result


func begin_board_stroke() -> void:
	if _batch.is_empty():
		_batch = _snapshot()


func finish_board_stroke() -> void:
	if _batch.is_empty():
		return
	var before := _batch
	_batch = {}
	if board != before.board or objects != before.objects:
		_commit(before)


func paint(at: Vector2i, id: String, mode: String, auto_match := false) -> bool:
	issue = ""
	if not Rect2i(Vector2i.ZERO, board_size).has_point(at):
		return false
	var record := item(id)
	var is_object := mode == "object" or mode == "erase_object"
	if mode not in ["erase", "erase_object"] and record.get("kind") != ("object" if is_object else "tile"):
		issue = "Choose a tile or saved object before placing it."
		return false
	if mode == "place" and auto_match:
		var wanted := connections_at(at)
		var chosen := matching_tile(wanted, id)
		if chosen.is_empty():
			var needed := PackedStringArray()
			for side in wanted:
				needed.append(["top", "right", "bottom", "left"][side] + " " + (wanted[side] if not wanted[side].is_empty() else "unmarked"))
			issue = "Missing transition for " + ", ".join(needed) + ". Mark a matching tile or place one by hand."
			return false
		id = chosen
	var standalone := _batch.is_empty()
	if standalone:
		begin_board_stroke()
	var layer := objects if is_object else board
	match mode:
		"erase", "erase_object":
			layer.erase(at)
		"fill":
			_fill(at, id)
		"replace":
			var old: String = board.get(at, "")
			for target in board.keys():
				if board[target] == old:
					board[target] = id
		_:
			layer[at] = id
	if standalone:
		finish_board_stroke()
	return true


func _fill(start: Vector2i, id: String) -> void:
	var old: String = board.get(start, "")
	if old == id:
		return
	var pending: Array[Vector2i] = [start]
	var bounds := Rect2i(Vector2i.ZERO, board_size)
	while not pending.is_empty():
		var at: Vector2i = pending.pop_back()
		if not bounds.has_point(at) or board.get(at, "") != old:
			continue
		board[at] = id
		for offset in NEIGHBORS:
			pending.append(at + offset)


func connections_at(at: Vector2i) -> Dictionary:
	var result := {}
	for side in NEIGHBORS.size():
		var beside := item(board.get(at + NEIGHBORS[side], ""))
		if not beside.is_empty():
			result[side] = beside.edges[(side + 2) % 4]
	return result


func matching_tile(needed: Dictionary, preferred := "") -> String:
	if needed.is_empty():
		return preferred
	var chosen := item(preferred)
	var group: String = chosen.get("tag", "")
	var fallback := ""
	for row in records:
		if row.kind != "tile":
			continue
		var matches := true
		for side in needed:
			if row.edges[side].nocasecmp_to(needed[side]) != 0:
				matches = false
				break
		if not matches:
			continue
		if row.id == preferred:
			return preferred
		if fallback.is_empty() and (group.is_empty() or row.tag.nocasecmp_to(group) == 0):
			fallback = row.id
	return fallback


func conflicts() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	# Index once so testing a broad painted arrangement stays cheap.
	var by_id := {}
	for row in records:
		by_id[row.id] = row
	for at in board:
		var row: Dictionary = by_id[board[at]]
		for side in NEIGHBORS.size():
			var beside: Dictionary = by_id.get(board.get(at + NEIGHBORS[side], ""), {})
			if not beside.is_empty() and row.edges[side].nocasecmp_to(beside.edges[(side + 2) % 4]) != 0:
				result.append(at)
				break
	return result


static func section_checks(sections: Array) -> Dictionary:
	var gaps := 0
	var overlaps := 0
	var neighbors: Array = []
	for index in sections.size():
		var first: Rect2i = sections[index].rect
		for other in range(index + 1, sections.size()):
			var second: Rect2i = sections[other].rect
			if first.intersects(second):
				overlaps += 1
				continue
			var row_overlap := maxi(first.position.y, second.position.y) < mini(first.end.y, second.end.y)
			var col_overlap := maxi(first.position.x, second.position.x) < mini(first.end.x, second.end.x)
			if (row_overlap and (first.end.x == second.position.x or second.end.x == first.position.x)) or (col_overlap and (first.end.y == second.position.y or second.end.y == first.position.y)):
				neighbors.append([sections[index].id, sections[other].id])
	# Measure uncovered space inside the enclosing rectangle by vertical strips.
	if not sections.is_empty():
		var columns: Array[int] = []
		var all: Rect2i = sections[0].rect
		for row in sections:
			columns.append(row.rect.position.x)
			columns.append(row.rect.end.x)
			all = all.merge(row.rect)
		columns.sort()
		for index in range(columns.size() - 1):
			var width := columns[index + 1] - columns[index]
			if width <= 0:
				continue
			var spans: Array[Vector2i] = []
			for row in sections:
				var area: Rect2i = row.rect
				if area.position.x <= columns[index] and area.end.x >= columns[index + 1]:
					spans.append(Vector2i(area.position.y, area.end.y))
			spans.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
			var y := all.position.y
			for span in spans:
				gaps += width * maxi(0, span.x - y)
				y = maxi(y, span.y)
			gaps += width * (all.end.y - y)
	return {"gaps": gaps, "overlaps": overlaps, "neighbors": neighbors}


func _valid_row(row: Dictionary) -> bool:
	if row.kind not in KINDS or not Details.valid_id(row.id) or Details.label(row.name).is_empty() or not Artwork.valid_size(row.size) or not row.art is Art:
		return false
	if not row.rect is Rect2i or not Artwork.valid_size(row.rect.size) or row.rect.position.abs().x > 16384 or row.rect.position.abs().y > 16384:
		return false
	if row.kind == "tile" and row.size != tile_size:
		return false
	if row.edges.size() != 4 or row.clip.size() > MAX_FRAMES or (row.kind != "tile" and not row.clip.is_empty()):
		return false
	for frame in row.clip:
		if not frame.art is Art or frame.ms < 20 or frame.ms > 10000:
			return false
	return row.panel.is_empty() or (row.kind == "picture" and Pixels.valid_borders(row.size, row.panel.get("borders", [])))


func save(file_path: String) -> Error:
	var blobs: Array[PackedByteArray] = []
	var seen := {}
	var drawings: Array[Dictionary] = []
	var packed: Array[Dictionary] = []
	for row in records:
		var copy := row.duplicate()
		copy.size = Details.packed(row.size)
		copy.rect = Pixels.packed_rect(row.rect)
		copy.art = _pack_art(row.art, row.size, seen, drawings, blobs)
		copy.clip = []
		for frame in row.clip:
			copy.clip.append({"art": _pack_art(frame.art, row.size, seen, drawings, blobs), "ms": frame.ms})
		packed.append(copy)
	var sums: Array[String] = []
	for png in blobs:
		sums.append(_sha(png))
	var data := {"version": 1, "name": name, "tile_size": Details.packed(tile_size), "board_size": Details.packed(board_size),
		"board": _pack_board(board), "objects": _pack_board(objects), "notes": notes, "records": packed, "art": drawings, "checksums": sums}
	var header := JSON.stringify(data, "", true, true).to_utf8_buffer()
	if header.size() > MAX_HEADER or _payload_size(blobs) > MAX_BYTES:
		return ERR_INVALID_DATA
	var error := Artwork.write_atomic(file_path, func(file: FileAccess) -> Error:
		file.store_buffer(SIGNATURE.to_ascii_buffer())
		file.store_32(header.size())
		file.store_buffer(header)
		for png in blobs:
			file.store_32(png.size())
			file.store_buffer(png)
			if file.get_error() != OK:
				return file.get_error()
		return file.get_error()
	)
	if error == OK:
		path = file_path
		saved_revision = revision
	return error


static func _pack_art(art: Art, extent: Vector2i, seen: Dictionary, drawings: Array[Dictionary], blobs: Array[PackedByteArray]) -> int:
	var key := "%d/%d/%d" % [art.get_instance_id(), extent.x, extent.y]
	if not seen.has(key):
		seen[key] = drawings.size()
		drawings.append({"size": Details.packed(extent), "data": art.pack(blobs)})
	return seen[key]


static func _payload_size(blobs: Array[PackedByteArray]) -> int:
	var total := 0
	for png in blobs:
		total += png.size()
	return total


static func _pack_board(layer: Dictionary) -> Array:
	var result: Array = []
	for at in layer:
		result.append([at.x, at.y, layer[at]])
	return result


static func _sha(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()


static func read(path_value: String) -> Dictionary:
	var problem := {"error": "This collection is damaged, too large, or uses a file format the studio cannot read."}
	var file := FileAccess.open(path_value, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES + MAX_HEADER + 65536 or file.get_buffer(SIGNATURE.length()).get_string_from_ascii() != SIGNATURE:
		return problem
	var header := file.get_32()
	if header < 2 or header > MAX_HEADER or header > file.get_length() - file.get_position():
		return problem
	var data: Variant = JSON.parse_string(file.get_buffer(header).get_string_from_utf8())
	if not data is Dictionary or data.get("version") != 1 or not Details.valid_pair(data.get("tile_size")) or not Details.valid_pair(data.get("board_size")):
		return problem
	if not data.get("records") is Array or data.records.size() > MAX_RECORDS or not data.get("art") is Array or data.art.size() > MAX_RECORDS + MAX_CLIP_FRAMES:
		return problem
	if not data.get("checksums") is Array or data.checksums.size() > (MAX_RECORDS + MAX_CLIP_FRAMES) * (Artwork.MAX_LAYERS + 1):
		return problem
	var total := 0
	var blobs: Array[PackedByteArray] = []
	for sum in data.checksums:
		if file.get_position() + 4 > file.get_length():
			return problem
		var length := file.get_32()
		total += length
		if length < 1 or length > Art.MAX_BLOB or total > MAX_BYTES or length > file.get_length() - file.get_position() or not Artwork.memory_available(length * 2):
			return problem
		var next := file.get_buffer(length)
		if _sha(next) != sum:
			return problem
		blobs.append(next)
	if file.get_position() != file.get_length():
		return problem
	var drawings: Array[Dictionary] = []
	for entry_value in data.art:
		if not entry_value is Dictionary or not Details.valid_pair(entry_value.get("size")):
			return problem
		var extent := Details.pair(entry_value.size)
		if not Artwork.valid_size(extent):
			return problem
		var picture: Art = Art.unpack(entry_value.get("data"), blobs, extent)
		if not picture:
			return problem
		drawings.append({"size": extent, "art": picture})
	var project = new()
	project.name = Details.label(data.get("name"), 100)
	project.tile_size = Details.pair(data.tile_size)
	project.board_size = Details.pair(data.board_size)
	if project.name.is_empty() or not Artwork.valid_size(project.tile_size) or not Rect2i(Vector2i.ONE, Vector2i.ONE * MAX_BOARD).has_point(project.board_size):
		return problem
	if not data.get("notes") is Dictionary:
		return problem
	project.notes = clean_notes(data.notes)
	var frame_count := 0
	for value in data.records:
		var row := _read_row(value, drawings)
		if row.is_empty() or not project._valid_row(row) or not project.item(row.id).is_empty():
			return problem
		frame_count += row.clip.size()
		if frame_count > MAX_CLIP_FRAMES:
			return problem
		project.records.append(row)
	if not project._read_board(data.get("board"), project.board, "tile") or not project._read_board(data.get("objects"), project.objects, "object"):
		return problem
	project.path = path_value
	return {"project": project}


static func _read_row(value: Variant, drawings: Array[Dictionary]) -> Dictionary:
	if not value is Dictionary or not Details.valid_pair(value.get("size")) or not Details.whole(value.get("art")):
		return {}
	if not value.get("rect") is Array or value.rect.size() != 4 or not value.rect.all(Details.whole):
		return {}
	var extent := Details.pair(value.size)
	var index := int(value.art)
	if index < 0 or index >= drawings.size() or drawings[index].size != extent:
		return {}
	if not value.get("edges") is Array or value.edges.size() != 4 or not value.get("clip") is Array or value.clip.size() > MAX_FRAMES or not value.get("panel") is Dictionary:
		return {}
	var row := entry(Details.label(value.get("kind")), Details.label(value.get("name")), extent, drawings[index].art)
	row.id = Details.label(value.get("id"), 32)
	row.tag = Details.label(value.get("tag"), 80)
	row.description = Details.label(value.get("description"), 500)
	row.rect = Rect2i(int(value.rect[0]), int(value.rect[1]), int(value.rect[2]), int(value.rect[3]))
	row.edges = value.edges.map(func(part: Variant) -> String: return Details.label(part, 60))
	for frame in value.clip:
		if not frame is Dictionary or not Details.whole(frame.get("art")) or not Details.whole(frame.get("ms")):
			return {}
		var selected := int(frame.art)
		if selected < 0 or selected >= drawings.size() or drawings[selected].size != extent:
			return {}
		row.clip.append({"art": drawings[selected].art, "ms": int(frame.ms)})
	if not value.panel.is_empty():
		if not value.panel.get("borders") is Array or not Pixels.valid_borders(extent, value.panel.borders):
			return {}
		row.panel = {"borders": value.panel.borders, "repeat_edges": value.panel.get("repeat_edges") == true, "repeat_center": value.panel.get("repeat_center") == true}
	return row


func _read_board(value: Variant, layer: Dictionary, kind: String) -> bool:
	if not value is Array or value.size() > board_size.x * board_size.y:
		return false
	for cell in value:
		if not cell is Array or cell.size() != 3 or not Details.whole(cell[0]) or not Details.whole(cell[1]) or not cell[2] is String:
			return false
		var at := Vector2i(cell[0], cell[1])
		if not Rect2i(Vector2i.ZERO, board_size).has_point(at) or layer.has(at) or item(cell[2]).get("kind") != kind:
			return false
		layer[at] = cell[2]
	return true
