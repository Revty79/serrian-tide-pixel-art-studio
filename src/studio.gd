extends Control

const Fitting = preload("res://src/fitting_room.gd")
const RecentArtwork = preload("res://src/recent_artwork.gd")
const Browser = preload("res://src/artwork_browser.gd")
const Artwork = preload("res://src/artwork.gd")
const Demo = preload("res://src/demo_art.gd")
const UI = preload("res://src/studio_style.gd")
const Editor = preload("res://src/editor_view.gd")
const Character = preload("res://src/character_view.gd")
const CharacterProfile = preload("res://src/character_profile.gd")
const Construction = preload("res://src/character_construction.gd")
const ConstructionView = preload("res://src/construction_view.gd")
const AssistedView = preload("res://src/assisted_view.gd")
const LayerWorkflow = preload("res://src/layer_workflow.gd")
const Components = preload("res://src/component_workflow.gd")
const Library = preload("res://src/component_library.gd")
const AnimationWorkflow = preload("res://src/animation_workflow.gd")
const Motion = preload("res://src/animation_project.gd")
const Specialty = preload("res://src/specialty_workflow.gd")
const SpecialtyView = preload("res://src/specialty_view.gd")
const Collection = preload("res://src/specialty_project.gd")
const ArtworkManager = preload("res://src/library_workflow.gd")
const Recovery = preload("res://src/recovery_workflow.gd")
const PictureFiles = preload("res://src/assisted_art.gd")
const SpriteGuide = preload("res://src/sprite_guide.gd")
const Learning = preload("res://src/studio_learning.gd")
const Lessons = preload("res://src/academy_lessons.gd")
const ChecklistView = preload("res://src/checklist_view.gd")
const Readiness = preload("res://src/artwork_readiness.gd")
const CharacterProduction = preload("res://src/character_production.gd")
const Anatomy = preload("res://src/anatomy_studio.gd")
const AnatomyFile = preload("res://src/anatomy_project.gd")
const MovableDrawing = preload("res://src/anatomy_flat_rig.gd")

const PRESETS := [16, 32, 64, 128, 256, 512, 1024, 2048, 4096]
const PROJECT_EXTENSION := "pixelstudio"
const ART_FILTER := "*.pixelstudio ; Editable artwork"
const CHARACTER_FILTER := "*.pixelcharacter ; Editable character"
const CONSTRUCTION_FILTER := "*.pixelbuild ; Original character creation"
const PNG_FILTER := "*.png ; PNG image"

var document: Artwork
var character: CharacterProfile
var construction: Construction
var preferences_path := "user://workspace.cfg"
var creation_history_path := "user://creation-history"
var offline_ai_path := "user://offline-ai"
var component_library_path := "user://reusable-artwork"
var artwork_library_path := "user://artwork-index"
var recovery_path := "user://recovery"
var personal_folder := ""
var _testing_profile := false
var owner_test := false
var _closing := false
var _close_prompt: Window
var _folder_issue := ""
var _editor: Editor
var _character: Character
var _construction: ConstructionView
var _assisted: AssistedView
var _layer_work: LayerWorkflow
var _components: Components
var _animation: AnimationWorkflow
var _character_production: CharacterProduction
var _anatomy: Anatomy
var _specialty: Specialty
var _library: ArtworkManager
var _recovery: Recovery
var _recover_button: Button
var _studios_menu: MenuButton
var _fashion_custom := false
var _welcome: ScrollContainer
var _workspace_buttons: Dictionary = {}
var _workspace := ""
var _folder := ""
var _artwork_folder := ""
var _recent: Array[Dictionary] = []
var approved_sources := {}
var _recent_list: RecentArtwork
var _tips := true
var _file_menu: PopupMenu
var _file_actions: Array[String] = []
var _sprite: SpriteGuide
var _sprite_original: Artwork
var _sprite_editor_copy: Artwork
var _learning: Learning
var _checklist_window: ChecklistView
var _last_export := ""
var practice_session := false
var practice_lesson := ""
var learning_home := ""
var _practice_window: Window
var _hint_strip: Label


func _ready() -> void:
	if not _configure_data_home():
		push_error("The specified artwork profile could not be opened.")
		get_tree().quit(2)
		return
	theme = UI.make_theme()
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(980, 685)
	if DisplayServer.get_name() != "headless":
		DisplayServer.set_icon(UI.icon("brand").get_image())
	_artwork_folder = (personal_folder if not personal_folder.is_empty() else OS.get_user_data_dir()).path_join("Artwork")
	_folder = _artwork_folder
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		_folder_issue = "The Artwork folder could not be opened. Check the drive or permissions and choose a writable folder when saving. Existing artwork links remain available."
		_folder = personal_folder if not personal_folder.is_empty() else OS.get_user_data_dir()
	_load_preferences()
	var backdrop := ColorRect.new()
	backdrop.color = UI.BACK
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var shell := UI.column(backdrop, 0)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar(shell)
	_build_navigation(shell)
	var creation_bar := AssistedView.CreationStatus.new()
	shell.add_child(creation_bar)
	_hint_strip = UI.wrapped("", 12)
	_hint_strip.hide()
	shell.add_child(_hint_strip)
	var content := UI.margin(shell, 10, 9, 10, 9)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_welcome(content)
	_editor = Editor.new()
	_editor.name = "DrawArtwork"
	content.add_child(_editor)
	_editor.file_action.connect(_request)
	_editor.set_extra_tips(_tips)
	_character = Character.new()
	_character.name = "CharacterBuilder"
	content.add_child(_character)
	_character.action_requested.connect(_request_character)
	_character.set_extra_tips(_tips)
	_construction = ConstructionView.new()
	_construction.name = "OriginalCharacter"
	content.add_child(_construction)
	_construction.action_requested.connect(_request_original)
	_assisted = AssistedView.new()
	_assisted.name = "CreateArtwork"
	_assisted.activity = creation_bar
	creation_bar.show_requested.connect(_show_workspace.bind("Create Artwork"))
	_assisted.file_chooser = _choose_file
	_assisted.theme = theme
	_assisted.history_directory = creation_history_path
	_assisted.offline_directory = offline_ai_path
	_assisted.practice_only = practice_session
	_assisted.help_requested.connect(func(topic: String, parent: Node) -> void: _learning.help_window(topic, parent))
	content.add_child(_assisted)
	_assisted.choose_picture.connect(_choose_assisted_picture)
	_assisted.use_drawing_requested.connect(_share_current_drawing)
	_assisted.open_drawing_requested.connect(_open_assisted_drawing)
	_assisted.add_layer_requested.connect(_add_assisted_layer)
	_layer_work = LayerWorkflow.new()
	_layer_work.studio = self
	add_child(_layer_work)
	_assisted.current_drawing_target = func() -> Dictionary: return _layer_work.target() if document else {}
	_assisted.plan_requested.connect(func() -> void:
		_show_workspace("Draw Artwork")
		_layer_work.action("layer_plan")
	)
	_assisted.placement_requested.connect(_layer_work.place_result)
	_assisted.draw_requested.connect(func() -> void: _show_workspace("Draw Artwork"))
	_components = Components.new()
	_components.studio = self
	add_child(_components)
	_components.install(content, component_library_path)
	_assisted.reusable_requested.connect(_components.from_ai)
	_animation = AnimationWorkflow.new()
	_animation.studio = self
	add_child(_animation)
	_animation.install(content)
	_character_production = CharacterProduction.new()
	_character_production.name = "CharacterProduction"
	_character_production.studio = self
	content.add_child(_character_production)
	_animation.view.project_changed.connect(func() -> void:
		if _character_production.visible:
			_character_production.refresh()
	)
	_assisted.pose_requested.connect(_animation.preview_pose)
	_assisted.gif_requested.connect(_animation.preview_ai_gif)
	_assisted.finish_picture_requested.connect(_animation.finish_still)
	_assisted.save_gif_requested.connect(_animation.save_original_gif)
	_assisted.animate_requested.connect(_animate_picture)
	_specialty = Specialty.new()
	_specialty.studio = self
	add_child(_specialty)
	_specialty.install(content)
	_components.collection_piece_requested.connect(_specialty.keep_library_object)
	_assisted.specialty_requested.connect(_return_to_specialty)
	_library = ArtworkManager.new()
	_library.studio = self
	add_child(_library)
	_library.install(content, artwork_library_path)
	_sprite = SpriteGuide.new()
	_sprite.name = "SpriteGuide"
	_sprite.studio = self
	content.add_child(_sprite)
	_assisted.sprite_requested.connect(func(image: Image, path: String) -> void: _open_sprite_picture(image, path))
	_assisted.open_sprite_guide.connect(_open_sprite)
	_learning = Learning.new()
	_learning.studio = self
	_learning._hint = _hint_strip
	add_child(_learning)
	if learning_home.is_empty():
		learning_home = (personal_folder if not personal_folder.is_empty() else OS.get_user_data_dir()).path_join("academy")
	_learning.install(content, learning_home)
	_editor.artwork_marked.connect(_learning.record_action.bind("paint"))
	_apply_guidance(_learning.level)
	_anatomy = Anatomy.new()
	_anatomy.studio = self
	content.add_child(_anatomy)
	_recovery = Recovery.new()
	_recovery.studio = self
	add_child(_recovery)
	_show_workspace("Welcome")
	_recovery.configure("" if preferences_path.is_empty() and recovery_path == "user://recovery" else recovery_path, _recover_button)


func _configure_data_home() -> bool:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--artwork-home")
	owner_test = args.has("--owner-test") and not practice_session
	if owner_test:
		# Fail closed. A missing test drive must never open personal settings.
		var local := OS.get_environment("LOCALAPPDATA").replace("\\", "/")
		if index >= 0 or not local.is_absolute_path():
			return false
		personal_folder = local.path_join("Pixel Art Studio Testing/1.9.0")
		var parent := DirAccess.open(local)
		if not parent or parent.is_link("Pixel Art Studio Testing"):
			return false
		var testing := DirAccess.open(personal_folder.get_base_dir())
		if testing and testing.is_link("1.9.0"):
			return false
		get_window().title = "Pixel Art Studio · Isolated testing 1.9.0"
	_testing_profile = args.has("--testing-profile") or (not personal_folder.is_empty() and not practice_session)
	var folder := personal_folder if not personal_folder.is_empty() else (args[index + 1] if index >= 0 and index + 1 < args.size() else "")
	if personal_folder.is_empty() and index < 0:
		return true
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	personal_folder = folder.simplify_path()
	if preferences_path == "user://workspace.cfg":
		preferences_path = personal_folder.path_join("workspace.cfg")
	if creation_history_path == "user://creation-history":
		creation_history_path = personal_folder.path_join("creation-history")
	if offline_ai_path == "user://offline-ai":
		offline_ai_path = personal_folder.path_join("offline-ai")
	if component_library_path == "user://reusable-artwork":
		component_library_path = personal_folder.path_join("reusable-artwork")
	if artwork_library_path == "user://artwork-index":
		artwork_library_path = personal_folder.path_join("artwork-index")
	if recovery_path == "user://recovery":
		recovery_path = personal_folder.path_join("recovery")
	return true


