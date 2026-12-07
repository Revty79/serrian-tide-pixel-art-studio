extends VBoxContainer

signal action_requested(action: String)
const UI = preload("res://src/studio_style.gd")
const Preview = preload("res://src/specialty_preview.gd")
const Project = preload("res://src/specialty_project.gd")

const GOALS := {
	"Terrain Studio": ["Ground and surfaces", "Tile a texture, find edges that stand out, and try how surfaces meet.", [
		["Choose a surface", "Draw a patch or bring in a photo. Anything from sand to spaceship flooring can be a texture."],
		["Look for a join", "Repeat the tile several times. The red ticks mark pixels with a noticeable difference across a boundary."],
		["Work across the join", "Move the edges into the middle of an editable copy, or draw across opposite edges. Compare it again before keeping the change."],
		["Make it reusable", "Use the same light direction and colors for neighboring pieces. Add your drawing to Tileset Studio and mark the edges that should meet."],
	]],
	"Tileset Studio": ["Tiles and transitions", "Build reusable tiles, then paint a small test area to see how they fit.", [
		["Choose one size", "Every tile in this collection uses the same drawing size. Rectangular tiles work too."],
		["Draw the pieces", "Make solid fills, sides, inside and outside corners, or your own shapes. Give each piece a name."],
		["Mark what matches", "Type the same name on sides that should touch. A tag groups variations the matching tool may choose between."],
		["Try them together", "Paint, fill, or place tiles. Red borders help you spot unmatched joins. Save your test with the collection."],
	]],
	"Connected Sections": ["Connected artwork", "Work on separate artwork sections and check the joins between them.", [
		["Start with an overview", "An overview can establish how the pieces meet. Divide it into rows and columns, or add separate drawings."],
		["Choose a section", "Each section has an editable drawing and a position in the overview. You can edit or export the drawing on its own."],
		["Add more detail", "Replace a section with a more detailed drawing. Its rectangle in the overview can stay the same."],
		["Check the edges", "Compare the shared edge or put a neighboring piece beside your drawing as a reference. Look for missing space and overlaps."],
	]],
	"Building Studio": ["Buildings and structures", "Draw a complete structure or build it from your own walls, roofs, and other pieces.", [
		["Choose a view and scale", "Choose the side people should see first. Compare a door or stair to a reference to establish your scale."],
		["Make the main pieces", "Start with walls and a roof. Put doors, windows, and details on separate layers so you can move or reuse them."],
		["Line up the joins", "Save useful layers for reuse. Mark connections such as a threshold or roof edge when the placement needs to line up precisely."],
		["Try inside and outside", "Make an independent copy for another viewpoint or for the inside. Use the same light direction across pieces."],
	]],
	"Character Studio": ["Original characters", "Design anyone from scratch, a sketch, a description, or separate body and outfit pieces.", [
		["Describe the character", "Choose a silhouette, a view, and a few traits that matter. Start with your own drawing, bring in a sketch, or try the optional body-shape tool."],
		["Build the details", "Use layers for face, hair, clothes, or gear. Keep parts separate if you want to make different outfits or move them later."],
		["Try a variation", "Keep a comparison picture. Make a copy before changing the colors, viewing angle, or equipment."],
		["Try a pose", "Mark where pieces connect, then open Animation Studio. New views may need fresh artwork to preserve the features you want."],
	]],
	"Creature Studio": ["Creatures and animals", "Invent an animal or imaginary creature with any shape and any number of parts.", [
		["Find a silhouette", "Sketch the body and the parts that give the creature its shape. You can use real references or invent the whole structure."],
		["Add parts and surface detail", "Consider separate layers for legs, wings, a tail, eyes, and details. Alter the plan to fit what you imagined."],
		["Connect the moving parts", "Save pieces for reuse. Place connection points where they should bend or follow one another."],
		["Try another pose or view", "Keep a variation of the creature and compare it with the first. Open Animation Studio to test the movement."],
	]],
	"Equipment Studio": ["Clothing, equipment, and tools", "Draw independent gear, make material choices, and test the fit on your own artwork.", [
		["Choose where it fits", "Use a character or an object as a reference. A hand grip, shoulder, or belt is a useful starting point."],
		["Show the material", "Pick a main color and one light and dark color. Try sharper edges for metal and softer color changes for cloth."],
		["Test the placement", "Save the gear for reuse and mark a connection point. Open your body drawing, then use Place a saved piece to try it."],
		["Refine an independent copy", "Adjust the placed version as needed. Save the original gear separately for other characters or animations."],
	]],
	"Object Studio": ["Objects and props", "Make any prop or object with its own shape, materials, viewpoint, and moving parts.", [
		["Find the large shapes", "Start with a silhouette and a reference for size. A simpler outline often reads well in a scene."],
		["Show what it is made of", "Choose a light direction and compare materials. Add shadows and highlights on separate layers where useful."],
		["Separate parts that move", "A lid, handle, or wheel can be drawn and saved separately. Mark where it should connect and attach it in the preview."],
		["Check the object in context", "Store a comparison beside the main drawing or put the object on the Tileset Studio test area."],
	]],
	"Effects Studio": ["Visual effects", "Draw effects with clear, colored and fading layers, then animate them at your own pace.", [
		["Draw the most visible moment", "Make the core shape first. Use Paint a glow layer to add a soft, adjustable halo behind it."],
		["Add shapes with softer edges", "Use a separate layer for smoke, sparks, mist, or light. Lower its strength when it should let the background show."],
		["Make it move and fade", "Start an animation and set the first and last important poses. Adjust the size, position, and opacity of the moving layers."],
		["Test the end", "Preview a loop against light and dark art. Set each picture's duration, then export an animated PNG or sprite sheet."],
	]],
	"Icon & Interface Studio": ["Icons and interface artwork", "Read small icons at a glance and make frames that keep their corners at different sizes.", [
		["Test a few display sizes", "The size control changes the preview only. Use a silhouette and a clear outline when details become hard to read."],
		["Group related pictures", "Keep different icons in the collection. Reuse colors, padding, and lighting, or compare a new icon with a saved example."],
		["Mark a resizable frame", "Measure how much from each side should stay fixed. Corners retain their pixels. Choose whether the edges and center stretch or repeat."],
		["Try a wider and taller frame", "Preview a few different sizes. Export a sized picture, or save the source PNG and the marked regions for later."],
	]],
}
const NOTES := ["Colors (# codes)", "Viewpoint", "Light direction", "Intended size in use", "Style notes"]
const STEP_ACTIONS := {
	"Terrain Studio": [["Start a surface", "blank"], ["See the repeats", "preview"], ["Shift the join", "offset"], ["Keep the tile", "capture_tile"]],
	"Tileset Studio": [["Set tile dimensions", "tile_size"], ["Draw a tile", "new_tile"], ["Name the edges", "details"], ["See the test area", "preview"]],
	"Connected Sections": [["Divide the overview", "split"], ["Edit a section", "edit"], ["Bring in more detail", "replace_section"], ["Compare touching sections", "neighbor"]],
	"Building Studio": [["Set viewpoint and scale", "notes"], ["Plan the walls and roof", "plan"], ["Place a piece", "place_piece"], ["Make a drawing variation", "drawing_copy"]],
	"Character Studio": [["Describe the character", "ai"], ["Plan the character layers", "plan"], ["Make a variation", "drawing_copy"], ["Open the drawing in Animation Studio", "animate"]],
	"Creature Studio": [["Sketch a new creature", "blank"], ["Plan the separate parts", "plan"], ["Place a part", "place_piece"], ["Animate the creature", "animate"]],
	"Equipment Studio": [["Choose a reference", "reference"], ["Adjust color and light", "light"], ["Place saved equipment", "place_piece"], ["Make a copy to adjust", "drawing_copy"]],
	"Object Studio": [["Draw the shape", "blank"], ["Adjust color and light", "light"], ["Place a reusable part", "place_piece"], ["Keep a comparison picture", "capture_picture"]],
	"Effects Studio": [["Add a glow layer", "glow"], ["Plan the other layers", "plan"], ["Open in Animation Studio", "animate"], ["Return to Animation Studio", "animation"]],
	"Icon & Interface Studio": [["See the display preview", "preview"], ["Keep an editable icon", "capture_picture"], ["Mark the panel edges", "borders"], ["Try another panel size", "panel_size"]],
}

