extends RefCounted

const Art = preload("res://src/animation_art.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Preparation = preload("res://src/character_preparation.gd")
const EXTENSION := "pixelmotion"
const SIGNATURE := "PIXMOT1\n"
const MAX_SEQUENCES := 24
const MAX_FRAMES := 120
const MAX_TOTAL_FRAMES := 720
const MAX_MEMORY := 128 * 1024 * 1024
const MAX_UNDO := 96 * 1024 * 1024
const MAX_HEADER := 8 * 1024 * 1024
const MIN_MS := 10
const MAX_MS := 655350
const DEFAULT_MS := 120
const STARTERS := ["Front", "Right", "Back", "Left"]
const EIGHT := ["Front", "Front right", "Right", "Back right", "Back", "Back left", "Left", "Front left"]
const EASING := ["Steady speed", "Start slowly", "Finish slowly", "Start and finish slowly", "Hold until the next pose"]

var name := "Untitled animation"
var dimensions: Vector2i
var directions: Array[String] = ["Front"]
var sequences: Array[Dictionary] = []
var active := 0
var current := 0
var guides := {}
var master := {}
var directional_masters := {}
var character_name := ""
var preparation := {}
var checklists: Array[Dictionary] = []
var path := ""
var protected_path := ""
var edit_problem := ""
var revision := 0
var saved_revision := -1
var _next_revision := 1
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []


func _init(size_value := Vector2i(64, 64), initial: Art = null) -> void:
	dimensions = size_value
	guides = {"enabled": false, "ground": size_value.y - 1, "origin": Details.packed(size_value / 2), "palette": ""}
	var first := _sequence("First movement", directions[0], "", initial)
	if initial:
		for id in initial.pieces:
			var parent: String = initial.pieces[id].get("attached_to", "")
			if initial.pieces.has(parent) and _safe_parent(first.links, id, parent):
				first.links[id] = parent
	sequences.append(first)


static func _frame(art: Art = null, duration := DEFAULT_MS) -> Dictionary:
	return {"id": Details.new_id(), "art": art if art else Art.blank(), "ms": clampi(duration, MIN_MS, MAX_MS), "poses": {}}


static func _sequence(title: String, direction: String, description: String, art: Art = null) -> Dictionary:
	return {"id": Details.new_id(), "name": title, "direction": direction, "description": description, "frames": [_frame(art)], "links": {}, "loop": true}


func set_loop(value: bool) -> void:
	if sequence().get("loop", true) != value:
		var before := _capture()
		sequence().loop = value
		sequence().erase("plays")
		_apply(before)


func set_play_count(plays: int) -> void:
	var before := _capture()
	sequence().loop = plays != 1
	sequence().plays = clampi(plays, 0, 65536)
	_apply(before)


func set_checklists(value: Array) -> bool:
	var cleaned := Artwork.Checklists.clean(value)
	if JSON.stringify(cleaned).to_utf8_buffer().size() > 20000:
		return false
	if cleaned != checklists:
		var before := _capture()
		checklists = cleaned
		return _apply(before)
	return true


func sequence() -> Dictionary:
	return sequences[active]


func frame() -> Dictionary:
	return sequence().frames[current]


func begin_character(title: String, identity: String) -> void:
	name = Details.label(title, 100)
	character_name = Details.label(identity, 100)
	sequences[0].placeholder = true


func movement_indices() -> Array[int]:
	var indices: Array[int] = []
	for index in sequences.size():
		if not is_placeholder(sequences[index]):
			indices.append(index)
	return indices


static func is_placeholder(movement: Dictionary) -> bool:
	if movement.get("placeholder", false) != true or movement.frames.size() != 1 or not movement.links.is_empty():
		return false
	var first: Dictionary = movement.frames[0]
	var art: Art = first.art
	return first.ms == DEFAULT_MS and first.poses.is_empty() and art.pieces.is_empty() and art.layers == Art.blank().layers


func set_character_details(title: String, identity: String, values: Dictionary) -> bool:
	var next := Preparation.clean(values, dimensions)
	var before := _capture()
	name = Details.label(title, 100)
	character_name = Details.label(identity, 100)
	preparation = next
	if name.is_empty() or character_name.is_empty():
		_restore(before)
		edit_problem = "Enter a project name and a character name."
		return false
	if next.has("ground") and next.has("origin"):
		guides = {"enabled": true, "ground": next.ground, "origin": next.origin, "palette": guides.palette}
	return _apply(before)


func dirty() -> bool:
	return revision != saved_revision


func token() -> Dictionary:
	return {"project": get_instance_id(), "sequence": sequence().id, "frame": frame().id, "revision": revision}


func matches(value: Dictionary) -> bool:
	return token() == value


func locate_target(value: Dictionary) -> Vector2i:
	if value.get("project") != get_instance_id() or value.get("revision") != revision:
		return Vector2i(-1, -1)
	for movement_index in sequences.size():
		var movement := sequences[movement_index]
		if movement.id != value.get("sequence"):
			continue
		for picture_index in movement.frames.size():
			if movement.frames[picture_index].id == value.get("frame"):
				return Vector2i(movement_index, picture_index)
	return Vector2i(-1, -1)


func select_sequence(index: int) -> void:
	active = clampi(index, 0, sequences.size() - 1)
	current = 0


func select_frame(index: int) -> void:
	current = clampi(index, 0, sequence().frames.size() - 1)


func rename(title: String) -> bool:
	title = Details.label(title, 100)
	if title.is_empty() or name == title:
		return false
	var before := _capture()
	name = title
	return _apply(before)


func set_directions(values: Array[String]) -> bool:
	var next: Array[String] = []
	for item in values:
		var caption := Details.label(item, 40)
		if not caption.is_empty() and caption not in next:
			next.append(caption)
	if next.is_empty() or next.size() > 16:
		edit_problem = "Use between one and sixteen named viewing directions."
		return false
	for item in sequences:
		if is_placeholder(item):
			continue
		if item.direction not in next and next.size() < 16:
			next.append(item.direction)
		elif item.direction not in next:
			edit_problem = "Keep directions that are used by a movement."
			return false
	for direction in directional_masters:
		if direction not in next:
			if next.size() >= 16:
				edit_problem = "Keep directions that have an approved reference."
				return false
			next.append(direction)
	if next == directions:
		return true
	var before := _capture()
	directions = next
	if is_placeholder(sequence()):
		sequence().direction = directions[0]
	return _apply(before)


func add_sequence(title: String, direction: String, description: String, copy_current := false, art: Art = null) -> bool:
	if sequences.size() >= MAX_SEQUENCES:
		edit_problem = "This animation has room for up to 24 movements."
		return false
	if direction not in directions or Details.label(title).is_empty():
		edit_problem = "Name this movement and choose a viewing direction."
		return false
	var before := _capture()
	var next := _sequence(Details.label(title), direction, Details.label(description, 500), art)
	if copy_current:
		next.frames = sequence().frames.duplicate(true)
		next.links = sequence().links.duplicate(true)
		for key in ["plan", "requested", "plays", "loop", "rig"]:
			if sequence().has(key):
				next[key] = sequence()[key]
		for item in next.frames:
			item.id = Details.new_id()
	_insert_movement(next)
	current = 0
	return _apply(before)


func describe_sequence(title: String, direction: String, description: String) -> bool:
	if direction not in directions or Details.label(title).is_empty():
		edit_problem = "Name this movement and choose a viewing direction."
		return false
	var before := _capture()
	sequence().name = Details.label(title)
	sequence().direction = direction
	sequence().description = Details.label(description, 500)
	sequence().erase("placeholder")
	return _apply(before)


func set_master(picture: Image, title: String, direction := "", prepared := {}) -> bool:
	if not picture or not Artwork.valid_size(picture.get_size()):
		edit_problem = "Open an approved drawing or picture first."
		return false
	var png := picture.save_png_to_buffer()
	if png.is_empty() or png.size() > Art.MAX_BLOB:
		edit_problem = "This reference needs too much space. Keep a smaller reference copy."
		return false
	var before := _capture()
	var caption := Details.label(title, 100)
	var reference := {"name": caption if not caption.is_empty() else "Approved character", "size": picture.get_size(), "png": png}
	reference.preparation = Preparation.clean(prepared, reference.size)
	if direction.is_empty():
		master = reference
	else:
		if direction not in directions:
			edit_problem = "Add this viewing direction before setting its reference."
			return false
		directional_masters = directional_masters.merged({direction: reference}, true)
	return _apply(before)


func remove_directional_reference(direction: String) -> bool:
	if not directional_masters.has(direction):
		return false
	var before := _capture()
	directional_masters = directional_masters.duplicate()
	directional_masters.erase(direction)
	return _apply(before)


func master_picture(direction := "") -> Image:
	var data: Dictionary = directional_masters.get(direction, master)
	return Artwork.decode_png(data.png, data.size) if not data.is_empty() else null


func expand_canvas(next: Vector2i) -> bool:
	if not Artwork.valid_size(next) or next.x < dimensions.x or next.y < dimensions.y:
		edit_problem = "Choose a larger width or height, from 1 to 4,096 pixels."
		return false
	if next == dimensions:
		return true
	var before := _capture()
	dimensions = next
	return _apply(before)


func append_movement(other, expand := false) -> bool:
	var fits: bool = other.dimensions == dimensions or (expand and other.dimensions.x >= dimensions.x and other.dimensions.y >= dimensions.y)
	if not fits or sequences.size() >= MAX_SEQUENCES:
		edit_problem = "Use the project's finished dimensions and keep fewer than 24 movements."
		return false
	var movement: Dictionary = other.sequence().duplicate(true)
	if movement.direction not in directions and directions.size() >= 16:
		edit_problem = "Choose a direction this project already uses."
		return false
	var before := _capture()
	if expand:
		dimensions = other.dimensions
	if movement.direction not in directions:
		directions.append(movement.direction)
	movement.id = Details.new_id()
	for frame in movement.frames:
		frame.id = Details.new_id()
	_insert_movement(movement)
	current = 0
	return _apply(before)


func _insert_movement(movement: Dictionary) -> void:
	if sequences.size() == 1 and is_placeholder(sequences[0]):
		sequences[0] = movement
		active = 0
	else:
		sequences.insert(active + 1, movement)
		active += 1


static func scale_movements(state: Dictionary, factor: float) -> Dictionary:
	var seen := {}
	var anchor := Details.pair(state.guides.origin)
	var at := Vector2(anchor)
	var total := 0
	for movement in state.sequences:
		if movement.has("rig"):
			return {"error": "Keep the original skeleton with its canvas. Adjust the fitting profile or scale a separate drawing copy."}
		for record in movement.frames:
			var art: Art = record.art
			var key := art.get_instance_id()
			if not seen.has(key):
				var result: Art = art.scaled(factor, anchor, state.dimensions)
				if not result:
					return {"error": "Scaling could cut visible artwork or exceed available memory. Expand the shared space first or choose another scale."}
				seen[key] = result
				total += result.bytes
				if total > MAX_MEMORY:
					return {"error": "The scaled pictures would exceed the project's memory limit."}
			record.art = seen[key]
			for pose in record.poses.values():
				pose.x *= factor
				pose.y *= factor
				pose.pivot = Details.packed(Vector2i((at + (Vector2(Details.pair(pose.pivot)) - at) * factor).round()).clamp(Vector2i.ZERO, state.dimensions - Vector2i.ONE))
	return {"sequences": state.sequences, "factor": factor}


func accept_scale(result: Dictionary) -> bool:
	var before := _capture()
	sequences = result.sequences
	if not character_name.is_empty() and result.has("factor"):
		var picture := master_picture()
		var values := Preparation.measure(picture).merged(preparation, true) if picture else preparation.duplicate()
		for key in ["standing_width", "standing_height"]:
			if values.has(key):
				values[key] = maxi(1, roundi(values[key] * result.factor))
		preparation = Preparation.clean(values.merged({"origin": guides.origin, "ground": guides.ground}, true), dimensions)
	return _apply(before)


func set_movement_plan(plan: String) -> void:
	var before := _capture()
	sequence().plan = Details.label(plan, 3400)
	_apply(before)


func reverse_frames(indices: Array[int]) -> bool:
	var frames: Array = sequence().frames
	var positions: Array[int] = []
	for index in indices:
		if index >= 0 and index < frames.size() and index not in positions:
			positions.append(index)
	if positions.size() < 2:
		edit_problem = "Select at least two pictures to reverse their order."
		return false
	positions.sort()
	var before := _capture()
	for low in positions.size() / 2:
		var high := positions.size() - 1 - low
		var first: Dictionary = frames[positions[low]]
		frames[positions[low]] = frames[positions[high]]
		frames[positions[high]] = first
	return _apply(before)


func reorder_frames(indices: Array[int], insertion: int) -> bool:
	var frames: Array = sequence().frames
	var moved: Array = []
	var remaining: Array = []
	var at := clampi(insertion, 0, frames.size())
	var new_at := at
	for index in frames.size():
		if index in indices:
			moved.append(frames[index])
			if index < at:
				new_at -= 1
		else:
			remaining.append(frames[index])
	if moved.is_empty():
		return false
	for item in moved:
		remaining.insert(new_at, item)
		new_at += 1
	if remaining == frames:
		return false
	var before := _capture()
	current = remaining.find(frame())
	sequence().frames = remaining
	return _apply(before)


static func active_indices(frames: Array) -> Array[int]:
	var result: Array[int] = []
	for index in frames.size():
		if frames[index].get("enabled", true):
			result.append(index)
	return result


func set_frames_enabled(indices: Array[int], enabled: bool) -> bool:
	var frames: Array = sequence().frames
	if not enabled and not active_indices(frames).any(func(index: int) -> bool: return index not in indices):
		edit_problem = "Keep at least one picture enabled so this movement can play."
		return false
	var before := _capture()
	for index in indices:
		if index >= 0 and index < frames.size():
			frames[index].enabled = enabled
	return _apply(before)


func move_sequence(offset: int) -> bool:
	var next := active + offset
	if next < 0 or next >= sequences.size():
		return false
	var before := _capture()
	var item: Dictionary = sequences.pop_at(active)
	sequences.insert(next, item)
	active = next
	return _apply(before)


func delete_sequence() -> bool:
	if sequences.size() <= 1:
		if character_name.is_empty() or is_placeholder(sequence()):
			edit_problem = "Keep at least one movement in this animation."
			return false
		var previous := _capture()
		sequences[0] = _sequence("First movement", directions[0], "")
		sequences[0].placeholder = true
		current = 0
		return _apply(previous)
	var before := _capture()
	sequences.remove_at(active)
	select_sequence(active)
	return _apply(before)


func mirror_sequence(title: String, direction: String) -> bool:
	if sequences.size() >= MAX_SEQUENCES or direction not in directions or Details.label(title).is_empty():
		edit_problem = "Choose a named viewing direction and make room for a movement."
		return false
	var source := sequence()
	var copies := {}
	var result := _sequence(Details.label(title), direction, source.description)
	result.frames.clear()
	result.links = source.links.duplicate()
	for item in source.frames:
		var key: int = item.art.get_instance_id()
		if not copies.has(key):
			var art: Art = item.art.rotated_mirror(dimensions)
			if not art:
				edit_problem = "The studio could not mirror this artwork. Try a smaller movement."
				return false
			copies[key] = art
		var next := _frame(copies[key], item.ms)
		for id in item.poses:
			var pose: Dictionary = item.poses[id].duplicate()
			pose.x = -pose.x
			pose.angle = -pose.angle
			pose.pivot = [dimensions.x - int(pose.pivot[0]) - 1, int(pose.pivot[1])]
			next.poses[id] = pose
		result.frames.append(next)
	var before := _capture()
	sequences.insert(active + 1, result)
	active += 1
	current = 0
	return _apply(before)


func insert_frames(items: Array[Dictionary], at: int) -> bool:
	if items.is_empty() or sequence().frames.size() + items.size() > MAX_FRAMES:
		edit_problem = "A movement can hold up to 120 pictures. Try a separate movement."
		return false
	var before := _capture()
	var frames: Array = sequence().frames
	at = clampi(at, 0, frames.size())
	for item in items:
		var next := _frame(item.art, item.get("ms", DEFAULT_MS))
		next.poses = item.get("poses", {}).duplicate(true)
		if item.has("rig_pose"):
			next.rig_pose = item.rig_pose.duplicate()
		if not item.get("enabled", true):
			next.enabled = false
		frames.insert(at, next)
		at += 1
	current = at - 1
	return _apply(before)


func append_blank(at := -1) -> bool:
	return insert_frames([_frame()], sequence().frames.size() if at < 0 else at)


func copy_frames(indices: Array[int]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in indices:
		if index >= 0 and index < sequence().frames.size():
			result.append(sequence().frames[index].duplicate(true))
	return result


func delete_frames(indices: Array[int]) -> bool:
	var frames: Array = sequence().frames
	var ids := indices.filter(func(index: int) -> bool: return index >= 0 and index < frames.size())
	if ids.is_empty() or not active_indices(frames).any(func(index: int) -> bool: return index not in ids):
		edit_problem = "Keep at least one enabled picture in each movement."
		return false
	var before := _capture()
	ids.sort()
	ids.reverse()
	for index in ids:
		frames.remove_at(index)
	select_frame(current)
	return _apply(before)


func move_frame(offset: int) -> bool:
	var frames: Array = sequence().frames
	var next := current + offset
	if next < 0 or next >= frames.size():
		return false
	var before := _capture()
	var item: Dictionary = frames.pop_at(current)
	frames.insert(next, item)
	current = next
	return _apply(before)


func set_duration(indices: Array[int], duration: int) -> bool:
	var frames: Array = sequence().frames
	var before := _capture()
	for index in indices:
		if index >= 0 and index < frames.size():
			frames[index].ms = clampi(duration, MIN_MS, MAX_MS)
	return _apply(before)


func update_art(replacements: Dictionary, clear_poses := false) -> bool:
	var frames: Array = sequence().frames
	for index in replacements:
		if not index is int or index < 0 or index >= frames.size() or not replacements[index] is Art:
			edit_problem = "A picture changed before its edits could be saved."
			return false
	if replacements.is_empty():
		return false
	var before := _capture()
	for index in replacements:
		frames[index].art = replacements[index]
		frames[index].erase("rig_pose")
		if clear_poses:
			frames[index].poses = {}
		else:
			for id in frames[index].poses.keys():
				if not replacements[index].pieces.has(id):
					frames[index].poses.erase(id)
	return _apply(before)


static func default_pose(info: Dictionary, extent: Vector2i) -> Dictionary:
	return {
		"x": 0.0, "y": 0.0, "angle": 0.0, "width": 1.0, "height": 1.0, "opacity": 1.0,
		"visible": true, "order": 0, "flip_x": false, "flip_y": false,
		"pivot": Details.packed(Details.pair(info.get("pivot"), extent / 2)), "ease": 0,
	}


static func clean_pose(value: Dictionary, extent: Vector2i) -> Dictionary:
	var base := default_pose(value, extent)
	for key in ["x", "y"]:
		base[key] = Details.number(value.get(key), 0, -4096, 4096)
	base.angle = Details.number(value.get("angle"), 0, -720, 720)
	for key in ["width", "height"]:
		base[key] = Details.number(value.get(key), 1, 0.01, 8)
	base.opacity = Details.number(value.get("opacity"), 1, 0, 1)
	base.order = int(Details.number(value.get("order"), 0, -32, 32))
	base.ease = int(Details.number(value.get("ease"), 0, 0, EASING.size() - 1))
	base.visible = value.get("visible", true) == true
	base.flip_x = value.get("flip_x") == true
	base.flip_y = value.get("flip_y") == true
	base.pivot = Details.packed(Details.pair(base.pivot).clamp(Vector2i.ZERO, extent - Vector2i.ONE))
	return base


func set_pose(id: String, pose: Dictionary, indices: Array[int] = []) -> bool:
	if not Details.valid_id(id):
		edit_problem = "Choose a piece to move first."
		return false
	var frames: Array = sequence().frames
	var before := _capture()
	var targets := indices if not indices.is_empty() else [current]
	for index in targets:
		if index >= 0 and index < frames.size() and frames[index].art.pieces.has(id):
			frames[index].poses[id] = clean_pose(pose, dimensions)
	return _apply(before)


func remove_pose(id: String) -> bool:
	if not frame().poses.has(id):
		return false
	var before := _capture()
	frame().poses.erase(id)
	return _apply(before)


static func _safe_parent(links: Dictionary, child: String, parent: String) -> bool:
	var visited := {}
	var next := parent
	while not next.is_empty():
		if child == next or visited.has(next):
			return false
		visited[next] = true
		next = links.get(next, "")
	return true


func connect_pieces(child: String, parent: String) -> bool:
	var pieces: Dictionary = frame().art.pieces
	var links: Dictionary = sequence().links
	if not pieces.has(child) or (not parent.is_empty() and not pieces.has(parent)) or not _safe_parent(links, child, parent):
		edit_problem = "These connections would lead back to the same piece. Choose a different piece to follow."
		return false
	if not parent.is_empty() and not links.has(child) and links.size() >= Artwork.MAX_LAYERS:
		edit_problem = "This movement has reached its connection limit. Remove an unused connection first."
		return false
	var before := _capture()
	if parent.is_empty():
		links.erase(child)
	else:
		links[child] = parent
	return _apply(before)


func set_guides(visible: bool, ground: int, origin: Vector2i, palette: String) -> bool:
	var before := _capture()
	guides = _clean_guides({"enabled": visible, "ground": ground, "origin": Details.packed(origin), "palette": palette}, dimensions)
	if not character_name.is_empty():
		preparation = preparation.merged({"ground": guides.ground, "origin": guides.origin}, true)
	return _apply(before)


static func _clean_guides(values: Dictionary, extent: Vector2i) -> Dictionary:
	return {
		"enabled": values.get("enabled") == true,
		"ground": int(Details.number(values.get("ground"), extent.y - 1, 0, extent.y - 1)),
		"origin": Details.packed(Details.pair(values.get("origin"), extent / 2).clamp(Vector2i.ZERO, extent - Vector2i.ONE)),
		"palette": Details.label(values.get("palette"), 310),
	}


static func playback(frames: Array, index: int, elapsed: float, direction: int, loop: bool, plays_left := 0) -> Dictionary:
	while elapsed >= float(frames[index].ms):
		elapsed -= frames[index].ms
		var next := index + direction
		if next < 0 or next >= frames.size():
			if not loop or plays_left == 1:
				return {"index": index, "elapsed": 0.0, "playing": false, "plays_left": plays_left}
			if plays_left > 1:
				plays_left -= 1
			next = posmod(next, frames.size())
			if plays_left == 0:
				var total := 0
				for item in frames:
					total += item.ms
				elapsed = fmod(elapsed, total)
		index = next
	return {"index": index, "elapsed": elapsed, "playing": true, "plays_left": plays_left}


func _capture() -> Dictionary:
	return {"name": name, "active": active, "current": current, "sequences": sequences.duplicate(true), "directions": directions.duplicate(), "guides": guides.duplicate(), "revision": revision, "checklists": checklists, "master": master, "directional_masters": directional_masters, "dimensions": dimensions, "character_name": character_name, "preparation": preparation}


func snapshot() -> Dictionary:
	return _capture()


func _restore(state: Dictionary) -> void:
	name = state.name
	active = state.active
	current = state.current
	sequences = state.sequences
	directions = state.directions
	guides = state.guides
	master = state.get("master", {})
	directional_masters = state.get("directional_masters", {})
	character_name = state.get("character_name", "")
	preparation = state.get("preparation", {})
	dimensions = state.dimensions
	checklists = state.checklists
	revision = state.revision


static func _entries(movements: Array) -> Dictionary:
	var data := {}
	for movement in movements:
		if movement.has("rig"):
			data["rig-" + movement.id] = movement.rig.size()
		for item in movement.frames:
			data[item.art.get_instance_id()] = item.art.bytes
	return data


func resident_bytes() -> int:
	var bytes: int = master.get("png", PackedByteArray()).size()
	for reference in directional_masters.values():
		bytes += reference.png.size()
	for value in _entries(sequences).values():
		bytes += value
	return bytes


func _history_bytes() -> int:
	var seen := _entries(sequences)
	var masters: Array[Dictionary] = [master]
	masters.append_array(directional_masters.values())
	var bytes := 0
	for stack in [_undo, _redo]:
		for state in stack:
			var reference: Dictionary = state.get("master", {})
			if not reference.is_empty() and reference not in masters:
				masters.append(reference)
				bytes += reference.png.size()
			for saved in state.get("directional_masters", {}).values():
				if saved not in masters:
					masters.append(saved)
					bytes += saved.png.size()
			var entries := _entries(state.sequences)
			for id in entries:
				if not seen.has(id):
					seen[id] = entries[id]
					bytes += entries[id]
	return bytes


func _trim() -> void:
	while _undo.size() + _redo.size() > 30 or _history_bytes() > MAX_UNDO:
		if not _undo.is_empty():
			_undo.pop_front()
		else:
			_redo.pop_front()


func _apply(before: Dictionary) -> bool:
	edit_problem = ""
	var number := 0
	for item in sequences:
		number += item.frames.size()
	if number > MAX_TOTAL_FRAMES or resident_bytes() > MAX_MEMORY:
		_restore(before)
		edit_problem = "This animation has reached its picture or memory limit. Split it into two projects or use smaller artwork."
		return false
	_undo.append(before)
	_redo.clear()
	revision = _next_revision
	_next_revision += 1
	_trim()
	return true


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> bool:
	if not can_undo():
		return false
	_redo.append(_capture())
	_restore(_undo.pop_back())
	_trim()
	return true


func redo() -> bool:
	if not can_redo():
		return false
	_undo.append(_capture())
	_restore(_redo.pop_back())
	_trim()
	return true


func variation():
	var other = new(dimensions)
	other._restore(_capture())
	other.name = (name + " copy").left(100)
	other.protected_path = path if not path.is_empty() else protected_path
	other._next_revision = revision + 1
	return other


func save(file_path: String) -> Error:
	var blobs: Array[PackedByteArray] = []
	var drawings: Array[Dictionary] = []
	var seen := {}
	var entries: Array[Dictionary] = []
	for movement in sequences:
		var packed := movement.duplicate()
		if movement.has("rig"):
			packed.rig = blobs.size()
			blobs.append(movement.rig)
		var frames: Array[Dictionary] = []
		for item in movement.frames:
			var id: int = item.art.get_instance_id()
			if not seen.has(id):
				seen[id] = drawings.size()
				drawings.append(item.art.pack(blobs))
			var next: Dictionary = item.duplicate()
			next.art = seen[id]
			frames.append(next)
		packed.frames = frames
		entries.append(packed)
	var master_record := {}
	if not master.is_empty():
		master_record = {"name": master.name, "size": Details.packed(master.size), "index": blobs.size(), "preparation": master.get("preparation", {})}
		blobs.append(master.png)
	var directional_records := {}
	for direction in directional_masters:
		var data: Dictionary = directional_masters[direction]
		directional_records[direction] = {"name": data.name, "size": Details.packed(data.size), "index": blobs.size(), "preparation": data.get("preparation", {})}
		blobs.append(data.png)
	var checksums: Array[String] = []
	for image in blobs:
		checksums.append(_checksum(image))
	var metadata := {"version": 1, "name": name, "size": Details.packed(dimensions), "directions": directions, "sequences": entries, "art": drawings, "guides": guides, "active": active, "current": current, "blobs": blobs.size(), "checksums": checksums}
	if not checklists.is_empty():
		metadata.checklists = checklists
	if not master_record.is_empty():
		metadata.master = master_record
	if not character_name.is_empty() or not preparation.is_empty():
		metadata.character_name = character_name
		metadata.preparation = preparation
	if not directional_records.is_empty():
		metadata.directional_masters = directional_records
	var header := JSON.stringify(metadata, "", true, true).to_utf8_buffer()
	if header.size() > MAX_HEADER:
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


static func load_file(file_path: String) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	var problem := {"error": "This animation file is incomplete, too large, or uses a format this studio cannot open."}
	if not file or file.get_length() > MAX_MEMORY + MAX_HEADER + 131072 or file.get_buffer(SIGNATURE.length()).get_string_from_ascii() != SIGNATURE:
		return problem
	var count := file.get_32()
	if count < 2 or count > MAX_HEADER or file.get_position() + count > file.get_length():
		return problem
	var data: Variant = JSON.parse_string(file.get_buffer(count).get_string_from_utf8())
	if not data is Dictionary or data.get("version") != 1 or not Details.valid_pair(data.get("size")):
		return problem
	var extent := Details.pair(data.size)
	if not Artwork.valid_size(extent) or not data.get("art") is Array or data.art.size() > MAX_TOTAL_FRAMES or not data.get("sequences") is Array or data.sequences.is_empty() or data.sequences.size() > MAX_SEQUENCES:
		return problem
	if not Details.whole(data.get("blobs")) or data.blobs < 0 or data.blobs > MAX_TOTAL_FRAMES * (Artwork.MAX_LAYERS + 1) + 17 or not data.get("checksums") is Array or data.checksums.size() != int(data.blobs):
		return problem
	var blobs: Array[PackedByteArray] = []
	var total := 0
	for index in int(data.blobs):
		if file.get_position() + 4 > file.get_length():
			return problem
		var length := file.get_32()
		total += length
		if length <= 0 or length > Art.MAX_BLOB or total > MAX_MEMORY or file.get_position() + length > file.get_length() or not Artwork.memory_available(length * 2):
			return problem
		var png := file.get_buffer(length)
		if _checksum(png) != data.checksums[index]:
			return problem
		blobs.append(png)
	if file.get_position() != file.get_length():
		return problem
	var drawings: Array[Art] = []
	for encoded in data.art:
		var art: Art = Art.unpack(encoded, blobs, extent)
		if not art:
			return problem
		drawings.append(art)
	var project = new(extent)
	project.checklists = Artwork.Checklists.clean(data.get("checklists", []))
	project.name = Details.label(data.get("name"), 100)
	project.character_name = Details.label(data.get("character_name"), 100)
	project.preparation = Preparation.clean(data.get("preparation", {}), extent)
	project.directions = _read_directions(data.get("directions"))
	project.guides = _clean_guides(data.guides if data.get("guides") is Dictionary else {}, extent)
	if data.has("master"):
		var reference: Variant = data.master
		if not reference is Dictionary or not Details.valid_pair(reference.get("size")) or not Details.whole(reference.get("index")) or reference.index < 0 or reference.index >= blobs.size():
			return problem
		var reference_size := Details.pair(reference.size)
		var reference_name := Details.label(reference.get("name"), 100)
		var png := blobs[int(reference.index)]
		if reference_name.is_empty() or not Artwork.decode_png(png, reference_size):
			return problem
		project.master = {"name": reference_name, "size": reference_size, "png": png, "preparation": Preparation.clean(reference.get("preparation", {}), reference_size)}
	var directional: Variant = data.get("directional_masters", {})
	if not directional is Dictionary or directional.size() > 16:
		return problem
	for direction in directional:
		var reference: Variant = directional[direction]
		if direction not in project.directions or not reference is Dictionary or not Details.valid_pair(reference.get("size")) or not Details.whole(reference.get("index")) or reference.index < 0 or reference.index >= blobs.size():
			return problem
		var reference_size := Details.pair(reference.size)
		var caption := Details.label(reference.get("name"), 100)
		var picture := blobs[int(reference.index)]
		if caption.is_empty() or not Artwork.decode_png(picture, reference_size):
			return problem
		project.directional_masters[direction] = {"name": caption, "size": reference_size, "png": picture, "preparation": Preparation.clean(reference.get("preparation", {}), reference_size)}
	if project.name.is_empty() or project.directions.is_empty():
		return problem
	project.sequences.clear()
	var ids := {}
	var total_frames := 0
	for item in data.sequences:
		if not item is Dictionary or not Details.valid_id(item.get("id")) or ids.has(item.id) or Details.label(item.get("name")).is_empty() or item.get("direction") not in project.directions:
			return problem
		if not item.get("frames") is Array or item.frames.is_empty() or item.frames.size() > MAX_FRAMES or not item.get("links") is Dictionary:
			return problem
		ids[item.id] = true
		total_frames += item.frames.size()
		if total_frames > MAX_TOTAL_FRAMES or item.links.size() > Artwork.MAX_LAYERS:
			return problem
		var next := {"id": item.id, "name": Details.label(item.name), "direction": item.direction, "description": Details.label(item.get("description"), 500), "links": {}, "frames": [], "loop": item.get("loop", true) != false}
		if item.has("rig"):
			if not Details.whole(item.rig) or item.rig < 0 or item.rig >= blobs.size():
				return problem
			next.rig = blobs[int(item.rig)]
		if item.get("plan") is String:
			next.plan = Details.label(item.plan, 3400)
		if item.get("requested") is Dictionary and JSON.stringify(item.requested).length() < 12000:
			next.requested = item.requested
		if item.get("placeholder", false) == true and data.sequences.size() == 1 and not project.character_name.is_empty():
			next.placeholder = true
		if Details.whole(item.get("plays")) and item.plays >= 0 and item.plays <= 65536:
			next.plays = int(item.plays)
			next.loop = item.plays != 1
		for child in item.links:
			var parent: Variant = item.links[child]
			if not Details.valid_id(child) or not Details.valid_id(parent) or not _safe_parent(next.links, child, parent):
				return problem
			next.links[child] = parent
		for record in item.frames:
			if not record is Dictionary or not Details.valid_id(record.get("id")) or ids.has(record.id) or not Details.whole(record.get("art")) or not Details.whole(record.get("ms")):
				return problem
			var index := int(record.art)
			if index < 0 or index >= drawings.size() or not record.get("poses") is Dictionary or record.poses.size() > Artwork.MAX_LAYERS:
				return problem
			ids[record.id] = true
			var frame_value := {"id": record.id, "art": drawings[index], "ms": clampi(int(record.ms), MIN_MS, MAX_MS), "poses": {}}
			if record.has("rig_pose") and next.has("rig"):
				if not record.rig_pose is Dictionary or record.rig_pose.size() > 104:
					return problem
				frame_value.rig_pose = {}
				for key in record.rig_pose:
					if key.length() > 80:
						return problem
					frame_value.rig_pose[key] = Details.number(record.rig_pose[key], 0, -180, 180)
			if record.get("enabled", true) == false:
				frame_value.enabled = false
			for id in record.poses:
				if not Details.valid_id(id) or not drawings[index].pieces.has(id) or not record.poses[id] is Dictionary:
					return problem
				frame_value.poses[id] = clean_pose(record.poses[id], extent)
			next.frames.append(frame_value)
		if active_indices(next.frames).is_empty():
			return problem
		project.sequences.append(next)
	if project.resident_bytes() > MAX_MEMORY:
		return problem
	project.select_sequence(int(Details.number(data.get("active"), 0, 0, project.sequences.size() - 1)))
	project.select_frame(int(Details.number(data.get("current"), 0, 0, project.sequence().frames.size() - 1)))
	project.saved_revision = 0
	project.path = file_path
	return {"project": project}


static func _read_directions(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array and value.size() <= 16:
		for entry in value:
			var name_value := Details.label(entry, 40)
			if not name_value.is_empty() and name_value not in result:
				result.append(name_value)
	return result


static func _checksum(value: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(value)
	return hash.finish().hex_encode()
