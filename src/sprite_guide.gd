extends VBoxContainer

const UI = preload("res://src/studio_style.gd")
const Artwork = preload("res://src/artwork.gd")
const Files = preload("res://src/library_files.gd")
const Pieces = preload("res://src/component_art.gd")
const Select = preload("res://src/art_selection.gd")
const Preview = preload("res://src/assisted_preview.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Dialogs = preload("res://src/assisted_dialogs.gd")
const Details = preload("res://src/component_details.gd")
const Builder = preload("res://src/sprite_motion.gd")
const STAGES := ["Choose artwork", "Prepare artwork", "Choose movement", "Separate and connect", "Review and animate"]

var studio: Control
var drawing: Artwork
var original: Artwork
var animation: Motion
var stage := 0
var source_path := ""
var movement := ""
var description := ""
var direction := "Front"
var pattern := 0
var main_piece := 0
var second_piece := 0
var pivots := {}
var links := {}
var _undo_preparation: Array[Dictionary] = []
var _redo_preparation: Array[Dictionary] = []
var _new_part: LineEdit
var _camera_scale := 0.0
var _camera_center := Vector2(0.5, 0.5)
var _show_links := true
var frames := 9
var duration := 110
var extent := 25.0
var cycles := 1
var ground := 0
var cycling := true
var return_home := true
var plan: Array[String] = []
var _plan_index := -1
var _scroll: ScrollContainer
var _body: VBoxContainer
var _step: Label
var _note: Label
var _preview: Preview
var _back: Button
var _next: Button
var _selection: Select
var _pick_mode := "box"
var _preview_seek: HSlider
var _preview_play: Button
var _preview_elapsed := 0.0
var _preview_index := 0
var _preview_cache := {}
var _last_recipe := {}
var draft_changed := false


func _ready() -> void:
	set_process(false)
	var header := UI.row(self, 9)
	header.add_child(UI.label("Turn a picture into an animated sprite", 23, UI.TEXT, "heading"))
	UI.spacer(header)
	header.add_child(UI.button("Animation Studio", "Return to your full animation workspace.", studio._show_workspace.bind("Animation Studio")))
	_step = UI.label("", 15, UI.ACCENT)
	add_child(_step)
	_scroll = ScrollContainer.new()
	_scroll.name = "SpriteGuideScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)
	_body = UI.column(UI.margin(_scroll, 10, 6, 12, 6), 9)
	_body.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note = UI.wrapped("", 13)
	add_child(_note)
	var footer := UI.row(self, 7)
	_back = UI.button("Back", "Keep this draft and go back one step.", go.bind(-1))
	footer.add_child(_back)
	UI.spacer(footer)
	_next = UI.button("Next", "Continue with this draft.", go.bind(1), "primary")
	footer.add_child(_next)
	show_step()


func use_picture(image: Image, title: String, path := "") -> void:
	if not image or not Artwork.valid_size(image.get_size()) or not Artwork.memory_available(Artwork.pixel_bytes(image.get_size()) * 3):
		_note.text = "This picture could not be copied. Try a picture up to 4,096 pixels on each side or close another app."
		return
	var source := Artwork.new(image.get_size())
	source.layers = [Artwork.make_layer("Starting picture", image)]
	source.title = title
	source.protected_path = path
	use_drawing(source)


func use_drawing(source: Artwork) -> void:
	protect(_install_source.bind(source))


func protect(proceed: Callable) -> void:
	if draft_changed:
		studio._confirm_changes("Sprite preparation", _save_preparation.bind(proceed), proceed, true)
	else:
		proceed.call()


func _save_preparation(proceed: Callable) -> void:
	studio._choose_file("Save prepared artwork", studio.ART_FILTER, FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		if path.get_extension().to_lower() != "pixelstudio" or studio._same_path(path, source_path) or drawing.protected_images.any(func(file: String) -> bool: return studio._same_path(file, path)):
			studio._report_problem("Choose a new file name", "Save the prepared drawing as a separate editable artwork file.")
			return
		drawing.sprite_preparation = {}
		for index in drawing.layers.size():
			var parent: int = links.get(index, -1)
			if pivots.has(index) or parent >= 0:
				drawing.sprite_preparation[drawing.layers[index].prep_id] = {"pivot": Details.packed(pivots[index]) if pivots.has(index) else [], "parent": drawing.layers[parent].prep_id if parent >= 0 else ""}
		if drawing.save_project(path) != OK:
			studio._report_problem("Could not save prepared artwork", "Check available space and choose a writable folder.")
			return
		drawing.mark_saved(path)
		studio._remember(path, drawing.title, "Drawing")
		draft_changed = false
		proceed.call()
	, studio._file_stem(drawing.title) + "-prepared.pixelstudio", null, {"preview": studio.Browser.drawing_preview(drawing), "protected": [source_path] + drawing.protected_images})


func _install_source(source: Artwork) -> void:
	var copy: Artwork = source.copy_for_variation(true)
	if not copy:
		_note.text = "This drawing needs more memory for a separate editable copy."
		return
	copy.mark_clean()
	drawing = copy
	original = source
	Builder.identify_layers(drawing)
	_undo_preparation.clear()
	_redo_preparation.clear()
	_camera_scale = 0.0
	_camera_center = Vector2(0.5, 0.5)
	animation = null
	source_path = source.path if not source.path.is_empty() else source.protected_path
	main_piece = drawing.selected
	second_piece = mini(main_piece + 1, drawing.layers.size() - 1)
	pivots.clear()
	links.clear()
	var ids := {}
	for index in drawing.layers.size():
		ids[drawing.layers[index].prep_id] = index
	for id in drawing.sprite_preparation:
		var note: Dictionary = drawing.sprite_preparation[id]
		if ids.has(id) and Details.valid_pair(note.get("pivot")):
			pivots[ids[id]] = Details.pair(note.pivot)
		if ids.has(id) and ids.has(note.get("parent", "")) and note.parent != id:
			links[ids[id]] = ids[note.parent]
	ground = drawing.dimensions.y - 1
	stage = 1
	draft_changed = false
	show_step()


func read_source(path: String) -> void:
	var opened := Files.open_artwork(path)
	if opened.has("document"):
		use_drawing(opened.document)
	elif opened.has("image"):
		use_picture(opened.image, path.get_file().get_basename(), path)
	elif opened.has("motion"):
		var source: Artwork = opened.motion.frame().art.restore(opened.motion.dimensions)
		if source:
			source.protected_path = path
			use_drawing(source)
	else:
		_note.text = opened.get("error", "Open a drawing, picture, reusable piece, character, or animation picture.")


func go(delta: int) -> void:
	if delta > 0 and not drawing:
		_note.text = "Choose a picture or drawing before continuing."
		return
	stage = clampi(stage + delta, 0, STAGES.size() - 1)
	show_step()


func show_step() -> void:
	_pause_preview()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_scroll.set_deferred("scroll_vertical", 0)
	_step.text = "%d of %d · %s" % [stage + 1, STAGES.size(), STAGES[stage]]
	_note.text = ""
	_back.disabled = stage == 0
	_next.visible = stage < STAGES.size() - 1
	match stage:
		0: _sources()
		1: _prepare()
		2: _movement()
		3: _parts()
		4: _review()


func _sources() -> void:
	_body.add_child(UI.wrapped("Start with any subject. The animation uses a separate copy so the source can stay as it is.", 15))
	var row := UI.row(_body, 6)
	row.add_child(UI.button("Open a picture or editable artwork", "Choose a photo, drawing, reusable piece, assembly, character, or animation.", func() -> void:
		studio._choose_file("Choose starting artwork", "*.png,*.jpg,*.jpeg ; Pictures\n*.pixelstudio,*.pixelpiece,*.pixelassembly,*.pixelcharacter,*.pixelbuild,*.pixelmotion ; Editable artwork", FileDialog.FILE_MODE_OPEN_FILE, read_source)
	, "primary"))
	if studio.document:
		row.add_child(UI.button("Use my open drawing", "Copy all layers and connected pieces from your drawing.", func() -> void: use_drawing(studio.document)))
	row.add_child(UI.button("Use reusable artwork", "Choose from your local artwork shelf.", func() -> void: studio._components.browse("sprite")))
	_body.add_child(UI.button("Use a picture from Create Artwork", "Choose a converted or AI result, then use its Animate this result action.", studio._show_workspace.bind("Create Artwork")))
	if drawing:
		_body.add_child(UI.label("Current starting artwork · " + drawing.title, 15))
		_make_preview(Pieces.thumbnail(drawing, 420))


func _prepare() -> void:
	_body.add_child(UI.wrapped("All animation pictures use the same drawing space. Leave room around a moving hand, lid, or tail. A checkerboard marks clear areas.", 15))
	_body.add_child(UI.label("%s · %d × %d pixels · %d layers" % [drawing.title, drawing.dimensions.x, drawing.dimensions.y, drawing.layers.size()], 14))
	var row := UI.row(_body, 8)
	if original:
		var before := UI.column(row)
		before.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		before.add_child(UI.label("Original", 13, UI.MUTED))
		before.add_child(UI.art_preview(Pieces.thumbnail(original, 420), Vector2(290, 185)))
	var after := UI.column(row)
	after.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	after.add_child(UI.label("Working artwork", 13, UI.MUTED))
	after.add_child(UI.art_preview(Pieces.thumbnail(drawing, 420), Vector2(290, 185)))
	var actions := UI.row(_body, 6)
	actions.add_child(UI.button("Clean up or crop a copy", "Use selection, erasing, reference, drawing-space changes, or background removal.", _open_editor))
	actions.add_child(UI.button("Compare pixel-art conversion", "Open the local converter with a separate reference picture.", func() -> void:
		if Artwork.memory_available(Artwork.pixel_bytes(drawing.dimensions) * 3):
			studio._assisted.set_source(drawing.composite(), drawing.title, source_path)
			studio._show_conversion()
		else:
			_note.text = "There is not enough memory for a full-size conversion preview. Try a smaller drawing copy."
	))
	_body.add_child(UI.wrapped("Use the editor's Return to sprite guide button after cleanup. In Create Artwork, select Animate this result to start again with an accepted conversion. Paint any detail you need to reveal when a piece moves.", 13))


func _open_editor() -> void:
	var copy: Artwork = drawing.copy_for_variation(true)
	if not copy:
		_note.text = "There is not enough room in memory for an editable copy."
		return
	copy.mark_clean()
	studio._edit_sprite_copy(copy)


func take_edits(value: Artwork) -> void:
	_keep_preparation(value)
	ground = mini(ground, value.dimensions.y - 1)
	draft_changed = draft_changed or value.is_dirty()
	show_step()


func _movement() -> void:
	_body.add_child(UI.wrapped("Describe what happens first and what changes. A picture of a chest can open, a logo can shine, and a creature can do any invented movement.", 15))
	_line("Movement name", movement, 80, func(value: String) -> void: movement = value)
	_line("Viewing direction", direction, 60, func(value: String) -> void: direction = value)
	var idea := TextEdit.new()
	idea.name = "SpriteMovementIdea"
	idea.placeholder_text = "An idea in your own words"
	idea.text = description
	idea.custom_minimum_size.y = 78
	idea.text_changed.connect(func() -> void: description = idea.text.left(500))
	_body.add_child(idea)
	_body.add_child(UI.wrapped("Ideas to try include walking, breathing, jumping, flying, swimming, turning, changing shape, or moving in a way you invent.", 13))
	_choice(_body, "Starting motion", Builder.PATTERNS, pattern, func(value: int) -> void: pattern = value)
	_body.add_child(UI.wrapped("The starting motion moves the parts you choose. Your description names and explains the idea. To have AI interpret it, choose Create an animation with AI.", 13))
	_body.add_child(UI.button("Create an animation with AI", "Use the source artwork and ask a compatible provider for the whole movement.", func() -> void:
		if Artwork.memory_available(Artwork.pixel_bytes(drawing.dimensions) * 3):
			studio._open_ai_animation()
			studio._assisted.set_source(drawing.composite(), drawing.title, source_path)
			studio._assisted._prompt.text = description
			studio._assisted._creation.direction.text = direction
	))


func _parts() -> void:
	_body.add_child(UI.wrapped("Choose a layer, mark the part, then separate it. Choose where it turns. Use the mouse wheel or the zoom buttons to inspect small parts.", 14))
	var layers: Array[String] = []
	for layer in drawing.layers:
		layers.append(layer.name)
	var work := UI.row(_body, 9)
	var canvas := UI.column(work, 4)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var zoom := UI.row(canvas, 4)
	for item in [["−", 0.8, 0.0], ["+", 1.25, 0.0], ["Fit", 0.0, 0.0], ["Actual pixels", 0.0, 1.0]]:
		zoom.add_child(UI.button(item[0], "Change the view without resizing the artwork.", _zoom_piece.bind(item[1], item[2])))
	zoom.add_child(UI.button("Pan", "Drag the picture to move the view.", _mode.bind("pan")))
	var lines := CheckButton.new()
	lines.text = "Connections"
	lines.button_pressed = _show_links
	lines.toggled.connect(func(value: bool) -> void:
		_show_links = value
		_mark_parts()
	)
	zoom.add_child(lines)
	var sidebar := ScrollContainer.new()
	sidebar.custom_minimum_size.x = 240
	sidebar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	work.add_child(sidebar)
	var controls := UI.column(sidebar, 4)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice(controls, "Selected artwork part", layers, main_piece, _choose_main)
	if pattern == 1:
		_choice(controls, "Other moving piece", layers, second_piece, func(index: int) -> void: second_piece = index)
	var can_preview := Artwork.memory_available(Artwork.pixel_bytes(drawing.dimensions) * 5)
	_preview = Preview.new()
	_preview.name = "SpritePicture"
	_preview.custom_minimum_size.y = maxf(310.0, studio.size.y * 0.58)
	canvas.add_child(_preview)
	_preview.show_picture(drawing.composite() if can_preview else null)
	if not can_preview:
		_note.text = "The full picture needs too much memory here. Use the drawing editor to separate pixels, then return."
	_preview.inspectable = true
	_preview.allow_selection = true
	_preview.camera(_camera_scale, _camera_center)
	_preview.camera_moved.connect(func(scale: float, center: Vector2) -> void:
		_camera_scale = scale
		_camera_center = center.clamp(Vector2.ZERO, Vector2.ONE)
		_preview.camera(scale, _camera_center)
	)
	_preview.point_picked.connect(_point)
	_selection = null
	_preview.selection_changed.connect(func(area: Rect2i) -> void: _selection = Select.rectangle(area))
	_preview.contour_changed.connect(func(points: PackedVector2Array) -> void: _selection = Select.polygon(points, Rect2i(Vector2i.ZERO, drawing.dimensions)))
	var tools := HFlowContainer.new()
	controls.add_child(tools)
	tools.add_child(UI.button("Box", "Drag a rectangle around the part.", _mode.bind("box")))
	tools.add_child(UI.button("Freehand", "Drag a closed shape around the part.", _mode.bind("freehand")))
	tools.add_child(UI.button("Touching color", "Click connected pixels of the same color on the chosen layer.", _mode.bind("color")))
	_new_part = LineEdit.new()
	_new_part.name = "SpritePartName"
	_new_part.placeholder_text = "Part name, for example Near boot"
	_new_part.max_length = 80
	controls.add_child(_new_part)
	controls.add_child(UI.button("Separate marked pixels", "Cut the marked pixels into an independent editable layer in this copy.", _split, "primary"))
	var part := HFlowContainer.new()
	controls.add_child(part)
	part.add_child(UI.button("Set turning point", "Click a hinge, joint, or center in the picture. Click again to move it.", _mode.bind("pivot")))
	part.add_child(UI.button("Rename part", "Use the typed name for the selected part.", _edit_part.bind(false)))
	part.add_child(UI.button("Hide part" if drawing.layers[main_piece].visible else "Show part", "Change the selected part's visibility.", _edit_part.bind(true)))
	if pattern == 1:
		part.add_child(UI.button("Set second turning point", "Click where the other moving part turns.", _mode.bind("second")))
	var attach := ["Move separately"] + layers
	_choice(controls, "Selected part follows", attach, int(links.get(main_piece, -1)) + 1, func(index: int) -> void:
		if index - 1 != main_piece:
			_remember_preparation()
			links[main_piece] = index - 1
			draft_changed = true
			_mark_parts()
		else:
			_note.text = "Choose a different piece to follow."
	)
	_count(controls, "Ground line from the top", 0, drawing.dimensions.y - 1, ground, func(value: float) -> void: ground = int(value))
	var edit := HFlowContainer.new()
	controls.add_child(edit)
	edit.add_child(UI.button("Paint or refine", "Open an editable copy with the drawing tools.", _open_editor))
	edit.add_child(UI.button("Undo", "Undo the last preparation change.", _restore_preparation.bind(false)))
	edit.add_child(UI.button("Redo", "Restore an undone preparation change.", _restore_preparation.bind(true)))
	_mode("box")
	_note.text = ""
	_mark_parts()


func _choose_main(index: int) -> void:
	main_piece = index
	show_step()


func _mode(mode: String) -> void:
	_pick_mode = mode
	_preview.allow_selection = mode != "pan"
	_preview.freehand = mode == "freehand"
	_preview.pick_color = mode in ["color", "pivot", "second"]
	_preview.clear_selection()
	match mode:
		"box": _note.text = "Drag a box around the part."
		"freehand": _note.text = "Draw an outline around the part."
		"pan": _note.text = "Drag to move the view."
		_: _note.text = "Click the picture to mark the point."


func _point(point: Vector2i) -> void:
	if _pick_mode == "pivot" or _pick_mode == "second":
		_remember_preparation()
		pivots[main_piece if _pick_mode == "pivot" else second_piece] = point
		draft_changed = true
		_mark_parts()
		_note.text = "Turning point set at %d, %d." % [point.x + 1, point.y + 1]
	elif _pick_mode == "color":
		if not Artwork.memory_available(Artwork.pixel_bytes(drawing.dimensions) * 4):
			_note.text = "Use a smaller region or a box to mark this artwork."
			return
		var pixels := drawing.layer_full_image(main_piece)
		_selection = Select.connected(pixels, point, 0.0) if pixels and pixels.get_pixelv(point).a > 0.0 else null
		_preview.selection = _selection.bounds if _selection else Rect2i()
		_note.text = "Marked touching pixels of this color. The box shows the area they cover." if _selection else "Choose a painted pixel on the chosen layer."
	_preview.queue_redraw()


func _split() -> void:
	var name := _new_part.text.strip_edges()
	if name.is_empty():
		name = ("Part from " + str(drawing.layers[main_piece].name)).left(80)
	var result := Builder.separate(drawing, main_piece, _selection, name)
	if result.has("error"):
		_note.text = result.error
		return
	_keep_preparation(result.drawing)
	draft_changed = true
	main_piece = drawing.selected
	show_step()
	_note.text = "The marked pixels are on their own layer. You can set a turning point or move them separately."


func _zoom_piece(factor: float, fixed: float) -> void:
	var relative := _camera_scale if _camera_scale > 0.0 else _preview.fit_scale()
	_camera_scale = fixed if factor == 0.0 else clampf(relative * factor, 0.025, 36.0)
	if factor == 0.0:
		_camera_center = Vector2(0.5, 0.5)
	_preview.camera(_camera_scale, _camera_center)


func _mark_parts() -> void:
	_preview.marks.clear()
	_preview.lines.clear()
	for index in pivots:
		_preview.marks[pivots[index]] = drawing.layers[index].name
	if _show_links:
		for child in links:
			var parent: int = links[child]
			if pivots.has(child) and pivots.has(parent):
				_preview.lines.append(pivots[child])
				_preview.lines.append(pivots[parent])
	_preview.queue_redraw()


func _edit_part(visibility_only: bool) -> void:
	var title := _new_part.text.strip_edges()
	if title.is_empty() and not visibility_only:
		_note.text = "Enter a name for the selected part first."
		return
	var copy: Artwork = drawing.copy_for_variation(true)
	if not copy:
		_note.text = "There is not enough memory to change the copy."
		return
	if visibility_only:
		copy.layers[main_piece].visible = not copy.layers[main_piece].visible
	else:
		copy.layers[main_piece].name = title
	_keep_preparation(copy)
	draft_changed = true
	show_step()


func _snapshot_preparation() -> Dictionary:
	return {"drawing": drawing, "pivots": pivots.duplicate(), "links": links.duplicate(), "main": main_piece, "second": second_piece, "ground": ground}


func _remember_preparation() -> void:
	_undo_preparation.append(_snapshot_preparation())
	_redo_preparation.clear()
	var seen := {}
	var bytes := 0
	for index in range(_undo_preparation.size() - 1, -1, -1):
		var item: Artwork = _undo_preparation[index].drawing
		if not seen.has(item):
			bytes += item.allocated_bytes()
			seen[item] = true
		if bytes > Artwork.HISTORY_BYTES_LIMIT or index < _undo_preparation.size() - 40:
			_undo_preparation.assign(_undo_preparation.slice(index + 1))
			break


func _restore_preparation(redo: bool) -> void:
	var from := _redo_preparation if redo else _undo_preparation
	var to := _undo_preparation if redo else _redo_preparation
	if from.is_empty():
		return
	to.append(_snapshot_preparation())
	var state: Dictionary = from.pop_back()
	drawing = state.drawing
	pivots = state.pivots
	links = state.links
	main_piece = state.main
	second_piece = state.second
	ground = state.ground
	draft_changed = true
	show_step()


func _keep_preparation(value: Artwork) -> void:
	_remember_preparation()
	Builder.identify_layers(value)
	var identities := {}
	for index in value.layers.size():
		identities[value.layers[index].prep_id] = index
	var displaced := {}
	for index in drawing.layers.size():
		displaced[index] = identities.get(drawing.layers[index].prep_id, -1)
	var next_pivots := {}
	var next_links := {}
	for index in pivots:
		if displaced[index] >= 0:
			next_pivots[displaced[index]] = pivots[index].clamp(Vector2i.ZERO, value.dimensions - Vector2i.ONE)
	for child in links:
		var parent: int = links[child]
		if displaced[child] >= 0 and parent >= 0 and displaced[parent] >= 0:
			next_links[displaced[child]] = displaced[parent]
	main_piece = maxi(0, displaced.get(main_piece, 0))
	second_piece = maxi(0, displaced.get(second_piece, 0))
	drawing = value
	pivots = next_pivots
	links = next_links


func _review() -> void:
	_body.add_child(UI.wrapped("Preview actual movement, then open the timeline to edit its important poses, review alignment, and save or export.", 15))
	var row := UI.row(_body, 7)
	_count(row, "Pictures", 2, Motion.MAX_FRAMES, frames, func(value: float) -> void: frames = int(value))
	_count(row, "Milliseconds per picture", Motion.MIN_MS, Motion.MAX_MS, duration, func(value: float) -> void: duration = int(value))
	var loop := CheckButton.new()
	loop.text = "Loop playback"
	loop.button_pressed = cycling
	loop.toggled.connect(func(value: bool) -> void: cycling = value)
	row.add_child(loop)
	_body.add_child(UI.wrapped("1,000 milliseconds is one second. Use the timeline to give individual pictures different times.", 13))
	if pattern != 0:
		row = UI.row(_body, 7)
		_count(row, "Amount, in degrees" if pattern in [1, 2, 3] else ("Amount, as a percentage" if pattern in [4, 6] else "Distance in pixels"), -720, 720, extent, func(value: float) -> void: extent = value)
		if pattern in [1, 4, 5, 6]:
			_count(row, "Cycles", 1, 12, cycles, func(value: float) -> void: cycles = int(value))
		if pattern == 2:
			var close_lid := CheckButton.new()
			close_lid.text = "Return to starting pose"
			close_lid.button_pressed = return_home
			close_lid.toggled.connect(func(value: bool) -> void: return_home = value)
			row.add_child(close_lid)
	row = UI.row(_body, 7)
	row.add_child(UI.button("Build and preview movement", "Use the real animation engine to make editable poses and pictures.", _build, "primary"))
	row.add_child(UI.button("Open timeline", "Edit the resulting pictures, play, save, and export.", _open_animation))
	var preview_controls := UI.row(_body, 6)
	_preview_play = UI.button("Play preview", "Play the resulting editable poses with their planned timing.", _toggle_preview)
	preview_controls.add_child(_preview_play)
	_preview_seek = HSlider.new()
	_preview_seek.name = "SpritePreviewFrame"
	_preview_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_seek.step = 1
	_preview_seek.value_changed.connect(func(value: float) -> void:
		_preview_index = int(value)
		_preview_elapsed = 0.0
		_preview_frame(_preview_index)
	)
	preview_controls.add_child(_preview_seek)
	_preview_play.disabled = not animation
	_preview_seek.editable = animation != null
	_make_preview(null)
	if animation:
		_preview_seek.max_value = animation.sequence().frames.size() - 1
		_preview_frame(0)
	_body.add_child(UI.label("Plan additional poses with AI", 16, UI.TEXT, "heading"))
	_body.add_child(UI.wrapped("Enter one action per pose. Review and approve each request separately. A provider needs reference-picture support to use your sprite as a visual guide. You can draw any pose by hand in the timeline.", 13))
	var idea := _line("Pose description", "", 500, func(_value: String) -> void: pass)
	idea.name = "SpritePoseDescription"
	var plan_list := ItemList.new()
	plan_list.name = "SpritePosePlan"
	plan_list.custom_minimum_size.y = 92
	_body.add_child(plan_list)
	for pose in plan:
		plan_list.add_item(pose)
	if _plan_index >= 0 and _plan_index < plan.size():
		plan_list.select(_plan_index)
		idea.text = plan[_plan_index]
	plan_list.item_selected.connect(func(index: int) -> void:
		_plan_index = index
		idea.text = plan[index]
	)
	var plan_controls := HFlowContainer.new()
	_body.add_child(plan_controls)
	plan_controls.add_child(UI.button("Add pose", "Add your description to the pose plan.", func() -> void:
		if not idea.text.strip_edges().is_empty() and plan.size() < Motion.MAX_FRAMES:
			plan.append(idea.text.strip_edges())
			_plan_index = plan.size() - 1
			show_step()
	))
	plan_controls.add_child(UI.button("Update pose", "Save changes to the selected description.", func() -> void:
		if _plan_index >= 0 and not idea.text.strip_edges().is_empty():
			plan[_plan_index] = idea.text.strip_edges()
			show_step()
	))
	for change in [-1, 1]:
		plan_controls.add_child(UI.button("Move earlier" if change < 0 else "Move later", "Change pose order.", _move_plan.bind(change)))
	plan_controls.add_child(UI.button("Remove pose", "Remove this description from the plan.", func() -> void:
		if _plan_index >= 0:
			plan.remove_at(_plan_index)
			_plan_index = -1
			show_step()
	))
	plan_controls.add_child(UI.button("Prepare pose with a reference", "Open the shared request screen with the frame as a reference. This does not submit a request.", _request_pose.bind(true)))
	plan_controls.add_child(UI.button("Prepare pose from description", "Use a provider that creates artwork from words. This does not submit a request.", _request_pose.bind(false)))
	if not plan.is_empty():
		var assisted = studio._assisted
		var quality: int = clampi(assisted._quality.selected, 0, 2)
		var size_index: int = clampi(assisted._size.selected, 0, assisted.cloud.sizes.size() - 1)
		var price := 0
		for sentence in plan:
			price += assisted.cloud.allowance_estimate({"images": [null], "quality": quality, "size": assisted.cloud.sizes[size_index], "prompt": sentence, "area": Rect2i()})
		_body.add_child(UI.wrapped("%d planned requests · OpenAI planning estimate %s with one reference each. Each approval gives a fresh estimate. Planning never sends artwork." % [plan.size(), Dialogs.money(price)], 13))


func _move_plan(offset: int) -> void:
	var next := _plan_index + offset
	if _plan_index < 0 or next < 0 or next >= plan.size():
		return
	var value := plan[_plan_index]
	plan.remove_at(_plan_index)
	plan.insert(next, value)
	_plan_index = next
	show_step()


func _recipe() -> Dictionary:
	var options := {"title": movement, "description": description, "direction": direction, "pattern": pattern, "main": main_piece, "alternate": second_piece, "count": frames, "ms": duration, "amount": extent, "cycles": cycles, "ground": ground, "loop": cycling, "return_home": return_home}
	if pivots.has(main_piece):
		options.pivot = pivots[main_piece]
	if pivots.has(second_piece):
		options.second_pivot = pivots[second_piece]
	options.drawing = drawing.get_instance_id()
	options.links = links.duplicate()
	options.pivots = pivots.duplicate()
	return options


func _build() -> bool:
	_pause_preview()
	var options := _recipe()
	var result := Builder.build(drawing, options)
	if result.has("error"):
		_note.text = result.error
		return false
	var built: Motion = result.project
	for child in links:
		var parent: int = links[child]
		var layers: Array = built.frame().art.layers
		if parent >= 0 and not built.connect_pieces(layers[child].group, layers[parent].group):
			_note.text = built.edit_problem
			return false
	animation = built
	_last_recipe = options
	_preview_cache.clear()
	_preview_frame(0)
	_preview_seek.max_value = frames - 1
	_preview_seek.set_value_no_signal(0)
	_preview_seek.editable = true
	_preview_play.disabled = false
	_note.text = "%d editable pictures · %.2f seconds per play. Drag the preview control to compare poses." % [frames, frames * duration / 1000.0]
	return true


func _preview_frame(index: int) -> void:
	var key := "%d/%d/%d" % [animation.revision, animation.active, index]
	var picture: Image = _preview_cache.get(key)
	if not picture:
		picture = Render.picture(animation.sequence(), index, animation.dimensions, 260)
		if _preview_cache.size() >= 12:
			_preview_cache.erase(_preview_cache.keys()[0])
		_preview_cache[key] = picture
	_preview.show_picture(picture)


func _toggle_preview() -> void:
	if is_processing():
		_pause_preview()
	elif animation:
		_preview_index = int(_preview_seek.value)
		if _preview_index == animation.sequence().frames.size() - 1:
			_preview_index = 0
		_preview_elapsed = 0.0
		_preview_play.text = "Pause preview"
		set_process(true)


func _pause_preview() -> void:
	set_process(false)
	if is_instance_valid(_preview_play):
		_preview_play.text = "Play preview"


func _process(delta: float) -> void:
	if not is_visible_in_tree() or stage != 4:
		_pause_preview()
		return
	var next := Motion.playback(animation.sequence().frames, _preview_index, _preview_elapsed + delta * 1000.0, 1, cycling)
	_preview_elapsed = next.elapsed
	if _preview_index != next.index:
		_preview_index = next.index
		_preview_seek.set_value_no_signal(_preview_index)
		_preview_frame(_preview_index)
	if not next.playing:
		_pause_preview()


func _open_animation(after := Callable()) -> void:
	if (not animation or _last_recipe != _recipe()) and not _build():
		return
	var workflow = studio._animation
	if workflow.draft:
		_note.text = "Finish or discard the open frame edits in Animation Studio first."
		return
	if workflow.view.project == animation:
		studio._show_workspace("Animation Studio")
		if after.is_valid():
			after.call()
		return
	workflow.protect(func() -> void:
		var paths := drawing.protected_images.duplicate()
		if not source_path.is_empty():
			paths.append(source_path)
		workflow._show_project(animation, paths)
		draft_changed = false
		if after.is_valid():
			after.call()
	)


func _request_pose(reference: bool) -> void:
	if _plan_index < 0:
		_note.text = "Write and select a pose description first."
		return
	_open_animation(func() -> void: studio._animation.guide_pose(plan[_plan_index], reference))


func _make_preview(image: Image) -> void:
	_preview = Preview.new()
	_preview.name = "SpritePicture"
	_preview.custom_minimum_size.y = 216
	_body.add_child(_preview)
	_preview.show_picture(image)


func _line(caption: String, value: String, limit: int, changed: Callable) -> LineEdit:
	_body.add_child(UI.label(caption, 13, UI.MUTED))
	var input := LineEdit.new()
	input.max_length = limit
	input.text = value
	input.text_changed.connect(changed)
	_body.add_child(input)
	return input


func _choice(parent: Node, caption: String, titles: Array, value: int, changed: Callable) -> void:
	var column := UI.column(parent, 3)
	column.add_child(UI.label(caption, 13, UI.MUTED))
	var menu := OptionButton.new()
	for title in titles:
		menu.add_item(title)
	menu.select(clampi(value, 0, titles.size() - 1))
	menu.item_selected.connect(changed)
	column.add_child(menu)


func _count(parent: Node, caption: String, low: float, high: float, value: float, changed: Callable) -> void:
	var column := UI.column(parent, 3)
	column.add_child(UI.label(caption, 13, UI.MUTED))
	var input := SpinBox.new()
	input.min_value = low
	input.max_value = high
	input.value = value
	input.value_changed.connect(changed)
	column.add_child(input)