var workspace := ""
var project: Project
var preview: Preview
var selected := ""
var compare_id := ""
var layout_questions := {}
var visible_controls := {}
var _title: Label
var _summary: Label
var _message: Label
var _detail: Label
var _body: VBoxContainer
var _list: ItemList
var _guide: VBoxContainer
var _step := 0
var _preview_title: Label
var _canvas_tools: HFlowContainer


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var header := UI.row(self, 8)
	var labels := UI.column(header, 2)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UI.label("", 26, UI.TEXT, "heading")
	labels.add_child(_title)
	_summary = UI.wrapped("", 13)
	labels.add_child(_summary)
	var actions := MenuButton.new()
	actions.text = "Collection"
	actions.tooltip_text = "Save editable artwork, test layouts, and shared notes."
	header.add_child(actions)
	var labels_and_actions := [
		["New collection", "new"], ["Open collection", "open"], ["Save collection", "save"],
		["Save collection as…", "save_as"], ["Make a collection copy", "variation"],
		["Colors, scale, and style notes", "notes"], ["Load notes from another collection", "load_notes"],
		["Undo collection change", "undo"], ["Redo collection change", "redo"],
	]
	var menu := actions.get_popup()
	for item in labels_and_actions:
		menu.add_item(item[0])
	menu.index_pressed.connect(func(index: int) -> void: action_requested.emit(labels_and_actions[index][1]))
	header.add_child(_button("Save collection", "Keep the editable pieces and test layout.", "save"))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	add_child(split)
	var side := UI.panel(UI.PANEL, 9, UI.LINE)
	side.custom_minimum_size.x = 348
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(side)
	var scrolling := ScrollContainer.new()
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrolling.follow_focus = true
	side.add_child(scrolling)
	var margin := UI.margin(scrolling, 12, 11, 12, 10)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body = UI.column(margin, 8)
	var display := UI.column(split, 5)
	display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_title = UI.label("", 15, UI.TEXT, "heading")
	display.add_child(_preview_title)
	_canvas_tools = _flow(display)
	preview = Preview.new()
	display.add_child(preview)
	_detail = UI.wrapped("", 13)
	display.add_child(_detail)
	_message = UI.wrapped("", 13, UI.ACCENT)
	add_child(_message)


