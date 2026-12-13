extends AcceptDialog

const Fit = preload("res://src/equipment_fit.gd")
const Moves = preload("res://src/equipment_motion.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Artwork = preload("res://src/artwork.gd")
const Files = preload("res://src/library_files.gd")
const Details = preload("res://src/component_details.gd")
const UI = preload("res://src/studio_style.gd")
const Preview = preload("res://src/gallery_preview.gd")
const Render = preload("res://src/animation_render.gd")
const Motion = preload("res://src/animation_project.gd")
const FrameArt = preload("res://src/animation_art.gd")
const ART := "*.png,*.jpg,*.jpeg,*.webp,*.pixelstudio,*.pixelpiece,*.pixelassembly,*.pixelcharacter,*.pixelbuild,*.pixelcollection ; Artwork"

var studio
var rig: Flat
var original: Flat
var movement: Motion
var token := {}
var manual_frame := false
var item_index := 0
var before := Preview.new()
var after := Preview.new()
var status := UI.wrapped("", 13)
var controls: VBoxContainer
var scroll := ScrollContainer.new()
var list := OptionButton.new()
var keep: Button
var save_piece: Button
var save_set: Button
var handle_current: Button
var panel := 0
var section := OptionButton.new()
var source_image: Artwork
var model_renderer: Node
var fit_ok := false
var pending := false
var overview := UI.label("", 15, UI.ACCENT, "heading")
var original_label := UI.label("Before · character")


func present(app, preparing := false, outfit_path := "") -> void:
	studio = app
	title = "Prepare equipment for reuse" if preparing else "Fit to character"
	app.add_child(self)
	get_ok_button().text = "Close"
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	var box := UI.column(self, 8)
	var step := UI.row(box)
	step.add_child(UI.button("Choose character", "Start with a drawing, character or saved movable drawing.", _choose_character, "primary"))
	step.add_child(UI.button("Add equipment", "Choose one drawing or several prepared pieces.", _choose_equipment))
	step.add_child(UI.button("Add layers", "Turn visible layers of a drawing into separately fitted pieces.", _layers))
	step.add_child(UI.button("Undo", "Undo the last fit change.", _history.bind(false)))
	step.add_child(UI.button("Redo", "Restore the last fit change.", _history.bind(true)))
	overview.clip_text = true
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step.add_child(overview)
	var middle := UI.row(box, 12)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var compare := UI.column(middle)
	compare.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var captions := UI.row(compare)
	original_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captions.add_child(original_label)
	var right := UI.label("After · proposed fit", 14, UI.ACCENT)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captions.add_child(right)
	var pictures := UI.row(compare, 4)
	pictures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pictures.add_child(before)
	before.marked.connect(_mark)
	pictures.add_child(after)
	var look := UI.row(compare, 4)
	look.add_child(UI.button("Compare piece", "Switch between the body and original item.", _compare))
	look.add_child(UI.button("Fit view", "Show both drawings in full.", _zoom.bind(false)))
	look.add_child(UI.button("1:1", "See actual pixels. Scroll to zoom and drag to pan.", _zoom.bind(true)))
	look.add_child(UI.button("How to fit", "Show instructions.", _help))
	var messages := ScrollContainer.new()
	messages.custom_minimum_size.y = 87
	messages.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	compare.add_child(messages)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	messages.add_child(status)
	var tools := UI.column(middle, 6)
	tools.custom_minimum_size.x = 345
	list.fit_to_longest_item = false
	list.clip_text = true
	list.item_selected.connect(_pick)
	tools.add_child(list)
	for label in ["1   Character & size", "2   Prepare equipment for reuse", "3   Adjust fit & overlap", "4   Save corrections & views"]:
		section.add_item(label)
	section.item_selected.connect(_page)
	tools.add_child(section)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tools.add_child(scroll)
	controls = UI.column(scroll, 6)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var actions := UI.row(box, 5)
	save_piece = UI.button("Save piece", "Save this reusable piece separately.", _save.bind(false))
	actions.add_child(save_piece)
	save_set = UI.button("Save outfit as…", "Save a new set, duplicate or variation.", _save.bind(true))
	actions.add_child(save_set)
	handle_current = UI.button("Save fitted copy", "Save a new movable drawing without changing the original.", _save_rig)
	actions.add_child(handle_current)
	UI.spacer(actions)
	keep = UI.button("Keep fit & pose", "Use this copy in Anatomy & Pose Studio.", _accept, "primary")
	actions.add_child(keep)
	var anatomy = studio._anatomy
	var context: String = studio._workspace
	var project: Motion = studio._animation.view.project
	if context == anatomy.WORKSPACE and anatomy.mode == 1 and anatomy.flat:
		original = anatomy.flat
		_start(original.copy())
		rig.protected_path = original.path if not original.path.is_empty() else original.protected_path
		if anatomy.take and anatomy.take_setup.get("owner") == original.get_instance_id() and anatomy.take.sequence().has("rig"):
			_link(anatomy.take)
	elif context in ["Animation Studio", "Character Production"] and project:
		var loaded := Moves.resume(project)
		if loaded.has("rig"):
			_start(loaded.rig)
			_link(project)
			rig.set_pose(project.frame().get("rig_pose", {}))
		else:
			var drawing := Render.editable(project.sequence(), project.current, project.dimensions)
			if Motion.is_placeholder(project.sequence()):
				var image := project.master_picture(studio._character_production._view)
				if image:
					drawing = _drawing(image, project.character_name)
			if drawing:
				drawing.preparation = project.preparation.merged({"origin": project.guides.origin, "ground": project.guides.ground}, true)
				_from_art(drawing, project.sequence().direction)
				if not Motion.is_placeholder(project.sequence()):
					_link(project, true)
	else:
		if studio._drawing_workspace():
			source_image = studio.document
		elif context == "Fashion Studio" and studio.character:
			source_image = studio.character.to_artwork()
		elif context == "Original Character" and studio.construction:
			source_image = studio.construction.to_artwork()
		elif context == "Equipment Studio":
			source_image = studio._specialty.topic_drawing
		if not preparing and source_image:
			_from_art(source_image, source_image.preparation.get("view", "Front"))
	if not rig:
		_from_art(preload("res://src/anatomy_practice.gd").courier(), "Front")
		rig.state.name = "Practice courier · example"
	if preparing and source_image:
		_add_art(source_image)
	if outfit_path != "":
		_load_equipment([outfit_path])
	_page(1 if preparing or not _items().is_empty() else 0)
	popup_centered_clamped(Vector2i(1170, 742), 0.91)


func _link(project: Motion, manual := false) -> void:
	movement = project
	manual_frame = manual
	token = project.token()
	keep.text = "Keep on frame copy" if manual else "Refit movement copy"


static func _drawing(image: Image, label: String) -> Artwork:
	var result := Artwork.new(image.get_size())
	result.title = label
	result.layers[0] = Artwork.make_layer(label, image)
	return result


func _from_art(drawing: Artwork, view: String) -> void:
	var next := Flat.new()
	if not next.prepare(drawing):
		status.text = "There is not enough memory to make this working copy."
		return
	next.seed(0)
	next.state.view = view.left(40)
	for i in next.pieces.layers.size():
		var joint := Fit.joint_for(next, next.pieces.layers[i].name)
		if not joint.is_empty():
			next.bind_layer(i, joint.id)
	_start(next)


func _start(value: Flat) -> void:
	rig = value
	if rig.state.joints.is_empty():
		rig.seed(0)
	if not rig.state.has("fit_id"):
		rig.state.fit_id = Details.new_id()
	var setup := Fit.profile(rig)
	setup.erase("area")
	rig.state.profile = setup
	if not rig.state.has("equipment"):
		rig.state.equipment = []
	rig._undo.clear()
	rig._redo.clear()
	rig._saved = {}
	item_index = 0
	_zoom(false)


func _choose_character() -> void:
	studio._choose_file("Choose a character to fit", Flat.FILTER + "\n" + ART, FileDialog.FILE_MODE_OPEN_FILE, _character, "", self)


func _character(path: String) -> void:
	var opened := Files.open_artwork(path)
	var old := rig
	var previous := _items().duplicate(true)
	if opened.has("rig"):
		_start(opened.rig.copy())
		rig.protected_path = path
	elif opened.has("document"):
		_from_art(opened.document, opened.document.preparation.get("view", "Front"))
	else:
		var image := Files.image(opened)
		if image:
			_from_art(_drawing(image, path.get_file().get_basename()), "Front")
	if old == rig:
		status.text = "Could not read this character. Choose another drawing."
		return
	movement = null
	original = null
	manual_frame = false
	keep.text = "Keep fit & pose"
	for item in previous:
		if not _items().any(func(row): return row.id == item.id):
			if not item.rules.is_empty():
				item.adjust = Fit.DEFAULTS.duplicate()
			Fit.resolve_attachments(item, rig)
			Fit.recall(item, rig)
			rig.state.equipment.append(item)
	_page(0)


func _items() -> Array:
	return rig.state.equipment


func _current() -> Dictionary:
	return _items()[item_index] if not _items().is_empty() else {}


func _choose_equipment() -> void:
	studio._choose_file("Choose clothing or equipment", Fit.FILTER + "\n" + ART, FileDialog.FILE_MODE_OPEN_FILES, _load_equipment, "", self)


func _layers() -> void:
	studio._choose_file("Choose layers to fit separately", "*.pixelstudio,*.pixelpiece,*.pixelassembly,*.pixelbuild,*.pixelcharacter ; Layered artwork",
		FileDialog.FILE_MODE_OPEN_FILE, _add_layers, "", self)


func _add_layers(path: String) -> void:
	var source := Files.open_artwork(path)
	if not source.has("document"):
		status.text = "Choose an editable drawing or assembly."
		return
	var next := rig.state.duplicate(true)
	for layer in source.document.layers:
		if not layer.visible or not layer.image or layer.opacity <= 0:
			continue
		var image: Image = layer.image if layer.opacity == 1 else Artwork.faded(layer.image, layer.opacity)
		var piece := Fit.prepare(layer.name, image, rig.state.view, rig.state.profile.family)
		if piece.is_empty():
			continue
		Fit.resolve_attachments(piece, rig)
		next.equipment.append(piece)
	if next.equipment.size() == _items().size() or next.equipment.size() + rig.pieces.layers.size() > Artwork.MAX_LAYERS:
		status.text = "Choose visible layers with room for the body and equipment together (up to 32)."
		return
	item_index = _items().size()
	rig._change(next)
	_page(1)


func _load_equipment(paths: PackedStringArray) -> void:
	var failures := []
	for path in paths:
		var opened := Files.open_artwork(path)
		if opened.has("items"):
			for item in opened.items:
				_add(item)
		elif opened.has("document"):
			if not _add_art(opened.document):
				failures.append(path.get_file())
		else:
			var image := Files.image(opened)
			if not image or not _add_art(_drawing(image, path.get_file().get_basename())):
				failures.append(path.get_file())
	_page(1)
	if not failures.is_empty():
		status.text = "Could not add " + ", ".join(failures) + ". Choose visible artwork under 4 million painted-area pixels."


func _add_art(drawing: Artwork) -> bool:
	var label: String = drawing.asset.get("name", drawing.title)
	if drawing.layers.size() == 1 and drawing.layers[0].name not in ["Layer 1", "Imported image", "Background"]:
		label = drawing.layers[0].name
	var item := Fit.prepare(label, drawing.composite(), drawing.asset.get("view", "") if drawing.asset.get("view", "") != "" else rig.state.view, rig.state.profile.family, drawing.asset)
	if item.is_empty():
		return false
	_add(item)
	return true


func _add(item: Dictionary) -> void:
	var next := rig.state.duplicate(true)
	if next.equipment.any(func(other): return other.id == item.id):
		item.id = Details.new_id()
	Fit.resolve_attachments(item, rig)
	Fit.recall(item, rig)
	next.equipment.append(item)
	rig._change(next)
	item_index = next.equipment.size() - 1


func _page(index: int) -> void:
	panel = index
	section.select(index)
	scroll.scroll_vertical = 0
	_rebuild()


func _pick(index: int) -> void:
	item_index = index
	_rebuild()


func _rebuild() -> void:
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()
	list.clear()
	for item in _items():
		list.add_item(item.name + (" · hidden" if not item.visible else ""))
	item_index = clampi(item_index, 0, maxi(0, _items().size() - 1))
	if list.item_count:
		list.select(item_index)
	else:
		list.add_item("No equipment yet")
	var item := _current()
	if panel == 0:
		_profile()
	elif item.is_empty():
		_model_options()
		controls.add_child(UI.wrapped("Choose Add equipment. Start with a drawing, a picture with a clear background, a prepared piece or a complete outfit."))
		if source_image:
			controls.add_child(UI.button("Use current artwork", "Start with a separate copy.", func(): _add_art(source_image); _rebuild()))
	elif panel == 1:
		_prepare(item)
	elif panel == 2:
		_adjust(item)
	else:
		_views(item)
	_refresh()


func _field(label: String, value: String, callback: Callable) -> LineEdit:
	controls.add_child(UI.label(label, 13))
	var line := LineEdit.new()
	line.text = value
	line.max_length = 40
	controls.add_child(line)
	line.text_submitted.connect(func(_t): line.release_focus())
	line.focus_exited.connect(func():
		if line.is_inside_tree() and line.text.strip_edges() != value and not line.text.strip_edges().is_empty():
			callback.call(line.text.strip_edges()))
	return line


func _number(label: String, value: float, low: int, high: int, action: Callable) -> SpinBox:
	var row := UI.row(controls)
	var caption := UI.label(label, 13)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.value = value
	field.custom_minimum_size.x = 110
	row.add_child(field)
	field.value_changed.connect(func(next): action.call(int(next)))
	return field


func _options(label: String, choices: Array, index: int, action: Callable) -> OptionButton:
	controls.add_child(UI.label(label, 13))
	var field := OptionButton.new()
	field.fit_to_longest_item = false
	field.clip_text = true
	for choice in choices:
		field.add_item(choice)
	field.select(maxi(0, index))
	field.item_selected.connect(action)
	controls.add_child(field)
	return field


func _change(value: Variant, key: String, group := "item", rebuild := false) -> void:
	var next := rig.state.duplicate(true)
	match group:
		"profile": next.profile[key] = value
		"state": next[key] = value
		"adjust": next.equipment[item_index].adjust[key] = value
		"pivot": next.equipment[item_index].views[next.view].pivot[int(key)] = value
		"origin": next.profile.origin[int(key)] = value
		_:
			var piece: Dictionary = next.equipment[item_index]
			piece[key] = value
			if key in ["joint", "bend"]:
				var mark := Fit.joint_for(rig, value)
				piece["attachment_name" if key == "joint" else "bend_name"] = mark.get("label", "")
	rig._change(next)
	if rebuild:
		_rebuild.call_deferred()
	else:
		_queue_preview()


func _profile() -> void:
	var data: Dictionary = rig.state.profile
	controls.add_child(UI.wrapped("Choose an existing movable drawing for the most accurate fit. For a flat picture, check the proposed joints in Anatomy & Pose before animating.", 13))
	_field("Character name", rig.state.name, _change.bind("name", "state"))
	_field("Body family", data.family, _change.bind("family", "profile"))
	_field("Drawn view · type any direction", rig.state.view, _set_view)
	controls.add_child(UI.wrapped("A view label selects matching clothing. Use another drawing if the body faces a different way.", 12))
	for row in [["Overall size %", "scale"], ["Body width %", "build"], ["Body length %", "height"]]:
		_number(row[0], data[row[1]], 10, 400, _change.bind(row[1], "profile"))
	_number("Ground row", data.ground, 0, rig.pieces.dimensions.y - 1, _change.bind("ground", "profile"))
	_number("Origin X", data.origin[0], 0, rig.pieces.dimensions.x - 1, _change.bind("0", "origin"))
	_number("Origin Y", data.origin[1], 0, rig.pieces.dimensions.y - 1, _change.bind("1", "origin"))
	controls.add_child(UI.wrapped("For other bodies choose a starter skeleton in Set up drawing. Move the dots onto your character. Add a joint for a custom attachment."))
	controls.add_child(UI.button("Edit joints on a copy", "Continue with the existing joint tools.", _install))


func _set_view(value: String) -> void:
	var next := rig.state.duplicate(true)
	next.view = value
	rig._change(next)
	for item in _items():
		if not item.rules.is_empty():
			item.adjust = Fit.DEFAULTS.duplicate()
		Fit.recall(item, rig)
	_rebuild.call_deferred()


func _prepare(item: Dictionary) -> void:
	controls.add_child(UI.wrapped("Check the suggestions. Use a separate piece for each section that should move on its own.", 13))
	_field("Name", item.name, _change.bind("name"))
	_field("Kind of equipment", item.category, _change.bind("category"))
	_field("Compatible body family", item.family, _change.bind("family"))
	_options("How it moves", Fit.MODES, item.mode, _change.bind("mode", "item", true))
	var names := ["Choose a joint…"]
	var ids := [""]
	for joint in rig.state.joints:
		names.append(joint.label)
		ids.append(joint.id)
	_options("Attach to", names, ids.find(item.joint), func(i): _change(ids[i], "joint", "item", true))
	if not Fit.joint_for(rig, item.joint).is_empty():
		_toggle("Mark this joint on the left picture", before.marking, _marking)
	if item.mode == 2:
		_options("Bend at", names, ids.find(item.bend), func(i): _change(ids[i], "bend"))
	_options("Side of the body", Fit.SIDES, item.side, _change.bind("side"))
	var region := Fit.joint_for(rig, item.region)
	_field("Area covered", region.get("label", item.region if item.region != "" else item.category), _change.bind("region"))
	if item.views.has(rig.state.view):
		var pivot: Array = item.views[rig.state.view].pivot
		_number("Attach across piece %", pivot[0], 0, 100, _change.bind("0", "pivot"))
		_number("Attach down piece %", pivot[1], 0, 100, _change.bind("1", "pivot"))
	controls.add_child(UI.button("Adjust fit & overlap", "Change placement and size.", _page.bind(2)))

func _marking(on: bool) -> void:
	before.marking = on
	original_label.text = "Before · character"
	_refresh()


func _mark(pixel: Vector2i) -> void:
	var joint := Fit.joint_for(rig,_current().get("joint",""))
	if joint.is_empty():
		return
	rig.edit_joint(joint.id, "point", [pixel.x,pixel.y])
	_refresh()


func _toggle(label: String, value: bool, action: Callable) -> void:
	var field := CheckBox.new()
	field.text = label
	field.button_pressed = value
	controls.add_child(field)
	field.toggled.connect(action)


func _adjust(item: Dictionary) -> void:
	_toggle("Show this piece", item.visible, _change.bind("visible"))
	_toggle("Smooth edges and bends", item.adjust.smooth, _change.bind("smooth", "adjust"))
	var layers := ["Behind the character"]
	for layer in rig.pieces.layers:
		layers.append("In front of " + layer.name)
	layers.append("In front of the character")
	_options("Place between body layers", layers, clampi(item.order, 0, layers.size()-1), _change.bind("order"))
	var shifts := UI.row(controls)
	shifts.add_child(UI.button("Move back", "Lower this piece one level.", _move.bind(-1)))
	shifts.add_child(UI.button("Move forward", "Raise this piece one level.", _move.bind(1)))
	for field in [["Across", "dx", -4096, 4096], ["Down", "dy", -4096, 4096], ["Turn °", "angle", -180, 180],
			["Size %" if item.mode == 0 else "Width %", "width", 1, 600], ["Height %", "height", 1, 600], ["Allow shape change %", "limit", 0, 100]]:
		if (field[1] == "height" and item.mode == 0) or (field[1] == "limit" and item.mode != 1):
			continue
		_number(field[0], item.adjust[field[1]], field[2], field[3], _change.bind(field[1], "adjust"))
	var tint := ColorPickerButton.new()
	tint.color = Color(item.tint)
	tint.edit_alpha = false
	tint.custom_minimum_size.y = 32
	controls.add_child(UI.label("Tint this copy · white restores the colors", 13))
	controls.add_child(tint)
	tint.popup_closed.connect(func(): _change(tint.color.to_html(false), "tint"))
	controls.add_child(UI.button("Reset to automatic fit", "Clear local changes to placement and shape.", _reset.bind(false)))
	controls.add_child(UI.button("Reset to original size", "Use the unscaled equipment pixels.", _reset.bind(true)))
	controls.add_child(UI.button("Replace piece…", "Preview another piece before keeping the fit.", _replace))
	controls.add_child(UI.button("Remove from this preview", "Undo to bring this piece back.", _remove))


func _move(step: int) -> void:
	var next := rig.state.duplicate(true)
	var adjacent := item_index + step
	if adjacent >= 0 and adjacent < _items().size() and _items()[adjacent].order == _current().order:
		next.equipment.insert(adjacent, next.equipment.pop_at(item_index))
		item_index = adjacent
	else:
		next.equipment[item_index].order = clampi(_current().order + step, -32, 80)
	rig._change(next)
	_rebuild()


func _reset(unscaled: bool) -> void:
	var next := rig.state.duplicate(true)
	var item: Dictionary = next.equipment[item_index]
	item.adjust = Fit.DEFAULTS.duplicate()
	item.adjust.original = unscaled
	item.tint = "ffffff"
	rig._change(next)
	_rebuild()


func _remove() -> void:
	var next := rig.state.duplicate(true)
	next.equipment.remove_at(item_index)
	rig._change(next)
	_rebuild()


func _replace() -> void:
	studio._choose_file("Preview replacement equipment", Fit.FILTER + "\n" + ART, FileDialog.FILE_MODE_OPEN_FILE, _replacement, "", self)


func _replacement(path: String) -> void:
	var opened := Files.open_artwork(path)
	var next := rig.state.duplicate(true)
	var item: Dictionary = next.equipment[item_index]
	if opened.has("items") and opened.items.size() == 1:
		var replacement: Dictionary = opened.items[0]
		replacement.id = item.id
		Fit.resolve_attachments(replacement, rig)
		Fit.recall(replacement, rig)
		next.equipment[item_index] = replacement
	elif not opened.has("items"):
		var image := Files.image(opened)
		var section_data := Fit.snapshot(image)
		if section_data.is_empty():
			status.text = "Choose another drawing with visible pixels."
			return
		item.views[rig.state.view] = section_data
	else:
		status.text = "Choose a single piece to replace this one."
		return
	rig._change(next)
	_rebuild()


func _views(item: Dictionary) -> void:
	controls.add_child(UI.wrapped("Saved views · " + ", ".join(item.views.keys())))
	_field("View to preview or add", rig.state.view, _set_view)
	controls.add_child(UI.button("Add drawing for this view", "Use an independently drawn view.", _new_view))
	if not item.views.has(rig.state.view):
		_model_options()
	var mirror_views: Array = item.views.keys().filter(func(view):
		var pair: String = view.to_lower().replace("left", "@").replace("right", "left").replace("@", "right")
		return pair != view.to_lower() and pair == rig.state.view.to_lower())
	if not item.views.has(rig.state.view) and not mirror_views.is_empty():
		var source := _options("Mirror from", mirror_views, 0, func(_i): pass)
		controls.add_child(UI.wrapped("Mirroring reverses one-sided details. Only use it for a matching opposite view.", 13))
		controls.add_child(UI.button("I approve this mirror", "Make a flipped copy without changing the original.", func(): _mirror(mirror_views[source.selected])))
	var scope := _options("Remember the adjustment for", ["This character and view", "This body family", "This family and view", "This view and height range"], 0, func(_i): pass)
	var low := _number("Minimum height", 1, 1, 4096, func(_n): pass)
	var high := _number("Maximum height", 4096, 1, 4096, func(_n): pass)
	controls.add_child(UI.button("Remember adjustment", "Save this rule together with the piece or outfit.", func():
		if low.value > high.value:
			status.text = "Set the minimum height below the maximum."
			return
		var next := rig.state.duplicate(true)
		Fit.remember(next.equipment[item_index], rig, scope.selected, int(low.value), int(high.value))
		rig._change(next)
		status.text = "Correction remembered. Save the piece or outfit to reuse it."
	))


func _model_options() -> void:
	var data: Dictionary = studio._anatomy.project.state
	if studio._anatomy.study or DisplayServer.get_name() == "headless":
		return
	var names := [data.outfit]
	for key in ["helmet", "armor", "belt", "pendant", "left_glove", "right_glove", "left_hand", "right_hand", "left_band", "right_band", "shoes", "hat"]:
		if (data[key] != "none" if data[key] is String else data[key]) and not (key == "hat" and data.helmet):
			names.append(key)
	var choice := _options("Or use the current 3D character’s gear", names.map(func(key): return str(key).capitalize()), 0, func(_i): pass)
	var angle := _number("Camera angle °", studio._anatomy.DIRECTIONS.get(rig.state.view, data.view.angle), -360, 360, func(_n): pass)
	controls.add_child(UI.button("Render a view of this item", "Make a 2D copy of this one item, using the current 3D pose.", func(): _render_gear(names[choice.selected], angle.value)))


func _render_gear(key: String, angle: float) -> void:
	if studio._anatomy.study or (model_renderer and model_renderer.busy()):
		return
	if not model_renderer:
		model_renderer = preload("res://src/anatomy_render.gd").new()
		add_child(model_renderer)
	var data: Dictionary = studio._anatomy.project.state.duplicate(true)
	data.view.guides = false
	data.render.transparent = true
	data.render.width = 256
	data.render.height = 512
	var prior: Dictionary = rig.state
	var index := item_index
	status.text = "Rendering this item locally…"
	var result: Dictionary = await model_renderer.picture(data, false, angle, null, 0.0, key)
	if not result.has("picture") or prior != rig.state or index != item_index or not result.picture.get_used_rect().has_area():
		status.text = "Could not isolate this view. Check which items are visible on the 3D character and try again."
		return
	if _items().is_empty():
		var label: String = key.capitalize()
		if key.ends_with("_hand"):
			label += " " + str(data[key]).capitalize()
		_add_art(_drawing(result.picture, label))
	elif not _current().views.has(rig.state.view):
		var next := rig.state.duplicate(true)
		next.equipment[item_index].views[rig.state.view] = Fit.snapshot(result.picture)
		rig._change(next)
	_rebuild()


func _new_view() -> void:
	if _current().views.has(rig.state.view):
		status.text = "That view already exists. Choose Replace piece to preview a change."
		return
	studio._choose_file("Add equipment view", ART, FileDialog.FILE_MODE_OPEN_FILE, _replacement, "", self)


func _mirror(source: String) -> void:
	var item := _current()
	var view: Dictionary = item.views[source].duplicate(true)
	var image := Fit.picture(view)
	image.flip_x()
	view.png = Marshalls.raw_to_base64(image.save_png_to_buffer())
	view.pivot[0] = 100 - view.pivot[0]
	var next := rig.state.duplicate(true)
	next.equipment[item_index].views[rig.state.view] = view
	rig._change(next)
	_rebuild()


func _history(forward: bool) -> void:
	if rig.history(forward):
		_rebuild()


func _compare() -> void:
	original_label.text = "Before · original piece" if original_label.text == "Before · character" else "Before · character"
	_refresh()


func _zoom(actual: bool) -> void:
	before.reset(actual)
	after.reset(actual)


func _queue_preview() -> void:
	keep.disabled = true
	if not pending:
		pending = true
		_refresh.call_deferred()


func _refresh() -> void:
	pending = false
	var item := _current()
	var base := rig.pose_image(rig.state.pose, true)
	var drawing := rig.pose_image(rig.state.pose)
	var messages := rig.fit_warnings.duplicate()
	var joint := Fit.joint_for(rig,item.get("joint",""))
	before.marking = before.marking and panel == 1 and not joint.is_empty() and original_label.text == "Before · character"
	if before.marking:
		before.mark = Vector2i(Fit.point(joint))
		base = rig.pose_image({}, true)
	if original_label.text == "Before · original piece" and not item.is_empty():
		before.show_image(Fit.picture(item.views.get(rig.state.view, item.views.values()[0])))
	else:
		before.show_image(base.composite() if base else null)
	after.show_image(drawing.composite() if drawing else null)
	overview.text = "%s · %s" % [rig.title(), rig.state.view]
	var visible_items := _items().filter(func(piece): return piece.visible)
	fit_ok = drawing != null and Fit.ready(rig) and visible_items.all(func(piece): return drawing.layers.any(func(layer): return layer.group == piece.id))
	if not drawing:
		messages.append("Too many layers or too little memory. Try fewer pieces.")
	if manual_frame:
		messages.push_front("Flat frame · check every mark. Other frames will stay as they are.")
	elif rig.state.bindings.is_empty():
		messages.push_front("Review joint marks · the body layers have no connections yet.")
	if _items().is_empty():
		messages.push_front("Choose Add equipment to preview a fit.")
	if messages.is_empty():
		messages.append("Compatible automatic fit. Check edges, overlaps and any gaps before keeping it.")
	status.text = "\n".join(messages)
	status.add_theme_color_override("font_color", UI.MUTED if fit_ok else UI.DANGER)
	keep.disabled = not fit_ok
	handle_current.disabled = not fit_ok
	save_set.disabled = item.is_empty()
	save_piece.disabled = item.is_empty()


func _save(outfit: bool) -> void:
	var items := _items().duplicate(true) if outfit else [_current().duplicate(true)]
	var name_suggestion := "Outfit" if outfit else str(items[0].name)
	for item in items:
		Fit.resolve_attachments(item, rig)
		if not item.rules.is_empty():
			item.adjust = Fit.DEFAULTS.duplicate()
	studio._choose_file("Save new outfit" if outfit else "Save reusable equipment", Fit.FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		func(path):
			if Fit.save(path, items) != OK:
				status.text = "Use a new .pixelfit name. Keep the set under 1.9 MB, with up to 16 views per piece."
				return
			studio._remember(path, path.get_file().get_basename(), "Equipment")
			status.text = "Saved a reusable copy in " + path.get_base_dir()
	, studio._file_stem(name_suggestion) + ".pixelfit", self, {"preview": after.image if outfit else Fit.picture(items[0].views.values()[0])})


func _save_rig() -> void:
	studio._choose_file("Save fitted character", Flat.FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		func(path):
			if Files.extension(path) != "pixelrig" or FileAccess.file_exists(path) or rig.copy().save(path) != OK:
				status.text = "Choose a new .pixelrig file. If space is low, try smaller equipment artwork."
				return
			studio._remember(path, rig.title(), "Movable drawing")
			status.text = "Saved a separate fitted character in " + path.get_base_dir()
	, studio._file_stem(rig.title()) + "-fitted.pixelrig", self, {"preview": after.image, "new_only": true})


func _accept() -> void:
	if not fit_ok:
		return
	if not movement:
		_install()
		return
	if not movement.matches(token) or studio._animation.draft:
		status.text = "The movement changed or has an open edit. Finish the edit and reopen this preview."
		return
	var result := {}
	if manual_frame:
		var drawing := rig.pose_image(rig.state.pose)
		var captured := FrameArt.capture(drawing)
		var copy: Motion = movement.variation()
		if captured.has("art") and copy.update_art({copy.current: captured.art}, true):
			result.project = copy
	else:
		result = Moves.refit(movement, rig)
	if not result.has("project"):
		status.text = result.get("error", "Could not store this picture. Try fewer layers.")
		return
	var next: Motion = result.project
	hide()
	var show: Callable = studio._animation._show_project.bind(next, [], "Character Production" if not next.character_name.is_empty() else "Animation Studio")
	studio._animation.protect(show)
	queue_free()


func _install() -> void:
	var anatomy = studio._anatomy
	if not Fit.validate(_items()) or JSON.stringify(rig.state).to_utf8_buffer().size() > Fit.LIMIT or _items().size() + rig.pieces.layers.size() > Artwork.MAX_LAYERS:
		status.text = "This copy is too large to reopen. Use smaller pieces or fewer views."
		return
	hide()
	if original and anatomy.flat == original and not movement:
		original._change(rig.state.duplicate(true))
		if not original.path.is_empty():
			original.protected_path = original.path
			original.path = ""
		anatomy._switch_tab(1)
		anatomy._back_to_character()
		anatomy._changed()
	else:
		anatomy._protect_flat(anatomy.install_fitted.bind(rig))
	queue_free()


func _help() -> void:
	var help := AcceptDialog.new()
	help.title = "Fit a piece in four steps"
	help.dialog_text = "1. Choose a movable drawing with marked joints. Check its family and view.\n2. Add art with clear space around the piece. Check the joint and side.\n3. Use Fitted for a body layer or Flexible for a strip drawn from top to bottom.\nChoose the joint it starts at and the next joint where it bends.\n4. Check the edges. Remember corrections and save each piece or the outfit.\n\nKeep fit opens a working copy. Move the joints, then capture frames.\nThe studio cannot invent hidden body parts or missing views."
	add_child(help)
	help.confirmed.connect(help.queue_free)
	help.canceled.connect(help.queue_free)
	help.popup_centered_clamped(Vector2i(660, 305))