func _artwork_locations() -> Dictionary:
	var saved := document.path if document and _drawing_workspace() else ""
	if _animation and _workspace in ["Animation Studio", "Character Production"] and _animation.view.project:
		saved = _animation.view.project.path
	elif _workspace == Anatomy.WORKSPACE:
		if _anatomy.mode == 1 and _anatomy.flat:
			saved = _anatomy.flat.path
		elif _anatomy.mode == 0 and _anatomy.project:
			saved = _anatomy.project.path
	elif _workspace == "Original Character" and construction:
		saved = construction.path
	elif _workspace == "Fashion Studio" and not _fashion_custom and character:
		saved = character.path
	elif SpecialtyView.GOALS.has(_workspace) and _specialty.project:
		saved = _specialty.project.path
	return {"data": personal_folder if not personal_folder.is_empty() else OS.get_user_data_dir(), "artwork": _artwork_folder,
		"saved": saved.get_base_dir() if not saved.is_empty() else _artwork_folder,
		"profile": "Academy practice" if practice_session else ("Isolated testing" if _testing_profile else ("Custom artwork home" if not personal_folder.is_empty() else "Personal artwork"))}


func _show_artwork_locations() -> void:
	var info := _artwork_locations()
	var dialog := AcceptDialog.new()
	dialog.title = "Artwork and app folders"
	var body := UI.column(dialog, 8)
	body.custom_minimum_size.x = 530
	body.add_child(UI.wrapped(info.profile, 16, UI.TEXT))
	if not _folder_issue.is_empty():
		body.add_child(UI.wrapped(_folder_issue, 13, UI.ACCENT))
	for entry in [["Artwork folder", info.artwork], ["Current project's saved folder", info.saved], ["Application data", info.data]]:
		var folder: String = entry[1]
		body.add_child(UI.wrapped(entry[0] + "\n" + folder, 13))
		body.add_child(UI.button("Open folder in Explorer", "See the files at this location.", func() -> void:
			if DirAccess.dir_exists_absolute(folder):
				OS.shell_open(folder)
			else:
				_report_problem("This folder is unavailable", "Reconnect the drive or locate the saved artwork from Artwork Library.")
		))
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered_clamped(Vector2i(565, 340))


func _build_top_bar(parent: Node) -> void:
	var top := UI.panel(UI.HEADER, 0, Color.TRANSPARENT)
	parent.add_child(top)
	var header := UI.row(UI.margin(top, 14, 7, 14, 7), 9)
	var brand_icon := TextureRect.new()
	brand_icon.texture = UI.icon("brand")
	brand_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	brand_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	brand_icon.custom_minimum_size.x = 25
	header.add_child(brand_icon)
	header.add_child(UI.label("Pixel Art Studio", 20, UI.TEXT, "heading"))
	UI.spacer(header)
	var file_menu := MenuButton.new()
	file_menu.text = "File"
	file_menu.tooltip_text = "Create, open, save, import, and export artwork."
	file_menu.custom_minimum_size = Vector2(49, 32)
	header.add_child(file_menu)
	var wardrobe := MenuButton.new()
	wardrobe.text = "Fit to character"
	wardrobe.name = "EquipmentMenu"
	wardrobe.tooltip_text = "Prepare clothing and equipment or try a saved outfit."
	header.add_child(wardrobe)
	for choice in ["Fit to character", "Prepare equipment for reuse", "Continue posing this movement", "Export character and equipment…"]:
		wardrobe.get_popup().add_item(choice)
	wardrobe.get_popup().index_pressed.connect(_equipment)
	_file_menu = file_menu.get_popup()
	_file_menu.about_to_popup.connect(_populate_file_menu)
	_file_menu.index_pressed.connect(_file_menu_action)
	header.add_child(UI.button("Welcome", "Return to the welcome screen.", _show_workspace.bind("Welcome"), "ghost"))
	_recover_button = UI.button("Recover artwork", "Review automatic copies of unsaved work.", func() -> void: _recovery.offer())
	_recover_button.hide()
	header.add_child(_recover_button)
	var help_button := UI.button("Help me use this screen", "Open contextual help for these tools.", func() -> void: _learning.help_window(_workspace))
	help_button.name = "WorkspaceHelpButton"
	header.add_child(help_button)
	var menu := MenuButton.new()
	menu.name = "StudioHelpMenu"
	menu.text = "Learn and plan"
	header.add_child(menu)
	var popup := menu.get_popup()
	for action in ["Pixel Art Academy", "Guidance settings", "Creative checklists", "Artwork readiness", "Quick start"]:
		popup.add_item(action)
	popup.index_pressed.connect(func(index: int) -> void:
		match index:
			0: _learning.open_academy()
			1: _learning.guidance_window()
			2: _checklists()
			3: _artwork_readiness()
			4: _quick_start()
	)


func _equipment(index: int, outfit := "") -> void:
	if index < 2:
		Fitting.new().present(self, index == 1, outfit)
		return
	var project: Motion = _anatomy.take if _workspace == Anatomy.WORKSPACE else _animation.view.project
	if index == 3 and _workspace == Anatomy.WORKSPACE and _anatomy.mode == 1 and _anatomy.flat and (not project or _anatomy.take_setup.get("owner") != _anatomy.flat.get_instance_id()):
		var rig := _anatomy.flat
		var drawing := rig.pose_image(rig.state.pose)
		var frame := Fitting.FrameArt.capture(drawing) if drawing else {}
		var packed := rig.packed_copy()
		if frame.has("art") and not packed.is_empty() and MovableDrawing.Fit.ready(rig):
			project = Motion.new(drawing.dimensions, frame.art)
			project.set_directions([rig.state.view])
			project.describe_sequence("Equipped still", rig.state.view, "")
			project.sequence().rig = packed
			var data := MovableDrawing.Fit.profile(rig)
			project.set_guides(true, data.ground, Fitting.Details.pair(data.origin), "")
		else:
			project = null
	if not project or not project.sequence().has("rig") or _animation.draft:
		_report_problem("Choose a captured movement", "Finish any frame edit. Open an animation captured from a movable drawing with its skeleton.")
		return
	if index == 2:
		_anatomy.resume_rig(project)
		return
	var movement := project.sequence()
	var name := _file_stem(movement.name + "-" + movement.direction) + "-layers"
	var dialog := ConfirmationDialog.new()
	dialog.title = "Export separate layers and a combined sheet"
	dialog.dialog_text = "%s · %s · %d enabled pictures at %d × %d\nChoose a parent folder for %s.\nThe studio writes PNG frames, matching sheets and equipment.json.\nUse a new location. Existing folders are protected." % [movement.name, movement.direction, Motion.active_indices(movement.frames).size(), project.dimensions.x, project.dimensions.y, name]
	dialog.ok_button_text = "Choose folder"
	add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		_choose_file("Choose an export folder", "", FileDialog.FILE_MODE_OPEN_DIR, func(folder):
			var target: String = folder.path_join(name)
			_animation._work("Writing aligned artwork…", Fitting.Moves.save_layers.bind(project.variation(), target), func(issue: String):
				if not issue.is_empty():
					_report_problem("Could not finish separate layers", issue)
				else:
					_report_problem("Equipment export complete", "Saved pictures, sheets and timing in " + target)
			)
		)
	)
	dialog.popup_centered_clamped(Vector2i(630, 255))


func _populate_file_menu() -> void:
	_file_menu.clear()
	_file_actions.clear()
	var options := [
		["New drawing", "new"], ["Open editable drawing", "open"], ["Import a picture", "import"],
		["Save editable drawing", "save"], ["Save drawing as…", "save_as"], ["Save finished image", "export"],
		["Duplicate drawing", "duplicate"], ["Open example drawing", "example"],
		["Make the drawing larger or smaller", "scale"], ["Change the amount of drawing space", "space"],
		["Choose the size of the finished picture", "export_size"],
	]
	if _workspace == "Fashion Studio" and not _fashion_custom:
		options = [
			["New character", "new"], ["Open character", "open"], ["Save editable character", "save"],
			["Save character as…", "save_as"], ["Save finished image", "export"],
			["Duplicate character", "duplicate"], ["Make a drawing copy", "draw"],
		]
	elif _workspace in ["Animation Studio", "Character Production"]:
		options = [
			["New blank animation", "new"], ["Open editable animation", "open"],
			["Save editable animation", "save"], ["Save animation as…", "save_as"],
			["Export a sprite sheet", "sheet_export"], ["Export animated PNG", "export_animated"],
		]
	elif SpecialtyView.GOALS.has(_workspace):
		options = [
			["New collection", "new"], ["Open artwork collection", "open"],
			["Save editable collection", "save"], ["Save collection as…", "save_as"],
			["Open saved work", "open_any"],
		]
	elif _workspace == "Original Character":
		options = [
			["New original character", "new"], ["Open creation", "open"], ["Save creation", "save"],
			["Save creation as…", "save_as"], ["Save finished picture", "export"],
			["Make a variation", "duplicate"], ["Make a drawing copy", "draw"],
		]
	elif _workspace == Anatomy.WORKSPACE:
		options = [["New character", "new"], ["Open a character or artwork", "open"]]
		if _anatomy.mode == 0 or _anatomy.flat:
			var subject := "movable drawing" if _anatomy.mode == 1 else "3D character"
			options.append(["Save " + subject, "save"])
			options.append(["Save " + subject + " as…", "save_as"])
		if _anatomy.take:
			options.append(["Save captured movement", "save_take"])
			options.append(["Save captured movement as…", "save_take_as"])
			options.append(["Open movement in Animation Studio", "export"])
	elif _workspace == "Artwork Library":
		options = [["Add artwork to library", "open"], ["New project", "new"]]
	elif not _drawing_workspace():
		options = [["New drawing", "new"], ["Import a picture", "import"]]
	if not options.any(func(item): return item[1] == "open_any"):
		options.insert(0, ["Open saved work", "open_any"])
	if _workspace in ["Draw Artwork", "Animation Studio", "Character Production", "Original Character", "Fashion Studio"] or SpecialtyView.GOALS.has(_workspace):
		options.append(["Prepare artwork for export…", "unified_export"])
	options.append(["Artwork and app folders…", "artwork_folders"])
	options.append(["Close practice" if practice_session else "Close Pixel Art Studio", "close"])
	for option in options:
		_file_menu.add_item(option[0])
		_file_actions.append(option[1])


func _file_menu_action(index: int) -> void:
	_workspace_action(_file_actions[index])