func show_workspace(value: String) -> void:
	var changed := workspace != value or not is_instance_valid(_list)
	workspace = value
	if changed:
		preview.finish_stroke()
		_step = 0
		selected = ""
		compare_id = ""
		build()
	else:
		refresh_list()


func kind() -> String:
	match workspace:
		"Tileset Studio": return "tile"
		"Connected Sections": return "section"
		_: return "picture"


func _clear(parent: Node) -> void:
	for item in parent.get_children():
		parent.remove_child(item)
		item.queue_free()


func _button(caption: String, hint: String, key: String, style := "") -> Button:
	var button := UI.button(caption, hint, func() -> void: action_requested.emit(key), style)
	button.name = "Action_" + key
	return button


func _flow(parent: Node) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 5)
	parent.add_child(flow)
	return flow


func _buttons(parent: Node, actions: Array) -> void:
	var group := _flow(parent)
	for item in actions:
		group.add_child(_button(item[0], item[1], item[2], item[3] if item.size() > 3 else ""))


func build() -> void:
	_clear(_body)
	_clear(_canvas_tools)
	visible_controls.clear()
	_title.text = workspace
	var goal: Array = GOALS[workspace]
	_summary.text = goal[1]
	_build_sources(goal[0])
	_build_guide(goal[2])
	match workspace:
		"Terrain Studio": _build_terrain()
		"Tileset Studio": _build_tiles()
		"Connected Sections": _build_sections()
		"Icon & Interface Studio": _build_interface()
		_: _build_subject()
	refresh_list()


func _build_sources(title: String) -> void:
	_body.add_child(UI.label(title, 17, UI.TEXT, "heading"))
	_buttons(_body, [
		["Draw from scratch", "Start with any drawing size.", "blank", "primary"],
		["Import picture", "Open a PNG or JPEG as a drawing.", "picture"],
		["Draw from a sketch", "Show a photo or sketch beside a blank drawing.", "sketch"],
		["Create with AI", "Describe your idea, then choose which provider to use.", "ai"],
		["Draw Artwork", "Return to the current drawing and its layers.", "draw"],
		["Reusable pieces", "Add earlier artwork, mark connections, and make assemblies.", "pieces"],
	])


