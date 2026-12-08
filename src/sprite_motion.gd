extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Selection = preload("res://src/art_selection.gd")
const Pieces = preload("res://src/component_art.gd")
const Details = preload("res://src/component_details.gd")
const Art = preload("res://src/animation_art.gd")
const Motion = preload("res://src/animation_project.gd")

const PATTERNS := ["Build my own poses", "Swing two parts like legs", "Open on a hinge", "Turn around a point", "Grow and shrink", "Rise and fall", "Fade in and out", "Move across the drawing"]


static func identify_layers(drawing: Artwork) -> void:
	for layer in drawing.layers:
		if not layer.has("prep_id"):
			layer.prep_id = Details.new_id()


static func separate(source: Artwork, layer: int, area: Selection, title: String) -> Dictionary:
	if not area or layer < 0 or layer >= source.layers.size():
		return {"error": "Choose a layer and mark the pixels to separate first."}
	if source.layers.size() >= Artwork.MAX_LAYERS:
		return {"error": "This drawing already has the maximum number of layers. Try an editable copy with fewer layers."}
	var cut := Pieces.extract(source, [layer], area, true)
	if cut.has("error"):
		return cut
	var draft: Artwork = source.copy_for_variation(true)
	if not draft:
		return {"error": "There is not enough memory to keep a separate copy of this drawing."}
	draft.selected = layer
	var previous := draft.layers[layer]
	previous.locked = false
	var problem := draft.clear_piece(area)
	previous.locked = source.layers[layer].locked
	if not problem.is_empty():
		return {"error": problem}
	var piece: Dictionary = cut.document.layers[0]
	problem = draft.add_piece(piece.image, cut.frame.position + piece.offset, title, piece.opacity, true)
	if not problem.is_empty():
		return {"error": problem}
	draft.layers[draft.selected].visible = piece.visible
	identify_layers(draft)
	draft._undo.clear()
	draft._redo.clear()
	return {"drawing": draft}


static func build(drawing: Artwork, settings: Dictionary) -> Dictionary:
	var pattern: int = settings.pattern
	var count: int = settings.count
	if count < 2 or count > Motion.MAX_FRAMES:
		return {"error": "Choose between 2 and %d pictures." % Motion.MAX_FRAMES}
	var captured := Art.capture(drawing)
	if captured.has("error"):
		return captured
	var art: Art = captured.art
	var pivots: Dictionary = settings.get("pivots", {})
	for index in pivots:
		if index >= 0 and index < art.layers.size():
			art.pieces[art.layers[index].group].pivot = Details.packed(pivots[index])
	var main: int = settings.main
	var alternate: int = settings.alternate
	if pattern != 0 and (main < 0 or main >= art.layers.size() or not art.layers[main].visible or art.layers[main].png.is_empty()):
		return {"error": "Choose a visible piece with painted pixels to move."}
	if pattern == 1 and (alternate == main or alternate < 0 or alternate >= art.layers.size() or art.layers[alternate].group == art.layers[main].group or art.layers[alternate].png.is_empty() or not art.layers[alternate].visible):
		return {"error": "Choose a second visible moving piece. For walking, put the two legs on their own layers, separate from the body."}
	var project := Motion.new(drawing.dimensions, art)
	var direction := str(settings.direction).strip_edges().left(60)
	if direction.is_empty():
		direction = "Front"
	var title := str(settings.title).strip_edges().left(80)
	if title.is_empty():
		title = "First movement"
	project.name = (drawing.title + " animation").left(100)
	project.set_directions([direction])
	project.describe_sequence(title, direction, settings.description)
	project.set_loop(settings.get("loop", true))
	project.checklists.assign(drawing.checklists.duplicate(true))
	project.set_guides(true, settings.ground, Vector2i(drawing.dimensions.x / 2, settings.ground), "")
	var additional: Array[Dictionary] = []
	for index in range(1, count):
		additional.append({"art": art, "ms": settings.ms})
	if not project.insert_frames(additional, 1):
		return {"error": project.edit_problem}
	project.set_duration([0], settings.ms)
	if pattern != 0:
		var id: String = art.layers[main].group
		var pivot_value: Vector2i = settings.get("pivot", Details.pair(art.pieces[id].pivot))
		var base := Motion.default_pose(art.pieces[id], drawing.dimensions)
		base.pivot = Details.packed(pivot_value)
		var amount: float = settings.amount
		var cycles: int = settings.cycles
		if pattern == 1:
			var second: String = art.layers[alternate].group
			var other := Motion.default_pose(art.pieces[second], drawing.dimensions)
			other.pivot = Details.packed(settings.get("second_pivot", Details.pair(art.pieces[second].pivot)))
			_keys(project, second, other, pattern, -amount, count, cycles)
		_keys(project, id, base, pattern, amount, count, cycles, settings.get("return_home", true))
	project.select_frame(0)
	return {"project": project}


static func _keys(project: Motion, id: String, base: Dictionary, pattern: int, amount: float, count: int, cycles: int, return_home := true) -> void:
	var loop_motion := (pattern != 2 or return_home) and pattern != 7
	var steps := mini(maxi(2, cycles * (4 if pattern == 1 else 2)), count - 1) if loop_motion else 1
	for key in steps + 1:
		var pose := base.duplicate()
		var frame := roundi(float(key * (count - 1)) / steps)
		var ratio := float(key) / steps
		var half_wave := (1.0 - cos(TAU * cycles * ratio)) * 0.5
		# Two pictures can show opposite extremes of a cycle.
		if steps == 1 and loop_motion:
			half_wave = ratio
		match pattern:
			1: pose.angle = amount * (cos(TAU * cycles * ratio) if steps > 1 else 1.0 - 2.0 * ratio)
			2: pose.angle = amount * (half_wave if return_home else ratio)
			3: pose.angle = clampf(amount, -720.0, 720.0) * ratio
			4:
				pose.width = maxf(0.1, 1.0 + amount * 0.01 * half_wave)
				pose.height = pose.width
			5: pose.y = -amount * half_wave
			6: pose.opacity = clampf(1.0 - absf(amount) * 0.01 * half_wave, 0.0, 1.0)
			7: pose.x = amount * ratio
		pose.ease = 0 if pattern == 3 else 3
		project.set_pose(id, pose, [frame])