func _build_navigation(parent: Node) -> void:
	var background := UI.panel(UI.INSET, 0, UI.LINE)
	parent.add_child(background)
	var bar := ScrollContainer.new()
	bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bar.follow_focus = true
	bar.custom_minimum_size.y = 44
	background.add_child(bar)
	var tabs := UI.row(UI.margin(bar, 8, 3, 8, 3), 2)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	var workspaces := ["Draw Artwork", "Create Artwork", "Original Character", "Fashion Studio", "Animation Studio", "Asset Library", "Artwork Library"]
	for workspace in workspaces:
		var action := _components_browse if workspace == "Asset Library" else _show_workspace.bind(workspace)
		var button := UI.button("Reusable artwork" if workspace == "Asset Library" else workspace, "Open %s." % workspace, action, "ghost")
		button.name = workspace.replace(" ", "") + "Tab"
		button.add_theme_font_size_override("font_size", 13)
		button.custom_minimum_size.y = 33
		button.toggle_mode = true
		button.button_group = group
		tabs.add_child(button)
		_workspace_buttons[workspace] = button
	_studios_menu = MenuButton.new()
	_studios_menu.name = "SpecializedStudios"
	_studios_menu.text = "More studios"
	_studios_menu.tooltip_text = "Open a workspace for terrain, tiles, creatures, and other original artwork."
	tabs.add_child(_studios_menu)
	var studio_names := SpecialtyView.GOALS.keys() + ["Character Production", Anatomy.WORKSPACE]
	for workspace in studio_names:
		_studios_menu.get_popup().add_item(workspace)
	_studios_menu.get_popup().index_pressed.connect(func(index: int) -> void: _show_workspace(studio_names[index]))


func _build_welcome(parent: Node) -> void:
	_welcome = ScrollContainer.new()
	_welcome.name = "Welcome"
	_welcome.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_welcome)
	var outer := UI.margin(_welcome, 25, 30, 25, 24)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var welcome := UI.column(outer, 14)
	var hero := UI.panel(UI.PANEL, 13, UI.LINE)
	welcome.add_child(hero)
	var hero_row := UI.row(UI.margin(hero, 29, 24, 24, 24), 25)
	var intro := UI.column(hero_row, 13)
	intro.custom_minimum_size.x = 360
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.spacer(intro, 1, 7)
	intro.add_child(UI.label("What would you like\nto create today?", 38, UI.TEXT, "heading"))
	intro.add_child(UI.wrapped("Make artwork for any idea. Start with a description, work from a picture, or draw by hand.", 16))
	UI.spacer(intro, 1, 5)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	intro.add_child(actions)
	var assist := UI.button("Create artwork", "Start with a description, picture, or both.", _show_workspace.bind("Create Artwork"), "primary", "plus")
	assist.name = "WelcomeAssist"
	actions.add_child(assist)
	actions.add_child(UI.button("Draw from scratch", "Start with a blank drawing.", _request.bind("new"), "", "pencil"))
	var animate := UI.button("Make an animation", "Draw a sequence of pictures or move separate artwork pieces.", _show_workspace.bind("Animation Studio"), "ghost")
	animate.name = "WelcomeAnimation"
	actions.add_child(animate)
	actions.add_child(UI.button("Find my artwork", "Organize saved artwork and prepare finished exports.", _show_workspace.bind("Artwork Library"), "ghost"))
	actions.add_child(UI.button("Character Production", "Open approved character artwork and all its movements.", _show_workspace.bind("Character Production"), "ghost"))
	var pose := UI.button(Anatomy.WORKSPACE, "Create and pose a 3D character or make a drawing movable.", _show_workspace.bind(Anatomy.WORKSPACE), "ghost")
	pose.name = "WelcomeAnatomy"
	actions.add_child(pose)
	var files := HFlowContainer.new()
	files.add_theme_constant_override("h_separation", 6)
	intro.add_child(files)
	var character_button := UI.button("Create an original character", "Start from an empty page and build an editable body shape.", _show_workspace.bind("Original Character"), "ghost")
	character_button.name = "WelcomeOriginal"
	files.add_child(character_button)
	var fashion := UI.button("Fashion Studio", "Dress and customize a character using available artwork.", _show_workspace.bind("Fashion Studio"), "ghost")
	fashion.name = "WelcomeCharacter"
	files.add_child(fashion)
	files.add_child(UI.button("Open saved work", "Browse saved artwork, characters and animations by picture.", _request.bind("open_any"), "ghost", "folder"))
	var picture_actions := HFlowContainer.new()
	picture_actions.add_theme_constant_override("h_separation", 6)
	intro.add_child(picture_actions)
	picture_actions.add_child(UI.button("Turn a picture into pixel art", "Open the converter. Choose local tools or an AI request.", _show_conversion, "ghost", "import"))
	picture_actions.add_child(UI.button("Turn a picture into an animated sprite", "Prepare parts and make real editable movement.", _open_sprite))
	picture_actions.add_child(UI.button("Create an animation with AI", "Start from a picture or a description and review the online request.", _open_ai_animation))
	picture_actions.add_child(UI.button("Browse reusable artwork", "Use artwork you saved earlier.", _components_browse, "ghost"))
	UI.spacer(intro, 1, 9)
	var preview := UI.panel(UI.INSET, 9, UI.LINE)
	preview.custom_minimum_size.x = 350
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_child(preview)
	var example := UI.column(UI.margin(preview, 8, 8, 8, 8), 6)
	var art := UI.art_preview(Demo.landscape().composite(), Vector2(320, 215))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	example.add_child(art)
	var footer := UI.row(UI.margin(example, 5, 0, 2, 0), 6)
	var caption := UI.column(footer, 0)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_child(UI.label("Moonrise at Alder Reach", 15, UI.TEXT, "heading"))
	caption.add_child(UI.label("Layered example · 96 × 64 px", 12, UI.MUTED))
	footer.add_child(UI.button("Open example", "Explore the five editable layers in this example.", _request.bind("example")))
	var cards := UI.row(welcome, 13)
	var recent := UI.panel(UI.PANEL, 10)
	recent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_child(recent)
	_recent_list = RecentArtwork.new()
	_recent_list.add_theme_constant_override("separation", 3)
	UI.margin(recent, 13, 10, 13, 10).add_child(_recent_list)
	_refresh_recent()
	_welcome_card(cards, "Pixel Art Academy", "Try lessons on drawing, color, animation, and preparing artwork to share.", "Explore the Academy", func() -> void: _learning.open_academy())
	welcome.add_child(UI.label("Start with a creative goal", 18, UI.TEXT, "heading"))
	var goals := HFlowContainer.new()
	goals.add_theme_constant_override("h_separation", 8)
	goals.add_theme_constant_override("v_separation", 7)
	welcome.add_child(goals)
	for workspace in SpecialtyView.GOALS:
		var spec: Array = SpecialtyView.GOALS[workspace]
		var button := UI.button(spec[0], spec[1], _show_workspace.bind(workspace), "ghost")
		button.name = workspace.replace(" ", "").replace("&", "") + "Goal"
		goals.add_child(button)