func _box(key: String, title: String, values: Array, initial: int, parent: Node = null) -> OptionButton:
	var group := UI.row(parent if parent else _body, 5)
	group.add_child(UI.label(title, 13, UI.MUTED))
	var option := OptionButton.new()
	option.name = "Choose_" + key
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in values:
		option.add_item(label)
	option.select(int(layout_questions.get(key, initial)))
	option.item_selected.connect(func(index: int) -> void:
		layout_questions[key] = index
		action_requested.emit("preview")
	)
	group.add_child(option)
	visible_controls[key] = option
	return option


func _toggle(key: String, label: String, initial: bool, parent: Node = null) -> void:
	var button := CheckBox.new()
	button.name = "Toggle_" + key
	button.text = label
	button.button_pressed = bool(layout_questions.get(key, initial))
	button.toggled.connect(func(active: bool) -> void:
		layout_questions[key] = active
		action_requested.emit("preview")
	)
	(parent if parent else _body).add_child(button)
	visible_controls[key] = button


func _build_terrain() -> void:
	_preview_title.text = "See how the edges meet"
	_box("axes", "Repeat", ["Across", "Down", "Across and down"], 2, _canvas_tools)
	_box("repeats", "Copies", ["2", "3", "4", "5", "6"], 1, _canvas_tools)
	_toggle("seams", "Mark edge differences", true, _canvas_tools)
	_toggle("grid", "Tile edges", true, _canvas_tools)
	_body.add_child(UI.label("Make the join easier to edit", 14, UI.TEXT, "heading"))
	_buttons(_body, [
		["Move edges into the middle", "Shift all editable layers and bring the original edges together.", "offset"],
		["Draw across edges", "Continue pencil and eraser strokes across the chosen edges.", "wrap"],
		["Match opposite edges", "Copy pencil and eraser changes on a border to the opposite border.", "mirror_edge"],
		["Refine with AI", "Use an editable shifted copy and optionally share its picture with the chosen provider.", "seam_ai"],
		["Open Tileset Studio", "Try this texture with neighboring tiles.", "tiles"],
		["Keep as a tile", "Copy the drawing and its layers into the tileset.", "capture_tile"],
	])
	_list = _create_list(false)
	_list.hide()


func _build_tiles() -> void:
	_preview_title.text = "Try your tiles together"
	_box("paint", "Tool", ["Paint tiles", "Fill touching tiles", "Erase tile", "Replace matching tiles", "Place an object", "Erase object"], 0, _canvas_tools)
	_box("magnification", "View", ["50%", "75%", "Fit", "150%", "200%"], 2, _canvas_tools)
	_toggle("match", "Find matching tiles", false, _canvas_tools)
	_toggle("tile_grid", "Tile edges", true, _canvas_tools)
	_buttons(_body, [
		["Tile size", "Choose preset or custom tile dimensions before making tiles.", "tile_size"],
		["New blank tile", "Draw the first layer of a tile at the set size.", "new_tile"],
		["Keep current drawing as tile", "Copy a drawing of the same size, including all its layers.", "capture_tile"],
		["Import tile sheet", "Choose tiles from a sprite or tile sheet grid.", "import_sheet"],
		["Keep drawing as test object", "Place an editable copy over tiles without replacing them.", "capture_object"],
		["Keep a reusable object", "Open the library, then keep a copy here.", "collect_library_object"],
	])
	_list = _create_list(false)
	_buttons(_body, [
		["Edit tile or object", "Draw on a copy and keep it with the collection.", "edit"],
		["Name and mark edges", "Name the tile, tag variations, and label what can touch each side.", "details"],
		["Duplicate", "Keep a variation with separate edits.", "duplicate"],
		["Move up", "Move this piece earlier in the collection.", "up"],
		["Move down", "Move this piece later in the collection.", "down"],
		["Remove…", "Remove the selected piece and its uses in the test.", "remove"],
		["Test area size", "Set the number of cells across and down.", "board_size"],
		["Attach animation", "Use pictures from an animation of the same size in this test.", "clip"],
		["Export tile or object", "Save a finished transparent PNG.", "export_item"],
		["Export tile sheets", "Choose spacing, margins, and sheet arrangement.", "export_sheet"],
	])


func _build_sections() -> void:
	_preview_title.text = "Check artwork joins"
	_box("section_mode", "View", ["All sections", "Compare touching edges"], 0, _canvas_tools)
	_buttons(_body, [
		["Divide current drawing", "Copy a drawing into independently editable sections.", "split"],
		["Add current drawing", "Keep this drawing as another section.", "capture_section"],
		["Import replacement", "Use a separately edited PNG, JPEG, or drawing at the same position.", "replace_section"],
		["Edit section", "Draw on an independent layered copy.", "edit"],
		["Draw with neighbor beside", "Use a neighboring section as a drawing reference, which stays out of exports.", "edit_neighbor"],
		["Choose a neighbor", "Compare the touching edge of a specific section.", "neighbor"],
		["Name and position", "Set the section's position and footprint in the overview.", "details"],
	])
	_list = _create_list(true)
	_buttons(_body, [
		["Export selected sections", "Save editable copies, PNGs, and positions for the selected drawings.", "export_sections"],
		["Export section positions", "Save positions and sizes for the entire arrangement.", "export_layout"],
		["Remove…", "Remove the selected section from the arrangement.", "remove"],
	])


func _build_interface() -> void:
	_preview_title.text = "Check how the artwork reads"
	_box("interface_mode", "Preview", ["Display size", "Compare pictures", "Resizable panel"], 0, _canvas_tools)
	_box("show_size", "Display size", ["16 px", "24 px", "32 px", "48 px", "64 px", "96 px", "128 px", "Fit"], 3, _canvas_tools)
	_box("interface_background", "Behind artwork", ["Show transparency", "Light", "Dark"], 0, _canvas_tools)
	_buttons(_body, [
		["Keep current picture", "Add the current editable artwork to the collection.", "capture_picture"],
		["Adjust padding", "Use the drawing editor to change the clear space around your pixels.", "padding"],
		["Mark corners and edges", "Choose the borders that preserve corners and how the other areas fill space.", "borders"],
		["Try a panel size", "Set the target width and height of the preview.", "panel_size"],
		["Export picture and regions", "Save the original transparent PNG and a description of the marked regions.", "export_panel"],
		["Export at panel size", "Save a picture at the previewed dimensions.", "export_panel_resized"],
	])
	_list = _create_list(false)
	_general_collection()


func _build_subject() -> void:
	_preview_title.text = "See your work and references"
	_box("subject_view", "Show", ["Current drawing", "Saved picture", "Compare side by side"], 0, _canvas_tools)
	var steps := [
		["Plan layers", "Use editable suggestions and the existing layer planner.", "plan"],
		["Adjust colors or light", "Use the drawing's preview and adjustment tools.", "light"],
		["Set a drawing reference", "Use a saved picture or sketch while you work.", "reference"],
		["Make a drawing copy", "Keep separate artwork for a variation.", "drawing_copy"],
		["Send to Animation Studio", "Animate the drawing or its independent pieces.", "animate"],
		["Save drawing or image", "Save a layered drawing or export a transparent picture.", "save_drawing"],
	]
	if workspace in ["Building Studio", "Creature Studio", "Object Studio", "Equipment Studio"]:
		steps.insert(2, ["Line up saved pieces", "Use marked points and fine-tune a placed copy.", "place_piece"])
		steps.insert(3, ["Save an assembly", "Keep the independent parts and marked connections.", "assembly"])
	if workspace in ["Character Studio", "Equipment Studio"]:
		steps.insert(0, ["Open Fashion Studio", "Dress an original body or view the fashion examples.", "fashion"])
	if workspace == "Character Studio":
		steps.insert(0, ["Try the body-shape tool", "Optional starting shapes for an original character.", "body"])
	if workspace == "Effects Studio":
		steps.insert(0, ["Paint a glow layer", "Preview a soft radial shape with a color and fading edge.", "glow"])
	_buttons(_body, steps)
	_buttons(_body, [["Keep current picture", "Save an editable copy for comparison across studios.", "capture_picture"]])
	_list = _create_list(false)
	_general_collection()