func _welcome_card(parent: Node, title: String, summary: String, caption: String, action: Callable) -> void:
	var card := UI.panel(UI.PANEL, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var column := UI.column(UI.margin(card, 15, 12, 15, 12), 6)
	column.add_child(UI.label(title, 17, UI.TEXT, "heading"))
	column.add_child(UI.wrapped(summary, 14))
	var button := UI.button(caption, summary, action, "ghost")
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(button)


func _show_workspace(workspace: String, animation_resume := false) -> void:
	if workspace == "Animation Studio" and _animation.view.project and Motion.is_placeholder(_animation.view.project.sequence()):
		workspace = "Character Production"
	if workspace == "Animation Studio" and _animation.draft and not animation_resume:
		_animation.visit()
		return
	if _editor.canvas != null:
		_editor.canvas.finish_gesture()
	if _workspace == "Fashion Studio" and not _fashion_custom:
		_character.flush_name()
	elif _workspace == "Original Character":
		_construction.flush_name()
	if _workspace == "Artwork Library" and workspace != _workspace:
		_library.leave_piece_picker()
	_workspace = workspace
	if workspace == "Draw Artwork" and document == null:
		_install_document(Demo.landscape())
		return
	if workspace == "Fashion Studio" and character == null and not _fashion_custom:
		_install_character(CharacterProfile.new())
	if workspace == "Original Character" and construction == null:
		_install_original(Construction.new())
	_welcome.visible = workspace == "Welcome"
	_editor.visible = _drawing_workspace()
	_editor.set_fashion_layout(workspace == "Fashion Studio" and _fashion_custom)
	_editor.set_animation_layout(_animation.draft != null and _editor.visible, _animation.frame_colors())
	_editor._sprite_strip.visible = _sprite_editor_copy != null and _editor.visible
	_assisted.visible = workspace == "Create Artwork"
	_assisted.activity.go.visible = not _assisted.visible
	_character.visible = workspace == "Fashion Studio" and not _fashion_custom
	_construction.visible = workspace == "Original Character"
	_specialty.view.visible = SpecialtyView.GOALS.has(workspace)
	_library.view.visible = workspace == "Artwork Library"
	_assisted.show_specialty_return(not _specialty.view.workspace.is_empty())
	_components.view.visible = workspace == "Asset Library"
	_animation.view.visible = workspace == "Animation Studio"
	_character_production.visible = workspace == "Character Production"
	if _character_production.visible:
		_character_production.refresh()
	_anatomy.visible = workspace == Anatomy.WORKSPACE
	if _anatomy.visible:
		_anatomy.visit()
	_sprite.visible = workspace == "Sprite Guide"
	_learning.academy.visible = workspace == "Pixel Art Academy"
	if not _animation.view.visible and _animation.view.playing:
		_animation.view.toggle_play()
	if _components.view.visible:
		_components.view.fit = document.asset if document else {}
		_components.view.refresh()
	if _specialty.view.visible:
		_specialty.visit(workspace)
	if _library.view.visible:
		_library.visit()
	_specialty.configure_editor(document)
	for item in _workspace_buttons:
		_workspace_buttons[item].set_pressed_no_signal(item == workspace)
	_learning.workspace_changed(workspace)


func _drawing_workspace() -> bool:
	return _workspace == "Draw Artwork" or (_workspace == "Fashion Studio" and _fashion_custom)


func _open_sprite() -> void:
	if _sprite_editor_copy and document == _sprite_editor_copy:
		_return_sprite_copy()
		return
	_show_workspace("Sprite Guide")
	_sprite.show_step()


func _open_ai_animation() -> void:
	_show_workspace("Create Artwork")
	_assisted.start_animation()


func _open_sprite_picture(image: Image, path: String) -> void:
	_open_sprite()
	_sprite.use_picture(image, path.get_file().get_basename() if not path.is_empty() else "Created artwork", path)


func _open_sprite_drawing(source: Artwork) -> void:
	_open_sprite()
	_sprite.use_drawing(source)


func _edit_sprite_copy(copy: Artwork) -> void:
	if _animation.draft or _sprite_editor_copy:
		_report_problem("Finish the open edit", "Keep or discard the current frame or sprite edit first.")
		return
	_sprite_original = document
	_sprite_editor_copy = copy
	_install_document(copy)


func _return_sprite_copy() -> void:
	if not _sprite_editor_copy or document != _sprite_editor_copy:
		return
	_editor.canvas.finish_gesture()
	_sprite.take_edits(document)
	var original_document := _sprite_original
	_sprite_editor_copy = null
	_sprite_original = null
	if original_document:
		_install_document(original_document)
	else:
		document = null
	_open_sprite()


func _components_browse() -> void:
	_components.browse()


func _show_demo_fashion() -> void:
	_fashion_custom = false
	_show_workspace("Fashion Studio")


func _install_document(value: Artwork, workspace := "Draw Artwork") -> void:
	if _sprite_editor_copy and value != _sprite_editor_copy:
		_report_problem("Finish the sprite preparation first", "Return to the sprite guide using the button above your artwork.")
		return
	if _animation.draft and value != _animation.draft:
		_report_problem("Finish editing the animation picture first", "Keep your frame edits or save the picture separately before opening another drawing.")
		return
	document = value
	_fashion_custom = value.asset.get("kind") == "character" and workspace == "Fashion Studio"
	_show_workspace(workspace)
	_editor.show_document(document)
	_specialty.drawing_opened(document)


func _return_to_specialty() -> void:
	_show_workspace(_specialty.last_workspace)


func _request(action: String) -> void:
	_editor.canvas.finish_gesture()
	match action:
		"animate": _animation.from_drawing(document)
		"make_movable": _anatomy.use_drawing(document)
		"ai_animation":
			if not _assisted.active.is_empty() or _assisted._work:
				_assisted._set_status("Wait for the current request before using another drawing.")
				return
			_show_workspace("Create Artwork")
			_assisted.start_animation(document.dimensions)
			_share_current_drawing()
			_assisted.approved_reference = true
			_assisted._creation.character_name.text = document.title
		"save_approved_character":
			_choose_file("Save approved character as an editable drawing", ART_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
				_save_to.bind(Callable()), _file_stem(document.title if document.title != "Untitled" else "Approved character") + ".pixelstudio")
		"finish_still": _animation.finish_still(document.composite(), {"drawing_size": document.dimensions, "source_path": document.path, "character_name": document.title})
		"sprite_use": _open_sprite_drawing(document)
		"sprite_return": _return_sprite_copy()
		"keep_frame": _animation.keep_frame()
		"return_animation": _animation.visit()
		"save_frame_drawing": _animation.separate_draft()
		"ai_draft_selection": _animation.ai_for_draft_selection()
		"return_specialty": _return_to_specialty()
		"keep_specialty": _specialty.action("keep_draft")
		"assist":
			_specialty.ai_started = false
			_assisted.leave_layer_request()
			_show_workspace("Create Artwork")
		"new": _protect_changes(_new_artwork)
		"open": _protect_changes(_open_project_dialog)
		"open_any": _open_any_dialog()
		"import": _protect_changes(_import_dialog)
		"example": _protect_changes(func() -> void: _install_document(Demo.landscape()))
		"save": _save()
		"save_as": _save(true)
		"export": _export_dialog()
		"duplicate": _duplicate_drawing()
		"scale", "space", "export_size": _size_dialog(action)
		"pieces", "save_piece", "save_layer_piece", "save_area_piece", "save_layers_piece", "save_assembly", "edit_piece_details", "fit_piece", "copy_placed", "update_placed", "remove_placed", "recolor_placed", "raise_piece", "lower_piece", "hide_piece", "custom_fashion", "example_fashion", "copy_custom_drawing":
			_components.action(action)
		_: _layer_work.action(action)


func _animate_picture(picture: Image, path: String) -> void:
	var source := Artwork.new(picture.get_size())
	source.title = "Created artwork"
	source.layers[0] = Artwork.make_layer("Created picture", picture)
	source.protected_path = path
	_animation.from_drawing(source)


func _show_conversion() -> void:
	_assisted.leave_layer_request()
	_show_workspace("Create Artwork")
	_assisted._set_mode(1)


func _choose_assisted_picture(callback: Callable) -> void:
	_choose_file("Choose a picture to work from", "*.png, *.jpg, *.jpeg, *.webp ; PNG, JPEG or WebP picture", FileDialog.FILE_MODE_OPEN_FILE, callback)


func _share_current_drawing() -> void:
	if document == null:
		_assisted._set_status("Open or create a drawing first.")
		return
	if not Artwork.memory_available(Artwork.pixel_bytes(document.dimensions) * 2):
		_assisted._set_status("There is not enough memory to copy this drawing. Try closing another app or use a smaller picture.")
		return
	_editor.canvas.finish_gesture()
	_assisted.set_source(document.composite(), document.title, document.protected_path, document.get_instance_id(), document.revision_number())
	_assisted.drawing_target = _layer_work.target()


func _open_assisted_drawing(picture: Image, original_path: String) -> void:
	var creation := _assisted.result_job.duplicate()
	_protect_changes(func() -> void:
		if not Artwork.memory_available(Artwork.pixel_bytes(picture.get_size())):
			_assisted._set_status("There is not enough room to copy this picture into a new drawing. Try a smaller size.")
			return
		var editable := Artwork.new(picture.get_size())
		editable.title = "Created artwork"
		editable.protected_path = original_path
		editable.layers[0] = Artwork.make_layer("Created picture", picture.duplicate())
		editable.preparation = Artwork.Preparation.clean(Artwork.Preparation.from_request(creation), editable.dimensions)
		_install_document(editable)
		if document == editable:
			_assisted.mark_accepted(creation, editable.title)
		if _specialty.ai_started:
			_specialty._topic_opened()
		_editor.set_notice("Picture opened as one editable layer. Save it as a drawing to keep your work.")
	)


func _add_assisted_layer(picture: Image, selection: Rect2i, drawing_id: int, revision: int) -> void:
	if document == null:
		_assisted._set_status("There is no drawing to add this picture to. Use Open as new drawing.")
		return
	_editor.canvas.finish_gesture()
	var target: Dictionary = _assisted.result_job.get("drawing_target", {})
	if (not target.is_empty() and not _layer_work.current(target)) or (drawing_id != 0 and (drawing_id != document.get_instance_id() or revision != document.revision_number())):
		_assisted._set_status("The drawing has changed since you selected the area. Open this result as a new drawing or start a new selection.")
		return
	var layer := picture
	if not selection.has_area():
		layer = preload("res://src/assisted_art.gd").fit_picture(picture, document.dimensions, _assisted._fit.selected)
		if layer == null:
			_assisted._set_status("This picture does not fit in drawing memory. Open it at a smaller size.")
			return
	var issue := document.add_picture_layer(layer, "Created picture", selection)
	if not issue.is_empty():
		_assisted._set_status(issue)
		return
	var original := str(_assisted.result_job.get("source_path", ""))
	if not original.is_empty() and original not in document.protected_images:
		document.protected_images.append(original)
	_show_workspace("Draw Artwork")
	_editor.show_document(document)
	_editor.set_notice("Picture added as an editable layer. Use Undo to remove the change.")


func _protect_changes(proceed: Callable, allow_discard := true) -> void:
	if document == null or not document.is_dirty():
		proceed.call()
		return
	_confirm_changes(document.title, _save.bind(false, proceed), proceed, allow_discard)


func _protect_character(proceed: Callable, allow_discard := true) -> void:
	_character.flush_name()
	if character == null or not character.dirty():
		proceed.call()
		return
	_confirm_changes(character.title(), _save_character.bind(false, proceed), proceed, allow_discard)


func _confirm_changes(title: String, save_action: Callable, proceed: Callable, allow_discard: bool) -> void:
	var dialog := ConfirmationDialog.new()
	_close_prompt = dialog
	dialog.title = "Save changes?"
	dialog.dialog_text = "“%s” has unsaved changes.\nSave your work before continuing?" % title.left(60)
	if not allow_discard:
		dialog.dialog_text = "Save “%s” first so you can keep the original and make a separate copy." % title.left(45)
	dialog.ok_button_text = "Save and continue"
	if allow_discard:
		dialog.add_button("Discard changes", true, "discard")
	dialog.confirmed.connect(func() -> void:
		dialog.hide()
		dialog.queue_free()
		save_action.call()
	)
	dialog.custom_action.connect(func(_action: StringName) -> void:
		dialog.hide()
		dialog.queue_free()
		proceed.call()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _new_artwork(after := Callable()) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Create artwork"
	dialog.dialog_hide_on_ok = false
	dialog.ok_button_text = "Create artwork"
	dialog.add_cancel_button("Cancel")
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 360
	content.add_theme_constant_override("separation", 8)
	dialog.add_child(content)
	content.add_child(UI.label("Choose a drawing size. A pixel is one small square.\nThe drawing starts with a clear background.", 14, UI.MUTED))
	var preset := OptionButton.new()
	preset.name = "DrawingSizePreset"
	for side in PRESETS:
		preset.add_item("%d × %d pixels" % [side, side])
	preset.add_item("Custom size")
	preset.select(1)
	content.add_child(preset)
	var dimensions := UI.row(content, 8)
	var width := LineEdit.new()
	var height := LineEdit.new()
	for input in [width, height]:
		input.text = "32"
		input.max_length = 5
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	width.placeholder_text = "Width"
	height.placeholder_text = "Height"
	dimensions.add_child(UI.label("Width"))
	dimensions.add_child(width)
	dimensions.add_child(UI.label("Height"))
	dimensions.add_child(height)
	dimensions.hide()
	var error := UI.label("", 13, UI.DANGER)
	content.add_child(error)
	preset.item_selected.connect(func(index: int) -> void:
		dimensions.visible = index == PRESETS.size()
		error.text = ""
		dialog.reset_size()
	)
	dialog.confirmed.connect(func() -> void:
		var size_value := Vector2i.ZERO
		if preset.selected < PRESETS.size():
			size_value = Vector2i.ONE * PRESETS[preset.selected]
		elif width.text.strip_edges().is_valid_int() and height.text.strip_edges().is_valid_int():
			size_value = Vector2i(int(width.text), int(height.text))
		if not Artwork.valid_size(size_value):
			error.text = "Use whole numbers from 1 to 4,096 for width and height."
			return
		dialog.hide()
		dialog.queue_free()
		_install_document(Artwork.new(size_value))
		if after.is_valid():
			after.call()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _size_dialog(action: String) -> void:
	if document == null:
		_report_problem("Choose a drawing first", "Open or create a drawing to use the size tools.")
		return
	var titles := {"scale": "Make the drawing larger or smaller", "space": "Change the amount of drawing space", "export_size": "Choose the size of the finished picture"}
	var dialog := AcceptDialog.new()
	dialog.title = titles[action]
	dialog.dialog_hide_on_ok = false
	dialog.ok_button_text = "Continue to save" if action == "export_size" else "Apply size"
	dialog.add_cancel_button("Cancel")
	var column := UI.column(dialog, 9)
	column.custom_minimum_size.x = 450
	var explanation := "Resize all drawing layers. Making pixels larger does not add detail."
	if action == "space":
		explanation = "Add space or crop the edges. The drawn pixels keep their size."
	elif action == "export_size":
		explanation = "Choose a size for the exported copy. Your drawing keeps its current size."
	column.add_child(UI.label(explanation, 13, UI.MUTED))
	var fields := UI.row(column, 8)
	var width := LineEdit.new()
	var height := LineEdit.new()
	fields.add_child(UI.label("Width"))
	fields.add_child(width)
	fields.add_child(UI.label("Height"))
	fields.add_child(height)
	width.text = str(document.dimensions.x)
	height.text = str(document.dimensions.y)
	width.tooltip_text = "Width in pixels."
	height.tooltip_text = "Height in pixels."
	width.max_length = 4
	height.max_length = 4
	width.name = "ResizeWidth"
	height.name = "ResizeHeight"
	var anchor := OptionButton.new()
	for caption in ["Keep artwork in the center", "Keep artwork at the top left", "Keep artwork at the bottom right"]:
		anchor.add_item(caption)
	column.add_child(anchor)
	anchor.visible = action == "space"
	var images := UI.row(column, 12)
	var original := _size_preview(images, "Current drawing")
	var proposed := _size_preview(images, "Preview")
	var status := UI.label("", 13, UI.ACCENT)
	column.add_child(status)
	original.texture = ImageTexture.create_from_image(_sample_size(document.dimensions, true, Vector2i.ONE))
	original.get_parent().get_node("PixelSize").text = "%d × %d pixels" % [document.dimensions.x, document.dimensions.y]
	var get_size := func() -> Vector2i:
		if not width.text.is_valid_int() or not height.text.is_valid_int():
			return Vector2i.ZERO
		return Vector2i(int(width.text), int(height.text))
	var get_alignment := func() -> Vector2i:
		return [Vector2i.ONE, Vector2i.ZERO, Vector2i.ONE * 2][anchor.selected]
	var refresh := func() -> void:
		var size_value: Vector2i = get_size.call()
		if not Artwork.valid_size(size_value):
			status.text = "Enter a width and height from 1 through 4,096."
			dialog.get_ok_button().disabled = true
			return
		var issue := document.resize_problem(size_value) if action != "export_size" else ""
		proposed.texture = ImageTexture.create_from_image(_sample_size(size_value, action != "space", get_alignment.call()))
		proposed.get_parent().get_node("PixelSize").text = "%d × %d pixels" % [size_value.x, size_value.y]
		dialog.get_ok_button().disabled = not issue.is_empty()
		status.text = issue
		if issue.is_empty() and action == "space" and (size_value.x < document.dimensions.x or size_value.y < document.dimensions.y):
			status.text = "The smaller space can cut off pixels at the edges."
	width.text_changed.connect(func(_text: String) -> void: refresh.call())
	height.text_changed.connect(func(_text: String) -> void: refresh.call())
	anchor.item_selected.connect(func(_index: int) -> void: refresh.call())
	dialog.confirmed.connect(func() -> void:
		var size_value: Vector2i = get_size.call()
		if not Artwork.valid_size(size_value):
			return
		if action != "export_size":
			var issue := document.change_size(size_value, action == "scale", get_alignment.call())
			if not issue.is_empty():
				status.text = issue
				return
		dialog.hide()
		dialog.queue_free()
		if action == "export_size":
			_export_dialog(size_value)
		else:
			_editor.show_document(document)
			_editor.set_notice("Drawing size changed. Use Undo to return to the previous size.")
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	refresh.call()
	dialog.popup_centered()


func _size_preview(parent: Node, caption: String) -> Control:
	var panel := UI.panel(UI.INSET, 6, UI.LINE, 9)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := UI.column(panel, 5)
	column.add_child(UI.label(caption, 14, UI.TEXT, "heading"))
	var dimensions := UI.label("", 12, UI.MUTED)
	dimensions.name = "PixelSize"
	column.add_child(dimensions)
	var picture := UI.art_preview(Artwork.blank(Vector2i.ONE), Vector2(200, 170))
	column.add_child(picture)
	return picture


func _sample_size(target: Vector2i, stretch: bool, alignment: Vector2i) -> Image:
	var factor := minf(1.0, 166.0 / maxi(target.x, target.y))
	var size_value := Vector2i((Vector2(target) * factor).round()).max(Vector2i.ONE)
	var image := Artwork.blank(size_value)
	var offset := Artwork.placement(document.dimensions, target, alignment)
	for y in range(size_value.y):
		for x in range(size_value.x):
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * Vector2(target) / Vector2(size_value)
			var source := Vector2i(at * Vector2(document.dimensions) / Vector2(target)) if stretch else Vector2i(at) - offset
			if document.contains(source):
				image.set_pixel(x, y, document.sample_color(source))
	return image


func _choose_file(heading: String, filter: String, mode: FileDialog.FileMode, handle: Callable, suggested := "", parent: Node = null, settings := {}) -> void:
	var options := settings.duplicate()
	options.mode = mode
	options.suggested = suggested
	if mode == FileDialog.FILE_MODE_SAVE_FILE:
		options.help = suggested.get_extension() in ["png", "gif"]
		if not options.has("preview"):
			options.preview = _save_preview(suggested.get_extension())
		if not options.has("protected") and _drawing_workspace() and document:
			var originals := document.protected_images.duplicate()
			originals.append(document.protected_path)
			options.protected = originals
		var current: String = settings.get("current", "")
		if current.is_absolute_path() and current.get_extension().to_lower() == suggested.get_extension().to_lower():
			options.start = current.get_base_dir()
			options.suggested = current.get_file()
		if suggested.get_extension() in ["pixelfit", "pixelpack", "pixelbackup"]:
			options.new_only = true
	var browser := Browser.new()
	if options.has("node_name"):
		browser.name = options.node_name
	browser.present(self, heading, filter, mode == FileDialog.FILE_MODE_OPEN_FILES, handle, parent if parent else self, options)


func _save_preview(ext: String) -> Image:
	# Only use the artwork that belongs to the active operation.
	if ext in ["pixelbackup", "pixelpack", "json", "pixelskeleton", "pixelpose"]:
		return null
	if ext == "pixelbuild" and construction:
		return Browser.drawing_preview(construction.to_artwork())
	if ext == "pixelcharacter" and character:
		return _character.preview_image()
	if ext == "pixelrig" and _anatomy.flat:
		return Browser.drawing_preview(_anatomy.flat.pose_image(_anatomy.flat.state.pose))
	if ext in ["pixelanatomy", "pixelappearance"]:
		if _anatomy._last_token.get("state") == _anatomy.project.state and not _anatomy._last_token.get("study", true) and not _anatomy.study:
			return _anatomy._last_picture
		return null
	if _workspace == "Sprite Guide":
		return Browser.drawing_preview(_sprite.drawing)
	if _workspace == "Original Character" and construction:
		return Browser.drawing_preview(construction.to_artwork())
	if _workspace == "Fashion Studio" and not _fashion_custom and character:
		return _character.preview_image()
	if _workspace in ["Animation Studio", "Character Production"] and _animation.view.project:
		return Browser.motion_preview(_animation.view.project)
	if SpecialtyView.GOALS.has(_workspace) and _specialty.project:
		return Browser.Files.image({"collection": _specialty.project}, 360)
	if _drawing_workspace():
		return Browser.drawing_preview(document)
	return null


func _open_project_dialog() -> void:
	_choose_file("Open an editable project", ART_FILTER + "\n" + Components.PORTABLE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _open_drawing)


func _open_drawing(file_path: String) -> void:
	var result := Artwork.load_project(file_path)
	if result.has("error"):
		_report_problem("Could not open artwork", "The drawing could not be read. Choose a drawing saved by Pixel Art Studio or try an earlier copy.", result.error)
		return
	var opened: Artwork = result.document
	_install_document(opened, "Fashion Studio" if opened.asset.get("kind") == "character" else "Draw Artwork")
	if document != opened:
		return
	if not document.asset.is_empty():
		document.title = document.asset.name
		_editor._refresh_layers(false)
	_remember(file_path, document.title, "Drawing")
	_editor.set_notice("Opened the editable drawing with all its layers.")


func _open_any_dialog() -> void:
	_choose_file("Open saved work", ART_FILTER + "\n" + CHARACTER_FILTER + "\n" + CONSTRUCTION_FILTER + "\n" + Components.PORTABLE_FILTER + "\n" + AnimationWorkflow.FILTER + "\n" + Specialty.FILTER + "\n" + AnatomyFile.FILTER + "\n" + MovableDrawing.FILTER + "\n*.png,*.jpg,*.jpeg,*.webp,*.gif,*.pixelpose,*.pixelfit ; Pictures and poses", FileDialog.FILE_MODE_OPEN_FILE, _open_saved_path, "", null, {"last_artwork": true})


func _open_saved_path(file_path: String) -> void:
	match file_path.get_extension().to_lower():
		"pixelfit": _equipment(0, file_path)
		AnatomyFile.EXTENSION, AnatomyFile.POSE_EXTENSION, MovableDrawing.EXTENSION: _anatomy.open_path(file_path)
		Collection.EXTENSION: _specialty.protect(_specialty.open.bind(file_path))
		Motion.EXTENSION: _animation.protect(_animation.open_file.bind(file_path))
		PROJECT_EXTENSION, Library.PIECE_EXT, Library.ASSEMBLY_EXT: _protect_changes(_open_drawing.bind(file_path))
		CharacterProfile.EXTENSION: _protect_character(_open_character.bind(file_path))
		Construction.EXTENSION: _protect_original(_open_original.bind(file_path))
		"gif": _animation.protect(_animation._read_gif.bind(file_path))
		"png", "jpg", "jpeg", "webp": _protect_changes(_import_picture.bind(file_path))
		_: _report_problem("Could not open this file", "Choose an editable artwork file. To open a picture, use Import a picture.")


func _import_dialog() -> void:
	_choose_file("Import a picture", "*.png, *.jpg, *.jpeg, *.webp ; PNG, JPEG or WebP picture", FileDialog.FILE_MODE_OPEN_FILE, _import_picture)


func _import_picture(file_path: String) -> void:
	var result := PictureFiles.open_picture(file_path)
	if result.has("error"):
		_report_problem("Could not import picture", result.error)
		return
	var picture: Image = result.image
	var imported := Artwork.new(picture.get_size())
	imported.title = file_path.get_file().get_basename()
	imported.protected_path = file_path
	imported.layers[0] = Artwork.make_layer("Imported image", picture)
	_install_document(imported)
	_editor.set_notice("Picture imported. Save an editable project to keep your changes.")


func _save(force_picker := false, proceed := Callable()) -> void:
	if _animation.draft:
		if force_picker:
			_animation.separate_draft()
		else:
			_animation.keep_frame()
			if not _animation.draft and proceed.is_valid():
				proceed.call_deferred()
		return
	if document == null:
		_report_problem("No artwork to save", "Create or open artwork first.")
		return
	if not force_picker and _components.editing_library(document):
		_components.edit_details(proceed)
		return
	if not force_picker and not document.path.is_empty():
		_save_to(document.path, proceed)
		return
	var extension := PROJECT_EXTENSION
	if not document.asset.is_empty():
		extension = Library.PIECE_EXT if document.asset.kind == "piece" else Library.ASSEMBLY_EXT
	_choose_file("Save editable artwork", ART_FILTER + "\n" + Components.PORTABLE_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		_save_to.bind(proceed), _file_stem(document.title) + "." + extension, null, {"current": document.path})


func _save_to(file_path: String, proceed: Callable) -> void:
	var extension := file_path.get_extension().to_lower()
	if extension not in [PROJECT_EXTENSION, Library.PIECE_EXT, Library.ASSEMBLY_EXT] or (extension != PROJECT_EXTENSION and document.asset.is_empty()):
		_report_problem("Choose an editable drawing file", "Keep the suggested file ending so you can open and edit this drawing later.")
		return
	if _same_path(file_path, document.protected_path) or (document.has_meta("protect_approved") and _animation._protected_reference(file_path, "")):
		_report_problem("Choose a different file name", "That file is the original drawing. Save the copy under a new name.")
		return
	var error := document.save_project(file_path)
	if error != OK:
		_report_problem("Could not save artwork", "There is not enough memory to prepare this drawing. Close another app and try again." if error == ERR_OUT_OF_MEMORY else "Check that the folder has space and that the file is not open in another app. You can also choose another folder.", error_string(error))
		return
	document.mark_saved(file_path)
	if not document.asset.is_empty():
		document.title = document.asset.name
	_remember(file_path, document.title, "Drawing")
	_editor.show_saved_status()
	_learning.record_action("save")
	if proceed.is_valid():
		proceed.call()


func _export_dialog(output_size := Vector2i.ZERO) -> void:
	if document == null:
		_report_problem("No artwork to export", "Create or open artwork first.")
		return
	var size_to_save := document.dimensions if output_size == Vector2i.ZERO else output_size
	if not Artwork.memory_available(Artwork.pixel_bytes(document.dimensions) + Artwork.pixel_bytes(size_to_save) * 2):
		_report_problem("Could not export artwork", "There is not enough memory to prepare this finished picture. Close another app or choose a smaller finished size.")
		return
	_write_finished_image("Export a transparent PNG", document.title, document.protected_path, func() -> Image:
		var picture := document.composite()
		if size_to_save != document.dimensions:
			picture.resize(size_to_save.x, size_to_save.y, Image.INTERPOLATE_NEAREST)
		return picture
	,
		func() -> void: _editor.set_notice("Finished image saved with transparent areas preserved."), document.protected_images)


func _file_stem(title: String) -> String:
	var base := title.validate_filename().strip_edges()
	return base if not base.is_empty() else "Untitled"


func _same_path(left: String, right: String) -> bool:
	if right.is_empty():
		return false
	left = ProjectSettings.globalize_path(left).replace("\\", "/").simplify_path()
	right = ProjectSettings.globalize_path(right).replace("\\", "/").simplify_path()
	return left.nocasecmp_to(right) == 0 if OS.get_name() == "Windows" else left == right


func _duplicate_drawing() -> void:
	if document == null:
		_report_problem("No drawing to duplicate", "Create or open a drawing first.")
		return
	_protect_changes(func() -> void:
		var copy: Artwork = document.copy_for_variation()
		if copy == null:
			_report_problem("Could not duplicate drawing", "There is not enough memory for a second drawing at this size. Close another app and try again.")
			return
		_install_document(copy, "Fashion Studio" if copy.asset.get("kind") == "character" and _workspace == "Fashion Studio" else "Draw Artwork")
		_editor.set_notice("This copy can be saved under a new name.")
	, false)


func _install_character(profile: CharacterProfile, first_step := 0) -> void:
	_fashion_custom = false
	character = profile
	_character.set_profile(profile, first_step)
	if _workspace != "Fashion Studio":
		_show_workspace("Fashion Studio")


func _install_original(profile: Construction) -> void:
	construction = profile
	_construction.set_source(profile)
	if _workspace != "Original Character":
		_show_workspace("Original Character")


func _protect_original(proceed: Callable, allow_discard := true) -> void:
	_construction.flush_name()
	if construction == null or not construction.dirty():
		proceed.call()
		return
	_confirm_changes(construction.title(), _save_original.bind(false, proceed), proceed, allow_discard)


func _request_original(action: String) -> void:
	_construction.flush_name()
	match action:
		"animation_ready": _anatomy.create_ready(construction.to_artwork() if construction.state.built else null)
		"animate": _animation.from_drawing(construction.to_artwork())
		"new":
			_protect_original(func() -> void: _install_original(Construction.new()))
		"open":
			_protect_original(func() -> void:
				_choose_file("Open an original character", CONSTRUCTION_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _open_original)
			)
		"save": _save_original()
		"save_as": _save_original(true)
		"duplicate":
			_protect_original(func() -> void: _install_original(construction.copy_for_variation()), false)
		"draw":
			_protect_changes(_original_drawing_copy)
		"export":
			_write_finished_image("Save a finished original character image", construction.title(), "", func() -> Image:
				var picture := construction.to_artwork()
				return picture.composite() if picture and Artwork.memory_available(Artwork.pixel_bytes(picture.dimensions)) else null
			, func() -> void: _constr_notice("Finished picture saved."))


func _open_original(file_path: String) -> void:
	var result := Artwork.load_project(file_path)
	if result.has("error"):
		_report_problem("Could not open this creation", result.error)
		return
	var profile: Construction = Construction.load_source(result.get("construction"))
	if profile == null or profile.dimensions() != result.document.dimensions:
		_report_problem("Could not open this creation", "Its editable shapes could not be read. Try opening an earlier copy.")
		return
	profile.mark_saved(file_path)
	_install_original(profile)
	_remember(file_path, profile.title(), "Original character")


func _save_original(force_picker := false, proceed := Callable()) -> void:
	if not force_picker and not construction.path.is_empty():
		_save_original_to(construction.path, proceed)
		return
	_choose_file("Save original character", CONSTRUCTION_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		_save_original_to.bind(proceed), _file_stem(construction.title()) + "." + Construction.EXTENSION, null, {"current": construction.path, "protected": [construction.protected_path]})


func _save_original_to(file_path: String, proceed: Callable) -> void:
	if file_path.get_extension().to_lower() != Construction.EXTENSION:
		_report_problem("Choose an original character file", "Keep the suggested file ending so you can reopen the shapes.")
		return
	if _same_path(file_path, construction.protected_path):
		_report_problem("Choose a different file name", "Save the variation under a new name to keep the original.")
		return
	var drawing := construction.to_artwork()
	if drawing == null:
		_report_problem("Could not save creation", "There is not enough memory to prepare its drawing layers. Try a smaller drawing.")
		return
	var error := drawing.save_project(file_path, {"version": Construction.VERSION, "state": construction.state})
	if error != OK:
		_report_problem("Could not save creation", "Close another app to free memory, then try again." if error == ERR_OUT_OF_MEMORY else "Check that there is enough space in the folder and try again.", error_string(error))
		return
	construction.mark_saved(file_path)
	_remember(file_path, construction.title(), "Original character")
	_construction._update_status()
	if proceed.is_valid():
		proceed.call()


func _original_drawing_copy() -> void:
	var drawing := construction.to_artwork()
	if drawing == null:
		_report_problem("Could not open the drawing copy", "There is not enough memory for the painted layers at this size. Try a smaller drawing.")
		return
	_install_document(drawing)
	_editor.set_notice("Drawing copy created. Your construction stays in Original Character.")


func _constr_notice(message: String) -> void:
	_construction.show_status(message)


func _request_character(action: String) -> void:
	_character.flush_name()
	match action:
		"animate": _animation.from_drawing(character.to_artwork())
		"custom_fashion": _components.browse("body")
		"open_custom": _protect_changes(_open_project_dialog)
		"new":
			_protect_character(func() -> void: _install_character(CharacterProfile.new()))
		"open":
			_protect_character(func() -> void:
				_choose_file("Open an editable character", CHARACTER_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _open_character)
			)
		"save": _save_character()
		"save_as": _save_character(true)
		"export":
			_write_finished_image("Save a finished character image", character.title(), "", _character.preview_image,
				func() -> void: _character.show_notice("Finished image saved. Your character choices are still here."))
		"duplicate":
			_protect_character(func() -> void: _install_character(character.copy_for_variation(), 5), false)
		"draw":
			_protect_changes(func() -> void:
				_install_document(character.to_artwork())
				_editor.set_notice("Drawing copy created. Your original is still in Fashion Studio.")
			)


func _open_character(file_path: String) -> void:
	var result := CharacterProfile.load_character(file_path)
	if result.has("error"):
		_report_problem("Could not open character", result.error)
		return
	_install_character(result.character)
	_remember(file_path, character.title(), "Character")


func _save_character(force_picker := false, proceed := Callable()) -> void:
	if character == null:
		_report_problem("No character to save", "Create a character first.")
		return
	if not force_picker and not character.path.is_empty():
		_save_character_to(character.path, proceed)
		return
	_choose_file("Save an editable character", CHARACTER_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		_save_character_to.bind(proceed), _file_stem(character.title()) + "." + CharacterProfile.EXTENSION, null, {"current": character.path, "protected": [character.protected_path]})


func _save_character_to(file_path: String, proceed: Callable) -> void:
	if file_path.get_extension().to_lower() != CharacterProfile.EXTENSION:
		_report_problem("Choose an editable character file", "Keep the suggested file ending so you can change this character later.")
		return
	if _same_path(file_path, character.protected_path):
		_report_problem("Choose a different file name", "That file is the original character. Save this copy under a new name.")
		return
	var status := Artwork.write_local(file_path, character.serialize())
	if status != OK:
		_report_problem("Could not save character", "Choose a folder you can save to. If this file is open in another app, close it and try again.", error_string(status))
		return
	character.mark_saved(file_path)
	_character.refresh_preview()
	_remember(file_path, character.title(), "Character")
	if proceed.is_valid():
		proceed.call()


func _write_finished_image(heading: String, title: String, protected_path: String, render: Callable, done: Callable, protected_images: Array[String] = [], preview: Image = null) -> void:
	_choose_file(heading, PNG_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		func(file_path: String) -> void:
			if file_path.get_extension().to_lower() != "png":
				_report_problem("Choose a PNG picture", "Keep the suggested PNG file ending for the finished picture.")
				return
			if _same_path(file_path, protected_path) or protected_images.any(func(path: String) -> bool: return _same_path(file_path, path)):
				_report_problem("Choose a different file name", "That is the original picture. Save the finished picture under a new name.")
				return
			var picture: Image = render.call()
			var png := picture.save_png_to_buffer() if picture else PackedByteArray()
			var error := Artwork.write_local(file_path, png) if not png.is_empty() else ERR_CANT_CREATE
			if error != OK:
				_report_problem("Could not save finished image", "Choose a folder with enough space. If this file is open in another app, close it and try again.", error_string(error))
				return
			_last_export = file_path
			Browser.remember_artwork(_artwork_locations().data, file_path)
			_learning.record_action("export")
			done.call()
	, _file_stem(title) + "-finished.png", null, {"preview": preview if preview else _save_preview("png"), "protected": [protected_path] + protected_images})


func _load_preferences() -> void:
	if preferences_path.is_empty():
		return
	var settings := ConfigFile.new()
	if settings.load(preferences_path) != OK:
		return
	_tips = settings.get_value("help", "tips", true) == true
	var sources: Variant = settings.get_value("files", "approved_sources", {})
	if sources is Dictionary:
		approved_sources = sources
	var recent: Variant = settings.get_value("files", "recent", [])
	if recent is Array:
		for entry in recent:
			if _recent.size() >= 5:
				break
			if entry is Dictionary and entry.get("path") is String and entry.get("title") is String and entry.get("kind") in ["Drawing", "Character", "Original character", "Animation", "Movable drawing", "3D character", "Equipment", "Body pose", "Collection"]:
				_recent.append(entry)


func _save_preferences() -> void:
	if preferences_path.is_empty():
		return
	var settings := ConfigFile.new()
	settings.set_value("help", "tips", _tips)
	settings.set_value("files", "recent", _recent)
	settings.set_value("files", "approved_sources", approved_sources)
	var status := Artwork.write_local(ProjectSettings.globalize_path(preferences_path), settings.encode_to_text().to_utf8_buffer())
	if status != OK:
		print_verbose("Could not save workspace preferences: " + error_string(status))


func _remember(file_path: String, title: String, kind: String) -> void:
	if not preferences_path.is_empty() and file_path.is_absolute_path():
		_folder = file_path.get_base_dir()
		Browser.remember_artwork(_artwork_locations().data, file_path)
	if _library and (not preferences_path.is_empty() or artwork_library_path != "user://artwork-index"):
		_library.remember(file_path, title)
	_recent = _recent.filter(func(entry: Dictionary) -> bool: return not _same_path(file_path, entry.path))
	_recent.push_front({"path": file_path, "title": title, "kind": kind})
	if _recent.size() > 5:
		_recent.pop_back()
	_refresh_recent()
	_save_preferences()


func _apply_guidance(value: int) -> void:
	_editor.set_extra_tips(value < 2 and _tips)
	_character.set_extra_tips(value < 2 and _tips)


func _checklists() -> void:
	if _checklist_window and is_instance_valid(_checklist_window.dialog):
		return
	var scope := _library.view.project
	if _workspace == "Artwork Library" and _library.catalog and not scope.is_empty():
		var project := _library.catalog.group(scope, true)
		_checklist_window = ChecklistView.new()
		_checklist_window.open(self, project.get("name", "artwork project"), project.get("checklists", []), _learning.data.templates,
			func(rows: Array) -> bool: return _library.catalog.update_project(scope, {"checklists": rows}), _learning.save_templates, _library._selected())
	elif _workspace in ["Animation Studio", "Character Production"] and _animation.view.project:
		var project := _animation.view.project
		_checklist_window = ChecklistView.new()
		_checklist_window.open(self, project.name, project.checklists, _learning.data.templates, project.set_checklists, _learning.save_templates)
	elif _drawing_workspace() and document:
		_checklist_window = ChecklistView.new()
		_checklist_window.open(self, document.title, document.checklists, _learning.data.templates, document.set_checklists, _learning.save_templates)
	else:
		_report_problem("Choose artwork for a checklist", "Open an editable drawing or animation, or choose a project in Artwork Library.")


func _artwork_readiness() -> void:
	var facts: Array[String] = []
	var collection := _specialty.project
	if collection and SpecialtyView.GOALS.has(_workspace):
		if _workspace == "Tileset Studio":
			facts.append("%d test cells have a side label that differs from a neighbor." % collection.conflicts().size())
		elif _workspace == "Connected Sections":
			var layout := Collection.section_checks(collection.entries("section"))
			facts.append("The overview has %d shared edges, %d overlapping pairs, and %d uncovered positions." % [layout.neighbors.size(), layout.overlaps, layout.gaps])
		facts.append("The editable collection is saved." if not collection.path.is_empty() and FileAccess.file_exists(collection.path) and not collection.is_dirty() else "Save the editable collection to keep current changes.")
	Readiness.open(self, document if _drawing_workspace() else null, _animation.view.project if _workspace == "Animation Studio" else null, facts, _last_export)


func _open_practice(id: String) -> void:
	if is_instance_valid(_practice_window):
		_practice_window.grab_focus()
		return
	var folder := learning_home.path_join("practice").path_join(id)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		_report_problem("Could not open a practice window", "Choose a writable personal folder before opening a separate exercise.")
		return
	var window := Window.new()
	_practice_window = window
	window.title = "Pixel Art Studio · Separate practice"
	window.size = Vector2i(get_window().size).min(Vector2i(1240, 820))
	window.transient = true
	window.exclusive = true
	add_child(window)
	var practice = get_script().new()
	practice.practice_session = true
	practice.practice_lesson = id
	practice.personal_folder = folder
	practice.learning_home = learning_home
	practice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(practice)
	window.close_requested.connect(practice._close_studio)
	window.tree_exited.connect(func() -> void:
		_learning.load_progress()
		if _workspace == "Pixel Art Academy":
			_learning.build_academy()
	)
	window.popup_centered()
	practice._prepare_practice(id)


func _prepare_practice(id: String) -> void:
	if id in ["pose_in_3d", "move_a_drawing"]:
		_show_workspace(Anatomy.WORKSPACE)
		var saved_character := personal_folder.path_join("exercise.pixelrig" if id == "move_a_drawing" else "exercise.pixelanatomy")
		if FileAccess.file_exists(saved_character):
			_anatomy.open_path(saved_character)
		elif id == "move_a_drawing":
			_anatomy._practice_flat()
		_learning.start(id)
		return
	var file := personal_folder.path_join("exercise.pixelstudio")
	var source := Artwork.load_project(file) if FileAccess.file_exists(file) else {}
	if source.has("document"):
		_install_document(source.document)
	else:
		var exercise := Artwork.new(Vector2i(56, 38))
		exercise.title = "Academy practice"
		if id in ["light", "layers", "reuse", "animation", "composition"]:
			exercise.layers[0].image = Learning.example_image(Lessons.LESSONS[id][5])
		exercise.mark_clean()
		_install_document(exercise)
	if id in ["ai", "conversion", "providers"]:
		var image := Learning.example_image("bottle")
		var path := personal_folder.path_join("Artwork").path_join("practice-picture.png")
		Artwork.write_local(path, image.save_png_to_buffer())
		_assisted.set_source(image, "Academy example", path)
		if id == "conversion":
			_show_conversion()
	if id in ["animation", "produce_character"]:
		var saved_animation := personal_folder.path_join("exercise.pixelmotion")
		if FileAccess.file_exists(saved_animation):
			_animation.open_file(saved_animation)
		else:
			var result := SpriteGuide.Builder.build(document, {"title": "Practice bounce", "description": "Bouncing ball", "direction": "Front", "pattern": 5, "main": 0, "alternate": 0, "count": 9, "ms": 90, "amount": 5.0, "cycles": 1, "ground": 33})
			if result.has("project"):
				_animation._show_project(result.project)
		if id == "produce_character":
			_show_workspace("Character Production")
	_learning.start(id)


func _save_practice_progress() -> bool:
	if not practice_session:
		return false
	var saved := true
	if practice_lesson == "pose_in_3d":
		saved = _anatomy.project.save(personal_folder.path_join("exercise.pixelanatomy")) == OK
	elif practice_lesson == "move_a_drawing" and _anatomy.flat:
		saved = _anatomy.flat.save(personal_folder.path_join("exercise.pixelrig")) == OK
	var practice_drawing := _sprite_original if _sprite_original else document
	if practice_drawing:
		saved = practice_drawing.save_project(personal_folder.path_join("exercise.pixelstudio")) == OK and saved
	if _animation.view.project:
		var practice_animation: Motion = _animation.view.project.variation()
		practice_animation.name = _animation.view.project.name
		saved = practice_animation.save(personal_folder.path_join("exercise.pixelmotion")) == OK and saved
	elif _anatomy.take:
		var captured_practice: Motion = _anatomy.take.variation()
		captured_practice.name = _anatomy.take.name
		saved = captured_practice.save(personal_folder.path_join("exercise.pixelmotion")) == OK and saved
	return saved


func _close_practice() -> void:
	if not _save_practice_progress():
		_closing = false
		_report_problem("Practice is still open", "Your practice copy could not be saved. Check the available space and try again. Your recovery copies are still available.")
		return
	_learning.pause()
	_recovery.finish_session()
	get_window().queue_free()


func _refresh_recent() -> void:
	_recent_list.reset()
	for child in _recent_list.get_children():
		_recent_list.remove_child(child)
		child.queue_free()
	_recent_list.add_child(UI.label("Recently opened or saved", 17, UI.TEXT, "heading"))
	if _recent.is_empty():
		_recent_list.add_child(UI.wrapped("Drawings, characters, and animations will appear here after you open or save them.", 13))
		return
	for entry in _recent:
		var button := UI.button("%s · %s" % [entry.path.get_file().get_basename(), entry.kind], entry.title + "\n" + entry.path, _open_recent.bind(entry.path), "ghost", "file")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_recent_list.add_shortcut(button, entry.path)


func _open_recent(file_path: String) -> void:
	if not FileAccess.file_exists(file_path):
		_recent = _recent.filter(func(entry: Dictionary) -> bool: return not _same_path(file_path, entry.path))
		_refresh_recent()
		_save_preferences()
		_report_problem("Could not find this file", "It may have moved. Choose Open saved work to look for it.")
		return
	_open_saved_path(file_path)


func _report_problem(heading: String, explanation: String, diagnostic := "") -> void:
	if not diagnostic.is_empty():
		print_verbose(diagnostic)
	var dialog := AcceptDialog.new()
	dialog.title = heading
	dialog.dialog_text = explanation
	var message := dialog.get_label()
	message.set_anchors_preset(Control.PRESET_TOP_LEFT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 388
	message.size.x = 388
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(420, 132))


func _quick_start() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Quick start"
	dialog.ok_button_text = "Done"
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(470, 410)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	dialog.add_child(scroll)
	var sections := UI.column(scroll, 6)
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tips := CheckBox.new()
	tips.text = "Show extra guidance"
	tips.button_pressed = _tips
	tips.tooltip_text = "Show extra explanations beside drawing and character controls."
	tips.toggled.connect(_change_tips)
	sections.add_child(tips)
	for item in [
		["Make a small drawing", "A pixel is one square of color. Try a new 32 × 32 drawing for a tiny icon, or pick your own width and height. Set a main color, use Pencil for a shape, add a darker edge, then try a small bright highlight. The palette holds colors you can use again."],
		["See the picture at different sizes", "Scroll to zoom. Hold Space and drag to move the view. Fit view puts the whole drawing on screen. Resize artwork scales the colored pixels. Change canvas size adds or removes space around them. Export size sets the size of a finished copy."],
		["Draw on clear sheets", "The checker pattern shows clear space. Imagine the sky, buildings, and lights on separate sheets. Add a layer for each or choose Build in layers to make a plan. Use the eye to hide a layer and Lock to protect it."],
		["Change only part of a picture", "Use Box Selection or trace with Freehand Selection. Try drawing inside the selection. Adjust artwork helps move, flip, turn, recolor, or add lighting. Clear the selection when you are ready to draw anywhere. Undo reverses a change."],
		["Turn a photo into pixel artwork", "Open Create Artwork and choose Convert a picture. Pick a PNG or JPEG. Preview fewer pixels and colors, open an editable copy, and use a selection or Remove the background to keep one part. The source picture stays available."],
		["Create with optional AI", "In Create Artwork, choose Offline AI to set up a compatible model. After installation you can describe a picture without internet access. Online AI sends the description and any chosen pictures to the service after you approve the request and see an estimated cost. Open a result as editable artwork or place it on a layer."],
		["Reuse a piece or dress a character", "Save selected pixels or layers with Save for reuse. Open Reusable artwork and choose Add to my drawing. Search the full Artwork Library to find more saved pieces. Mark a hand grip or door threshold to help line pieces up. Start an original body or bring your own before adding clothes or gear."],
		["Make a moving picture", "Send a drawing to Animation Studio. Give the movement a name, duplicate the first picture, and move or redraw one part. Play the preview and adjust the time for each picture. Save the editable animation and export a sprite sheet or animated PNG."],
		["Build terrain and maps", "Terrain Studio shows copies of a texture next to each other so you can fix the joins. In Tileset Studio, name which edges will meet. In Connected Sections, start with an overview, assign a patch of space to a detailed drawing, and compare its edges with the next section."],
		["Organize and share artwork", "Add saved work to a project or collection in Artwork Library. Save keeps layers and other editable parts. Export makes a finished picture. Use a portable project to move editable work to another computer. Make a backup and check the list of included files before restoring it."],
		["Find an unsaved drawing after an interruption", "Choose Recover artwork when the button appears. Pick a work copy and give it a new name with Save. Open last saved takes you to the file you saved yourself."],
	]:
		sections.add_child(UI.label(item[0], 16, UI.TEXT, "heading"))
		sections.add_child(UI.wrapped(item[1], 14, UI.MUTED))
		UI.spacer(sections, 1, 2)
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _change_tips(enabled: bool) -> void:
	_tips = enabled
	_apply_guidance(_learning.level)
	_save_preferences()


func _unhandled_key_input(event: InputEvent) -> void:
	if _closing:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_N: _workspace_action("new")
			KEY_O: _workspace_action("open_any")
			KEY_S: _workspace_action("save_as" if event.shift_pressed else "save")
			KEY_Z:
				if _workspace == Anatomy.WORKSPACE:
					_anatomy._history(event.shift_pressed)
				elif SpecialtyView.GOALS.has(_workspace):
					_specialty.action("redo" if event.shift_pressed else "undo")
				elif _workspace == "Animation Studio":
					_animation.action("redo" if event.shift_pressed else "undo")
				elif _drawing_workspace():
					if event.shift_pressed:
						_editor.redo()
					else:
						_editor.undo()
				elif _workspace == "Fashion Studio":
					if event.shift_pressed:
						_character.redo()
					else:
						_character.undo()
				elif _workspace == "Original Character":
					if event.shift_pressed:
						_construction.redo()
					else:
						_construction.undo()
			KEY_Y:
				if _workspace == Anatomy.WORKSPACE:
					_anatomy._history(true)
				elif SpecialtyView.GOALS.has(_workspace):
					_specialty.action("redo")
				elif _workspace == "Animation Studio":
					_animation.action("redo")
				elif _drawing_workspace():
					_editor.redo()
				elif _workspace == "Fashion Studio":
					_character.redo()
				elif _workspace == "Original Character":
					_construction.redo()
			KEY_A, KEY_C, KEY_X, KEY_V, KEY_D:
				if _workspace == "Animation Studio" and event.keycode in [KEY_C, KEY_V]:
					_animation.action("copy_frames" if event.keycode == KEY_C else "paste_frames")
					get_viewport().set_input_as_handled()
					return
				if not _drawing_workspace():
					return
				_editor.perform({KEY_A: "select_all", KEY_C: "copy", KEY_X: "cut", KEY_V: "paste", KEY_D: "select_none"}[event.keycode])
			_: return
		get_viewport().set_input_as_handled()
	elif _workspace == "Animation Studio" and not event.alt_pressed:
		match event.keycode:
			KEY_SPACE: _animation.view.toggle_play()
			KEY_LEFT: _animation.action("previous")
			KEY_RIGHT: _animation.action("next")
			KEY_DELETE: _animation.action("delete_frames")
			_: return
		get_viewport().set_input_as_handled()
	elif _drawing_workspace() and not event.alt_pressed:
		if event.keycode == KEY_DELETE:
			_editor.perform("delete")
			get_viewport().set_input_as_handled()
		elif _editor.select_tool_shortcut(event.keycode):
			get_viewport().set_input_as_handled()


func _workspace_action(action: String) -> void:
	if _closing:
		return
	if action == "close":
		_close_studio()
		return
	if action == "open_any":
		_open_any_dialog()
		return
	if action == "artwork_folders":
		_show_artwork_locations()
		return
	if action == "unified_export":
		if _workspace == Anatomy.WORKSPACE:
			_anatomy.open_take("open")
			return
		_library.export_from(_workspace)
		return
	if action in ["save", "save_as"] and not _drawing_workspace() and _workspace not in [Anatomy.WORKSPACE, "Animation Studio", "Character Production", "Fashion Studio", "Original Character"] and not SpecialtyView.GOALS.has(_workspace):
		_report_problem("Choose what to save", "Open your drawing, character or animation first. You can save it from the File menu there.")
		return
	if _workspace == "Artwork Library" and action in ["open", "new"]:
		_library.action("add" if action == "open" else "project")
		return
	if _workspace == Anatomy.WORKSPACE:
		match action:
			"new": _anatomy.new_work()
			"open": _anatomy.open_picker()
			"save", "save_as": _anatomy.save(action == "save_as")
			"save_take", "save_take_as": _anatomy._save_take(Callable(), action == "save_take_as")
			"export": _anatomy.open_take("open")
	elif _workspace in ["Animation Studio", "Character Production"]:
		_animation.action(action)
	elif SpecialtyView.GOALS.has(_workspace):
		_specialty.action(action)
	elif _workspace == "Fashion Studio" and not _fashion_custom:
		_request_character(action)
	elif _workspace == "Original Character":
		_request_original(action)
	else:
		_request(action)


func _close_studio() -> void:
	if _closing or (is_instance_valid(_close_prompt) and _close_prompt.visible and not _close_prompt.is_queued_for_deletion()):
		return
	if is_instance_valid(_practice_window):
		_practice_window.grab_focus()
		return
	if is_instance_valid(_anatomy.guide) and _anatomy.guide.visible:
		_anatomy.guide._say("Keep your draft or choose Cancel before closing the studio.")
		return
	if _focus_open_dialog():
		return
	_editor.canvas.finish_gesture()
	if _assisted._active_provider and not _assisted.activity.stopping:
		_confirm_stop_and_close()
		return
	_drain_and_review()


func _focus_open_dialog() -> bool:
	# A second exclusive dialog would take focus from the current decision.
	for child: Window in find_children("*", "Window", true, false):
		if child.exclusive and child.visible and not child.is_queued_for_deletion() and not child is PopupMenu:
			child.grab_focus()
			return true
	return false


func _confirm_stop_and_close() -> void:
	var provider := _assisted._active_provider
	var question := ConfirmationDialog.new()
	_close_prompt = question
	question.title = "Artwork is still being created"
	question.ok_button_text = "Stop waiting and close"
	if provider.online:
		question.dialog_text = "Stop waiting for %s? A submitted request can still finish and cost money. If you want the result here, keep waiting." % provider.provider_title
	elif provider == _assisted.comfy:
		question.dialog_text = "Stop waiting? The workflow may keep running on the server."
	else:
		question.dialog_text = "Stop creating this local picture? Your existing artwork will stay unchanged."
		question.ok_button_text = "Stop and close"
	question.cancel_button_text = "Keep waiting"
	question.canceled.connect(question.queue_free)
	question.confirmed.connect(func() -> void:
		question.hide()
		question.queue_free()
		# Completion may have arrived while the question was open.
		if _assisted._active_provider == provider:
			_assisted._cancel()
		_drain_and_review()
	)
	add_child(question)
	question.popup_centered_clamped(Vector2i(510, 195))


func _writes_pending() -> bool:
	return _assisted._work != null or not _assisted.active.is_empty() or _assisted.offline_install.busy \
		or _animation._worker != null or _specialty._worker != null or _components._worker != null \
		or _library._thread != null or _anatomy._busy or _anatomy.render.busy()


func _drain_and_review() -> void:
	if _closing:
		return
	_closing = true
	if _assisted._conversion_task:
		_assisted._cancel()
	_assisted.offline_install.stop_after_current_step()
	if _anatomy._busy or _anatomy.render.busy():
		_anatomy.cancel()
	# Let main-thread completion handlers commit results, report errors and
	# update dirty state before asking which documents to save.
	if _writes_pending():
		var window := get_window()
		var before := window.title
		window.title = "Finishing work before closing…"
		window.gui_disable_input = true
		var deadline := Time.get_ticks_msec() + 30000
		while _writes_pending() and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		window.gui_disable_input = false
		window.title = before
		if _writes_pending():
			_closing = false
			_report_problem("Pixel Art Studio is still open", "A job is still running. Wait for it to finish or stop it, then close again. Your work is still open.")
			return
	_closing = false
	if _focus_open_dialog():
		return
	if _assisted._unarchived_result:
		_show_workspace("Create Artwork")
		_report_problem("Keep your result before closing", "History could not save your result. Save a separate copy or choose Reject to give it up, then close again.")
		return
	if practice_session:
		_close_practice()
		return
	_review_close()


func _review_close() -> void:
	if _sprite_editor_copy:
		_return_sprite_copy()
		if _sprite_editor_copy:
			_report_problem("Finish your sprite first", "Return to the sprite editor and finish or cancel the current edits before closing.")
			return
		_review_close()
		return
	if _animation.draft:
		var finish := func() -> void:
			_animation._finish_draft(false)
			_close_studio()
		if _animation.draft.is_dirty():
			_confirm_changes(_animation.draft.title, func() -> void:
				_animation.keep_frame()
				if not _animation.draft:
					_close_studio()
			, finish, true)
		else:
			finish.call()
		return
	_protect_changes(func() -> void:
		_protect_character(func() -> void: _protect_original(func() -> void:
			_animation.protect(_specialty.protect.bind(_sprite.protect.bind(_anatomy.protect.bind(_finish_close))))
		))
	)


func _finish_close() -> void:
	if _closing:
		return
	if _writes_pending():
		_close_studio()
		return
	_closing = true
	if practice_session:
		_close_practice()
		return
	if not _library.pending.is_empty():
		_library._ensure_catalog()
		_library._sync()
	_recovery.set_process(false)
	_recovery.finish_session()
	_animation.view.playing = false
	_anatomy.release_graphics()
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
	get_tree().quit()


func _exit_tree() -> void:
	if not practice_session and get_tree().root.get_child_count() <= 1:
		for key in ["studio_icons", "studio_fonts", "studio_scout", "studio_anatomy"]:
			Engine.remove_meta(key)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _editor and not practice_session:
		# Window notifications can arrive during tree traversal. A save or
		# charge warning needs to add a dialog after the tree is unlocked.
		_close_studio.call_deferred()