func _general_collection() -> void:
	_buttons(_body, [
		["Edit saved picture", "Open a layered copy in Draw Artwork.", "edit"],
		["Use as drawing reference", "Place the saved picture beside the current drawing.", "use_reference"],
		["Use as AI reference", "Prepare the existing AI reference workflow, including upload approval.", "ai_reference"],
		["Compare with another", "Choose another saved picture or your current drawing.", "compare"],
		["Name and describe", "Add a name, description, or grouping tag.", "details"],
		["Duplicate", "Keep a variation independent of this picture.", "duplicate"],
		["Export picture", "Save the finished transparent PNG.", "export_item"],
		["Remove…", "Remove the selected copy from this collection.", "remove"],
	])


func _create_list(multiple: bool) -> ItemList:
	var list := ItemList.new()
	list.name = "SavedArtwork"
	list.custom_minimum_size.y = 130
	list.icon_mode = ItemList.ICON_MODE_LEFT
	list.fixed_icon_size = Vector2i(38, 30)
	list.select_mode = ItemList.SELECT_MULTI if multiple else ItemList.SELECT_SINGLE
	_body.add_child(list)
	list.item_selected.connect(func(index: int) -> void: _select_row(list.get_item_metadata(index)))
	list.multi_selected.connect(func(index: int, enabled: bool) -> void:
		if enabled:
			_select_row(list.get_item_metadata(index))
	)
	list.item_activated.connect(func(index: int) -> void:
		_select_row(list.get_item_metadata(index))
		action_requested.emit("edit")
	)
	return list


func _select_row(id: String) -> void:
	selected = id
	action_requested.emit("selected")


func set_selected(id: String) -> void:
	selected = id
	for index in _list.item_count:
		if _list.get_item_metadata(index) == id:
			_list.select(index)
			_list.ensure_current_is_visible()
			break


func selected_ids() -> Array:
	var result: Array = []
	for index in _list.get_selected_items():
		result.append(_list.get_item_metadata(index))
	return result


func refresh_list(pictures := {}) -> void:
	if not is_instance_valid(_list):
		return
	var multi := selected_ids()
	_list.clear()
	var rows := project.entries(kind()) if project else []
	if project and workspace == "Tileset Studio":
		rows.append_array(project.entries("object"))
	if workspace == "Terrain Studio":
		rows.clear()
	for row in rows:
		var index := _list.add_item(("%s  ·  %s" % [row.name, row.tag]) if not row.tag.is_empty() else row.name, pictures.get(row.id, {}).get("texture"))
		_list.set_item_metadata(index, row.id)
		_list.set_item_tooltip(index, "%s  ·  %d × %d px" % [row.name, row.size.x, row.size.y])
		if row.id == selected or row.id in multi:
			_list.select(index, _list.select_mode == ItemList.SELECT_SINGLE)
	if not rows.any(func(row: Dictionary) -> bool: return row.id == selected):
		selected = rows[0].id if not rows.is_empty() else ""
		if not rows.is_empty():
			_list.select(0)
	elif _list.is_anything_selected():
		_list.ensure_current_is_visible()


func _build_guide(steps: Array) -> void:
	var toggle := CheckButton.new()
	toggle.text = "Walk me through it"
	_body.add_child(toggle)
	_guide = UI.column(_body, 7)
	_guide.hide()
	toggle.toggled.connect(_guide.set_visible)
	var caption := UI.label("", 15, UI.TEXT, "heading")
	var description := UI.wrapped("", 13)
	_guide.add_child(caption)
	_guide.add_child(description)
	var try_step := UI.button("", "Use this step's tools.", func() -> void:
		action_requested.emit(STEP_ACTIONS[workspace][_step][1])
	, "primary")
	_guide.add_child(try_step)
	var controls := UI.row(_guide, 8)
	var show := func() -> void:
		caption.text = steps[_step][0]
		description.text = steps[_step][1]
		try_step.text = STEP_ACTIONS[workspace][_step][0]
	controls.add_child(UI.button("Back", "Previous suggestion.", func() -> void:
		_step = maxi(0, _step - 1)
		show.call()
	))
	controls.add_child(UI.button("Next", "Next suggestion.", func() -> void:
		_step = mini(steps.size() - 1, _step + 1)
		show.call()
	))
	show.call()


func feedback(message: String, error := false) -> void:
	_message.text = message
	_message.add_theme_color_override("font_color", UI.DANGER if error else UI.ACCENT)


func detail(message: String) -> void:
	_detail.text = message
