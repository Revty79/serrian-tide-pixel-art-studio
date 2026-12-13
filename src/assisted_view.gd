extends VBoxContainer

signal choose_picture(callback: Callable)
signal use_drawing_requested
signal open_drawing_requested(picture: Image, protected_path: String)
signal add_layer_requested(picture: Image, selection: Rect2i, source_id: int, source_revision: int)
signal plan_requested
signal draw_requested
signal specialty_requested
signal placement_requested(picture: Image, job: Dictionary)
signal reusable_requested(picture: Image, job: Dictionary)
signal animate_requested(picture: Image, original_path: String)
signal sprite_requested(picture: Image, original_path: String)
signal open_sprite_guide
signal pose_requested(picture: Image, job: Dictionary)
signal gif_requested(bytes: PackedByteArray, job: Dictionary)
signal save_gif_requested(bytes: PackedByteArray)
signal finish_picture_requested(picture: Image, job: Dictionary)
signal help_requested(topic: String, parent: Node)

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")
const Selection = preload("res://src/art_selection.gd")
const UI = preload("res://src/studio_style.gd")
const Preview = preload("res://src/assisted_preview.gd")
const Convert = preload("res://src/picture_conversion.gd")
const ConversionOptions = preload("res://src/picture_conversion_options.gd")
const ConversionTask = preload("res://src/conversion_task.gd")
const Guide = preload("res://src/assisted_guide.gd")
const CreationStatus = preload("res://src/creation_status.gd")
const Provider = preload("res://src/image_provider.gd")
const OpenAI = preload("res://src/openai_image_provider.gd")
const WebProvider = preload("res://src/web_image_provider.gd")
const ComfyProvider = preload("res://src/comfy_image_provider.gd")
const MotionProject = preload("res://src/animation_project.gd")
const ProviderPanel = preload("res://src/ai_provider_panel.gd")
const History = preload("res://src/assisted_history.gd")
const Dialogs = preload("res://src/assisted_dialogs.gd")
const Offline = preload("res://src/offline_image_provider.gd")
const OfflineInstall = preload("res://src/offline_install.gd")
const OfflineSetup = preload("res://src/offline_setup.gd")
const OfflineCatalog = preload("res://src/offline_catalog.gd")
const Vault = preload("res://src/windows_credential.gd")
const CreationOptions = preload("res://src/assisted_creation_options.gd")
const Sprites = preload("res://src/animated_sprite.gd")
const MODE_HELP := [
	"Describe any artwork you can imagine. You can leave the extra choices blank.",
	"Start with the original detail and colors. Change either to give the picture a pixel-art look.",
	"Choose the drawing or picture you want to change and describe what should look different.",
	"Choose your picture, then drag a rectangle on the left preview to mark what should change.",
	"Use a picture or past result as a starting point and describe what to vary.",
	"Choose up to three references and describe which colors, shapes, or other details to keep.",
]
const OPTIONS := ["Art style", "Level of detail", "Viewing angle", "Light", "Colors", "Background description", "Intended use", "Details to avoid"]

var history_directory := "user://creation-history"
var practice_only := false
var _vault: Vault
var offline_directory := "user://offline-ai"
var store: History
var cloud: OpenAI
var comfy: ComfyProvider
var provider_preferences := ConfigFile.new()
var prompt_override := ""
var _override_context := ""
var reference_destination := {}
var character_preparation := {}
var _unarchived_result := false
var approved_motion: MotionProject
var approved_reference := false
var _automatic_reference := ""
var offline_install: OfflineInstall
var provider: Provider
var pictures: Array[Image] = []
var names: Array[String] = []
var source_path := ""
var source_id := 0
var source_revision := 0
var area := Rect2i()
var mode := 0
var result: Image
var prepared: Image
var active: Dictionary = {}
var result_job: Dictionary = {}
var layer_context: Dictionary = {}
var pose_context := {}
var animation_request := false
var animation_result := PackedByteArray()
var animation_preview := {}
var animation_destination := {}
var _size_choices := {}
var _quality_choices := {}
var _custom_sizes := {}
var _finished_chosen := false
var _gif_playing := false
var _gif_elapsed := 0.0
var _gif_plays := 0
var _gif_controls: HBoxContainer
var _gif_seek: HSlider
var _gif_play: Button
var _gif_info: Label
var _finish_picture: Button
var drawing_target: Dictionary = {}
var current_drawing_target: Callable
var options: Dictionary = {}
var _providers: Array[Provider] = []
var _work: Thread
var _work_done: Callable
var _reservation := -1

var _method: OptionButton
var _provider_menu: OptionButton
var _mode_help: Label
var _prompt: TextEdit
var _prompt_tools: HBoxContainer
var _ai_choices: VBoxContainer
var _ai_reinterpret: CheckButton
var _source_names: Label
var _source_info: Label
var _status: Label
var _price: Label
var _history_button: Button
var _build_layers_button: Button
var _ask: Button
var activity: CreationStatus
var _active_provider: Provider
var _specialty_return: Button
var _local: Button
var _conversion: ConversionOptions
var _conversion_task: ConversionTask
var _conversion_revision := 0
var _conversion_area := Rect2i()
var _sample_background := false
var _inspection: HFlowContainer
var _inspection_scale := 0.0
var _inspection_center := Vector2(0.5, 0.5)
var _inspection_note: Label
var _inspect_area: Button
var _compare: Button
var _compare_original := false
var _update_size: Button
var _extra_result_actions: CheckButton
var _extra_result_rows: Array[Control] = []
var _choose_more: Button
var _variation: Button
var _pixelate_result: Button
var part_guide
var return_part: Button
var _accept_new: Button
var _accept_layer: Button
var _place_result: Button
var _make_reusable: Button
var _animate: Button
var _leave_layer: Button
var _reject: Button
var _protect: CheckButton
var _format: HBoxContainer
var _size: OptionButton
var _quality: OptionButton
var _creation: CreationOptions
var _display_size: LineEdit
var _gif_review: Button
var _gif_save: Button
var _animation_mode_button: Button
var _before: Preview
var _after: Preview
var _before_label: Label
var _after_label: Label
var _fit: OptionButton
var _width: SpinBox
var _height: SpinBox
var _dialogs: Dialogs


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	store = History.new(history_directory)
	_dialogs = Dialogs.new()
	_dialogs.set_as_top_level(true)
	_dialogs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogs.theme = theme
	add_child(_dialogs)
	_build_header()
	if not activity:
		activity = CreationStatus.new()
		add_child(activity)
		activity.go.hide()
	activity.stop_requested.connect(_cancel)
	var body := UI.row(self, 9)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_settings(body)
	_build_review(body)
	cloud = OpenAI.new()
	register_provider(cloud)
	var settings := ConfigFile.new()
	if settings.load(history_directory.path_join("image-choices.cfg")) == OK:
		_creation.model.select(clampi(int(settings.get_value("openai", "model", 0)), 0, 1))
	_creation.model.item_selected.connect(func(index: int) -> void:
		if DirAccess.make_dir_recursive_absolute(history_directory) == OK:
			settings.set_value("openai", "model", index)
			settings.save(history_directory.path_join("image-choices.cfg"))
	)
	_vault = Vault.new("" if practice_only else ProjectSettings.globalize_path(history_directory).get_base_dir().path_join("openai-credential.dpapi"))
	if _vault.exists():
		var restored := _vault.restore()
		if not restored.is_empty():
			cloud.connect_key(restored)
	offline_install = OfflineInstall.new()
	offline_install.directory = offline_directory
	add_child(offline_install)
	for model: String in OfflineCatalog.SUPPORTED_MODELS:
		register_provider(Offline.new(offline_install, model))
	if FileAccess.file_exists(offline_install.directory.path_join("settings.cfg")):
		_select_offline_model(offline_install.selected_model)
	provider_preferences.load(history_directory.path_join("providers.cfg"))
	for id in ["gemini", "stability", "flux"]:
		var service := WebProvider.new(id)
		service.pick_model(int(provider_preferences.get_value(id, "model", 0)))
		register_provider(service)
		var key := provider_vault(service).restore()
		if not key.is_empty():
			service.connect_key(key)
	comfy = ComfyProvider.new()
	register_provider(comfy)
	var address: String = provider_preferences.get_value("comfyui", "endpoint", "")
	var saved_graph: Dictionary = provider_preferences.get_value("comfyui", "workflow", {})
	if comfy.configure(address, saved_graph, str(provider_preferences.get_value("comfyui", "text_node", ""))).is_empty():
		var key := provider_vault(comfy).restore()
		if comfy.online and not key.is_empty():
			comfy.connect_key(key)
	var preferred := str(provider_preferences.get_value("general", "preferred", ""))
	if not preferred.is_empty():
		_select_offline_model(preferred)
	_set_mode(0)
	set_process(false)


func register_provider(item: Provider) -> void:
	_providers.append(item)
	add_child(item)
	_provider_menu.add_item(item.provider_title)
	item.completed.connect(_receive.bind(item))
	item.status_changed.connect(_provider_status.bind(item))
	if item is Offline:
		item.stop_failed.connect(func():
			if _active_provider == item:
				activity.stop_failed()
		)
	if provider == null:
		_pick_provider(0)


func provider_vault(service: Provider) -> Vault:
	if service == cloud:
		return _vault
	var suffix: String = "-" + service.endpoint.sha256_text().left(24) if service is ComfyProvider else ""
	return Vault.new("" if practice_only else ProjectSettings.globalize_path(history_directory).get_base_dir().path_join(service.provider_id + suffix + "-credential.dpapi"))


func save_providers() -> void:
	if DirAccess.make_dir_recursive_absolute(history_directory) == OK:
		provider_preferences.save(history_directory.path_join("providers.cfg"))


var file_chooser: Callable


func manage_providers() -> void:
	var panel := ProviderPanel.new()
	panel.assist = self
	add_child(panel)
	panel.popup_centered_clamped(Vector2i(680, 510))


func _build_header() -> void:
	var border := UI.panel(UI.HEADER)
	add_child(border)
	var row := UI.row(UI.margin(border, 13, 8, 12, 8), 7)
	var title := UI.column(row, 3)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(UI.label("Create Artwork", 23, UI.TEXT, "heading"))
	_status = UI.wrapped("Use a description, an existing picture, or both.", 13)
	_status.name = "AssistStatus"
	title.add_child(_status)
	row.add_child(UI.button("Draw Artwork", "Return to the existing drawing.", func() -> void: draw_requested.emit()))
	row.add_child(UI.button("Sprite guide", "Choose starting artwork and prepare an editable animation.", func() -> void: open_sprite_guide.emit()))
	_specialty_return = UI.button("Back to studio", "Return to the specialized artwork studio.", func() -> void: specialty_requested.emit())
	_specialty_return.hide()
	row.add_child(_specialty_return)
	_history_button = UI.button("History", "Open previous results or view estimated online spending.", _open_history, "", "folder")
	_history_button.name = "AssistHistory"
	row.add_child(_history_button)
	var offline := UI.button("Offline AI", "Install and manage models that create artwork on this computer.", _open_offline_setup)
	offline.name = "AssistOfflineSetup"
	row.add_child(offline)
	var manage := UI.button("Manage AI Providers", "Connect a service, choose a model, or review its capabilities and allowance.", manage_providers)
	manage.name = "ManageArtProviders"
	row.add_child(manage)


func show_specialty_return(enabled: bool) -> void:
	_specialty_return.visible = enabled


func _build_settings(body: Node) -> void:
	var side := UI.column(body, 5)
	side.custom_minimum_size.x = 347
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	side.add_child(scroll)
	var card := UI.panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)
	var column := UI.column(UI.margin(card, 12, 11, 12, 12), 9)
	_build_layers_button = UI.button("Build my picture in layers", "Plan separate artwork pieces and choose what to create next.", func() -> void: plan_requested.emit())
	_build_layers_button.name = "AssistLayerPlan"
	column.add_child(_build_layers_button)
	_leave_layer = UI.button("Leave layer request", "Return to creating a picture without a drawing target.", leave_layer_request)
	_leave_layer.hide()
	column.add_child(_leave_layer)
	column.add_child(UI.label("What do you want to do?", 17, UI.TEXT, "heading"))
	_method = _choice(column, Art.MODES, "AssistMethod", _set_mode)
	_mode_help = UI.wrapped("")
	column.add_child(_mode_help)
	_prompt = TextEdit.new()
	_prompt.name = "AssistDescription"
	_prompt.placeholder_text = "For example, an old lantern on a windowsill on a rainy evening"
	_prompt.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_prompt.custom_minimum_size.y = 105
	column.add_child(_prompt)
	_prompt.text_changed.connect(_update_price)
	_prompt_tools = UI.row(column, 5)
	_prompt_tools.add_child(UI.button("Help me describe it", "Answer a few optional questions, then review your description.", _open_guide))
	_prompt_tools.add_child(UI.button("More choices", "Optionally describe the style, lighting, colors, and more.", _open_options))
	column.add_child(HSeparator.new())
	column.add_child(UI.label("Pictures to work from", 16, UI.TEXT, "heading"))
	_source_names = UI.wrapped("No pictures selected.", 13)
	column.add_child(_source_names)
	var picture_tools := UI.row(column, 5)
	var choose := UI.button("Open picture", "Choose a PNG or JPEG. The original file stays where it is.", _choose_file.bind(false), "", "folder")
	choose.name = "AssistOpenPicture"
	picture_tools.add_child(choose)
	var current := UI.button("Use current drawing", "Take a copy of the visible drawing layers.", func() -> void: use_drawing_requested.emit())
	current.name = "AssistCurrentDrawing"
	picture_tools.add_child(current)
	var reference_tools := UI.row(column, 5)
	_choose_more = UI.button("Add reference", "Use another PNG or JPEG to guide the result.", _choose_file.bind(true))
	reference_tools.add_child(_choose_more)
	reference_tools.add_child(UI.button("Clear pictures", "Remove the selected sources for this request.", _clear_pictures, "ghost"))
	_conversion = ConversionOptions.new()
	column.add_child(_conversion)
	_conversion.changed.connect(_conversion_changed)
	_conversion.reset_requested.connect(_reset_conversion)
	_conversion.sample_requested.connect(_start_sample)
	_conversion.area_requested.connect(_start_protection)
	_local = UI.button("Preview local conversion", "Process this picture on your computer at the chosen detail and size.", _convert, "primary")
	_local.name = "AssistConvert"
	side.add_child(_local)
	_ai_reinterpret = CheckButton.new()
	_ai_reinterpret.text = "Show AI reinterpretation tools"
	_ai_reinterpret.tooltip_text = "Use an available AI provider to make a new artistic interpretation of this picture."
	_ai_reinterpret.toggled.connect(func(_enabled: bool) -> void: _show_creation_controls())
	column.add_child(_ai_reinterpret)
	_ai_choices = UI.column(column, 5)
	_ai_choices.add_child(HSeparator.new())
	_ai_choices.add_child(UI.label("Create with AI", 16, UI.TEXT, "heading"))
	_provider_menu = _choice(_ai_choices, [], "AssistProvider", _pick_provider)
	_ai_choices.add_child(UI.label("AI generation dimensions and rendering quality", 12, UI.MUTED))
	_format = UI.row(_ai_choices, 5)
	_size = _choice(_format, [], "AssistGenerationSize", _choose_generation_size)
	_quality = _choice(_format, [], "AssistQuality", _choose_generation_quality)
	_creation = CreationOptions.new()
	_ai_choices.add_child(_creation)
	var instructions := UI.button("Review or edit full instructions", "View, edit, copy, or reuse the complete instructions without sending artwork.", _open_instruction_tools)
	instructions.name = "ArtInstructionTools"
	_ai_choices.add_child(instructions)
	_creation.changed.connect(_update_price)
	_creation.direction.focus_exited.connect(_sync_direction_reference)
	_creation.suggestion.connect(func(value: String) -> void:
		if _prompt.text.strip_edges().is_empty():
			_prompt.text = "Animate this movement: " + value + "."
	)
	_source_info = UI.wrapped("", 12)
	_ai_choices.add_child(_source_info)
	_price = UI.wrapped("", 12, UI.ACCENT)
	_ai_choices.add_child(_price)
	_ask = UI.button("Review AI request", "Review the description, uploaded artwork, and any estimated cost before sending.", _confirm_request, "primary")
	_ask.name = "AssistRequest"
	side.add_child(_ask)
	_animation_mode_button = UI.button("Create an animation with AI", "Switch between still pictures and a complete movement.", _toggle_ai_animation)
	_animation_mode_button.name = "AssistAiAnimation"
	_ai_choices.add_child(_animation_mode_button)


func _build_review(body: Node) -> void:
	var panel := UI.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	var column := UI.column(UI.margin(panel, 11, 9, 11, 10), 8)
	var title := UI.row(column, 5)
	title.add_child(UI.label("Preview and compare", 19, UI.TEXT, "heading"))
	UI.spacer(title)
	_protect = CheckButton.new()
	_protect.text = "Protect outside selection"
	_protect.button_pressed = true
	_protect.toggled.connect(func(_enabled: bool) -> void: _refresh_result())
	title.add_child(_protect)
	var pictures_row := UI.row(column, 7)
	pictures_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_before = _preview(pictures_row, "Original", true)
	_after = _preview(pictures_row, "Result", false)
	_before.selection_changed.connect(_select_area)
	_before.pixel_picked.connect(_picked_conversion_color)
	_before.camera_moved.connect(_move_inspection)
	_after.camera_moved.connect(_move_inspection)
	_before.resized.connect(_update_inspection)
	_after.resized.connect(_update_inspection)
	_gif_controls = UI.row(column, 5)
	_gif_play = UI.button("Play", "Play the returned animation at its actual timing.", func() -> void: _play_gif(not _gif_playing))
	_gif_play.name = "AssistPlayGif"
	_gif_controls.add_child(_gif_play)
	_gif_seek = HSlider.new()
	_gif_seek.name = "AssistGifPicture"
	_gif_seek.step = 1
	_gif_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gif_seek.value_changed.connect(func(index: float) -> void: _show_gif_frame(int(index)))
	_gif_controls.add_child(_gif_seek)
	_gif_info = UI.wrapped("", 12)
	column.add_child(_gif_info)
	_gif_controls.hide()
	_gif_info.hide()
	_inspection = HFlowContainer.new()
	column.add_child(_inspection)
	_inspection.add_child(UI.button("Fit both", "Fit both pictures at the same viewing scale.", _reset_inspection))
	_inspection.add_child(UI.button("100%", "Show one drawing pixel as one screen pixel.", _zoom_inspection.bind(0.0, 1.0)))
	_inspection.add_child(UI.button("−", "Zoom both pictures out.", _zoom_inspection.bind(0.8, 0.0)))
	_inspection.add_child(UI.button("+", "Zoom both pictures in.", _zoom_inspection.bind(1.25, 0.0)))
	_inspect_area = UI.button("Inspect area", "Enlarge the marked area in both pictures.", _inspect_selection)
	_inspection.add_child(_inspect_area)
	_compare = UI.button("Show original in result", "Switch between the original and converted picture in the same pane.", _flip_comparison)
	_inspection.add_child(_compare)
	_inspection_note = UI.wrapped("", 12)
	column.add_child(_inspection_note)
	var size_row := UI.row(column, 6)
	size_row.add_child(UI.label("Finished drawing size", 13, UI.MUTED))
	_width = _number(size_row, "Width", 1, Artwork.MAX_SIDE, 1024, "Width of the editable drawing in pixels.")
	_height = _number(size_row, "Height", 1, Artwork.MAX_SIDE, 1024, "Height of the editable drawing in pixels.")
	for side in [_width, _height]:
		side.value_changed.connect(func(value: float) -> void:
			_finished_chosen = true
			_conversion_size_changed(value)
		)
	var finished := _choice(size_row, ["Presets"] + Sprites.SIZES.map(func(size: Vector2i) -> String: return "%d × %d" % [size.x, size.y]), "AssistFinishedPreset", func(index: int) -> void:
		if index > 0:
			var size: Vector2i = Sprites.SIZES[index - 1]
			_width.value = size.x
			_height.value = size.y
	)
	finished.tooltip_text = "Choose the finished sprite size after local processing."
	var fit_row := UI.row(column, 5)
	_fit = _choice(fit_row, Art.FIT, "AssistFit", func(_value: int) -> void:
		if mode == 1 or result_job.get("provider") == "pixels":
			_conversion_changed()
	)
	_fit.tooltip_text = "Choose how the picture fits when detail or finished dimensions change proportions."
	_update_size = UI.button("Update size preview", "Preview how the result fits into the editable drawing size.", _refresh_result)
	fit_row.add_child(_update_size)
	_display_size = LineEdit.new()
	_display_size.placeholder_text = "Intended display size (optional)"
	_display_size.tooltip_text = "A note for your game or website. It does not resize the saved artwork."
	_display_size.max_length = 80
	var display := UI.row(column, 5)
	_display_size.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display.add_child(_display_size)
	var actual := CheckButton.new()
	actual.text = "Actual pixels"
	actual.tooltip_text = "Show one finished artwork pixel per screen pixel."
	display.add_child(actual)
	actual.toggled.connect(func(value: bool) -> void:
		_after.inspectable = value or mode == 1
		_after.camera(1.0 if value else 0.0, Vector2(0.5, 0.5))
	)
	var actions := HFlowContainer.new()
	column.add_child(actions)
	_accept_new = UI.button("Open as new drawing", "Paint and save the accepted result as an editable drawing.", _open_new, "primary")
	_accept_new.name = "AssistAccept"
	actions.add_child(_accept_new)
	return_part = UI.button("Review on character","Inspect this result as a separate part or repair.",func():
		if is_instance_valid(part_guide):
			part_guide.return_picture(self),"primary")
	return_part.hide()
	actions.add_child(return_part)
	_gif_review = UI.button("Continue to finishing", "Clean, align, and size the returned pictures locally.", _review_gif, "primary")
	_gif_review.name = "AssistReviewGif"
	actions.add_child(_gif_review)
	_gif_save = UI.button("Save original GIF", "Save the returned animation independently.", func() -> void: save_gif_requested.emit(animation_result))
	_finish_picture = UI.button("Finish as sprite", "Trim clear space, clean the background, and prepare a separate editable sprite.", func() -> void:
		if result and not _stale_conversion():
			finish_picture_requested.emit(result, result_job.merged({"drawing_size": _drawing_size()}, true))
	)
	actions.add_child(_gif_save)
	actions.add_child(_finish_picture)
	var source_orientation := MenuButton.new()
	source_orientation.name = "AssistPhotoOrientation"
	source_orientation.text = "Rotate or flip original"
	source_orientation.tooltip_text = "Correct the loaded reference copy. Your original photo stays unchanged."
	var source_menu := source_orientation.get_popup()
	for label in ["Turn right", "Turn left", "Flip left to right", "Flip top to bottom"]:
		source_menu.add_item(label)
	source_menu.index_pressed.connect(func(index: int) -> void: _orient_source([6, 8, 2, 4][index]))
	display.add_child(source_orientation)
	_accept_layer = UI.button("Add as layer", "Add an editable picture layer to the current drawing.", _add_layer)
	_accept_layer.name = "AssistAddLayer"
	actions.add_child(_accept_layer)
	_reject = UI.button("Reject", "Dismiss this preview and keep your drawing.", _request_rejection, "ghost")
	actions.add_child(_reject)
	_extra_result_actions = CheckButton.new()
	_extra_result_actions.text = "More actions"
	_extra_result_actions.tooltip_text = "Show placement, reuse, animation, and variation actions."
	_extra_result_actions.toggled.connect(func(_visible: bool) -> void: _show_result_actions())
	actions.add_child(_extra_result_actions)
	var reuse := HFlowContainer.new()
	column.add_child(reuse)
	_extra_result_rows.append(reuse)
	_make_reusable = UI.button("Edit as a reusable piece", "Open a generated or converted picture for isolation, editing, and saving in your artwork library.", _edit_reusable)
	_make_reusable.name = "AssistReusablePiece"
	reuse.add_child(_make_reusable)
	_animate = UI.button("Animate this result", "Start a separate animation with these pixels.", func() -> void:
		if prepared:
			animate_requested.emit(prepared, result_job.get("source_path", ""))
	)
	reuse.add_child(_animate)
	reuse.add_child(UI.button("Animate with AI", "Approve these pixels as the starting reference for a whole new movement.", start_animation_from_result))
	reuse.add_child(UI.button("Sprite guide", "Prepare this result and animate it in a separate project.", func() -> void:
		if prepared:
			sprite_requested.emit(prepared, result_job.get("source_path", ""))
		else:
			_set_status("Accept or prepare a result to start from, or use the sprite guide from Welcome.")
	))
	var next := UI.row(column, 5)
	_extra_result_rows.append(next)
	_place_result = UI.button("Preview placement", "Position and refine this result before adding it to your drawing.", _preview_placement, "primary")
	_place_result.name = "AssistPlacePiece"
	reuse.add_child(_place_result)
	_variation = UI.button("Use result for a variation", "Use this image and description as the next starting point.", _variation_from_result, "ghost")
	next.add_child(_variation)
	_pixelate_result = UI.button("Convert result to pixel art", "Use this picture in the local converter and preview simpler colors and pixel detail.", _convert_result, "ghost")
	next.add_child(_pixelate_result)


func _preview(parent: Node, label: String, before: bool) -> Preview:
	var panel := UI.panel(UI.INSET, 7)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := UI.column(UI.margin(panel, 7, 6, 7, 7), 3)
	var caption := UI.wrapped(label, 14, UI.TEXT)
	column.add_child(caption)
	var preview := Preview.new()
	preview.name = "AssistOriginalPreview" if before else "AssistResultPreview"
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.mouse_filter = Control.MOUSE_FILTER_STOP if before else Control.MOUSE_FILTER_IGNORE
	column.add_child(preview)
	if before:
		_before_label = caption
	else:
		_after_label = caption
	return preview


func _number(parent: Node, label: String, low: int, high: int, value: int, help: String) -> SpinBox:
	var input := SpinBox.new()
	input.name = "Assist" + label.replace(" ", "")
	input.prefix = label
	input.min_value = low
	input.max_value = high
	input.value = value
	input.tooltip_text = help
	input.custom_minimum_size.x = 108
	parent.add_child(input)
	return input


func _choice(parent: Node, choices: Array, node_name: String, callback: Callable) -> OptionButton:
	var control := OptionButton.new()
	control.name = node_name
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.fit_to_longest_item = false
	for caption: String in choices:
		control.add_item(caption)
	control.item_selected.connect(callback)
	parent.add_child(control)
	return control


func _set_mode(index: int) -> void:
	if index == 1 and animation_request:
		_end_animation_request()
	if mode != index and not animation_request:
		_reset_instructions()
	if index != mode and (index == 3 or mode == 3):
		area = Rect2i()
	mode = index
	_method.select(index)
	_mode_help.text = MODE_HELP[index]
	_before.allow_selection = mode == 3 or (mode == 1 and _conversion.area_marking)
	_before.mouse_default_cursor_shape = Control.CURSOR_CROSS if mode == 3 else Control.CURSOR_ARROW
	if mode == 1:
		_before.selection = _conversion_area
		_before.queue_redraw()
	elif mode == 3:
		_before.selection = area
		_before.queue_redraw()
	else:
		_before.clear_selection()
	_before.pick_color = false
	_before.inspectable = mode == 1
	_after.inspectable = mode == 1
	_after.mouse_filter = Control.MOUSE_FILTER_STOP if mode == 1 else Control.MOUSE_FILTER_IGNORE
	_conversion.visible = mode == 1
	_inspection.visible = mode == 1
	_inspection_note.visible = mode == 1
	_before_label.custom_minimum_size.y = 51 if mode == 1 else 0
	_after_label.custom_minimum_size.y = 51 if mode == 1 else 0
	_update_size.visible = mode != 1
	_local.visible = mode == 1
	_show_creation_controls()
	if mode != 1 and _compare_original:
		_compare_original = false
		_after.show_picture(prepared)
	_update_inspection()
	_refresh_actions()
	_update_price()


func _show_creation_controls() -> void:
	var show_ai := mode != 1 or _ai_reinterpret.button_pressed
	_ai_reinterpret.visible = mode == 1
	_ai_choices.visible = show_ai
	_prompt.visible = show_ai
	_prompt_tools.visible = show_ai
	_ask.visible = show_ai
	_build_layers_button.visible = mode != 1
	_choose_more.visible = mode != 1
	_show_result_actions()


func _show_result_actions() -> void:
	_extra_result_actions.visible = mode == 1 and result != null
	for row in _extra_result_rows:
		row.visible = mode != 1 or _extra_result_actions.button_pressed


func _pick_provider(index: int) -> void:
	if provider and provider != _providers[index]:
		_remember_custom_size()
	provider = _providers[index]
	_provider_menu.select(index)
	_ask.text = "Review AI request" if provider.online else "Create on this computer"
	_ask.tooltip_text = "Review the description, uploads, and estimated cost before sending." if provider.online else "Generate locally with the selected model. No picture is uploaded."
	_size.clear()
	_quality.clear()
	for dimensions: Vector2i in provider.sizes:
		var choice := "%d × %d" % [dimensions.x, dimensions.y]
		if provider.provider_id in ["gemini", "stability"]:
			choice = WebProvider.ASPECTS[_size.item_count] + (" · 1K" if provider.provider_id == "gemini" else " · shape")
		elif provider == comfy:
			choice = "Workflow controls size"
		_size.add_item(choice)
	if provider == cloud or provider is OpenAI:
		_size.add_item("Custom generation size")
		if animation_request:
			_size.add_item("Auto GIF size")
	for quality: String in provider.qualities:
		_quality.add_item(quality)
	if _size.item_count > 0:
		var preferred := int(_size_choices.get(_choice_key(), -1))
		_size.select(preferred if preferred >= 0 and preferred < _size.item_count else (_size.item_count - 1 if animation_request and provider.supports_animation else 0))
	if _quality.item_count > 0:
		_quality.select(clampi(int(_quality_choices.get(_choice_key(), 1)), 0, _quality.item_count - 1))
	var custom: Vector2i = _custom_sizes.get(_choice_key(), Vector2i(816, 816))
	_creation.width.set_value_no_signal(custom.x)
	_creation.height.set_value_no_signal(custom.y)
	_source_info.text = provider.model_title + (" · Uploads selected pictures to %s" % provider.destination if provider.online else " · Runs on this computer")
	if not provider.supports_references:
		_source_info.text += " · Text descriptions only"
	elif not provider.online:
		_source_info.text += " · Descriptions and one starting picture. Produces a solid background."
	_animation_mode_button.text = "Switch to a still picture" if animation_request else "Create an animation with AI"
	_creation.advanced_switch.visible = provider is OpenAI
	_creation.advanced.visible = provider is OpenAI and _creation.advanced_switch.button_pressed
	_creation.animation_panel.visible = animation_request
	_creation.timing = animation_request
	_refresh_actions()
	_update_price()


func _refresh_actions() -> void:
	var busy := not active.is_empty() or _work != null
	_ask.disabled = busy or provider == null or _size.item_count == 0 or _quality.item_count == 0
	_local.disabled = busy or pictures.is_empty()
	_choose_more.disabled = pictures.size() >= 3 or mode in [1, 3]
	_history_button.disabled = busy
	var ready := prepared != null and not _stale_conversion()
	_gif_review.visible = not animation_result.is_empty()
	_gif_save.visible = not animation_result.is_empty()
	_gif_review.disabled = busy or animation_preview.is_empty()
	_gif_controls.visible = not animation_preview.is_empty()
	_gif_info.visible = not animation_preview.is_empty()
	_finish_picture.visible = ready and not result_job.has("pose_context") and not _protected_result()
	_finish_picture.disabled = busy
	return_part.visible = is_instance_valid(part_guide) and ready and result_job.get("source_id",0)==part_guide.get_instance_id()
	return_part.disabled = busy
	_accept_new.visible = animation_result.is_empty() and not return_part.visible
	_accept_new.disabled = not ready or busy
	_accept_new.text = "Review animation pose" if result_job.has("pose_context") else "Open as new drawing"
	_accept_layer.disabled = not ready or (_protected_result() and int(result_job.get("source_id", 0)) == 0)
	_accept_layer.visible = not result_job.has("layer_context") and not result_job.has("pose_context")
	_place_result.visible = ready and not busy
	_place_result.text = "Align and choose animation picture" if result_job.has("pose_context") else "Preview placement"
	_make_reusable.visible = ready
	_animate.visible = ready
	_reject.disabled = busy or (result == null and animation_result.is_empty())
	_variation.disabled = not ready
	_variation.visible = result != null
	_pixelate_result.visible = result != null and result_job.get("provider") != "pixels"
	_protect.visible = mode == 3 or (not result_job.is_empty() and result_job.get("mode") == 3)
	_compare.disabled = prepared == null or pictures.is_empty()
	_inspect_area.disabled = not _conversion_area.has_area()
	_show_result_actions()


func _clear_pictures() -> void:
	if not animation_request:
		_reset_instructions()
	pictures.clear()
	names.clear()
	source_path = ""
	source_id = 0
	source_revision = 0
	drawing_target = {}
	_conversion.reset(Vector2i.ONE)
	_conversion_area = Rect2i()
	_conversion_changed()
	show_sources()


func _choose_file(append: bool) -> void:
	choose_picture.emit(_load_picture.bind(append))


func _load_picture(path: String, append: bool) -> void:
	var loaded := Art.open_picture(path)
	if loaded.has("error"):
		_set_status(loaded.error)
		return
	if append and pictures.size() < 3:
		pictures.append(loaded.image)
		names.append(path.get_file())
		show_sources()
	else:
		set_source(loaded.image, path.get_file(), path)


func set_source(image: Image, title: String, protected_path := "", drawing_id := 0, revision := 0, same_intent := false) -> void:
	if not animation_request and not same_intent:
		_reset_instructions()
	approved_reference = false
	approved_motion = null
	_automatic_reference = ""
	pictures.assign([image])
	names.assign([title])
	source_path = protected_path
	source_id = drawing_id
	source_revision = revision
	drawing_target = {}
	if not animation_request and (not _finished_chosen or mode == 1):
		_width.set_value_no_signal(image.get_width())
		_height.set_value_no_signal(image.get_height())
	_conversion.reset(image.get_size())
	_conversion_area = Rect2i()
	area = Rect2i()
	_before.pick_color = false
	if mode == 1:
		_fit.select(0)
	_conversion_changed()
	_reset_inspection()
	if provider and not same_intent and not provider.sizes.is_empty() and not animation_request and not _size_choices.has(_choice_key()) and _size.selected < provider.sizes.size():
		var ratio := float(image.get_width()) / image.get_height()
		var closest := 0
		var best := INF
		for index in range(provider.sizes.size()):
			var pixels := provider.sizes[index]
			var difference := absf(log(ratio * pixels.y / pixels.x))
			if difference < best:
				best = difference
				closest = index
		_size.select(closest)
	show_sources()


func _orient_source(orientation: int) -> void:
	if pictures.is_empty() or not active.is_empty() or _work:
		return
	var image: Image = pictures[0]
	if not Artwork.memory_available(Artwork.pixel_bytes(image.get_size()) * 3):
		_set_status("There is not enough free memory to turn this picture.")
		return
	var corrected := image.duplicate()
	Art.orient(corrected, orientation)
	pictures[0] = corrected
	source_id = 0
	source_revision = 0
	drawing_target = {}
	if not animation_request and not _finished_chosen:
		_width.set_value_no_signal(corrected.get_width())
		_height.set_value_no_signal(corrected.get_height())
	_conversion.reset(corrected.get_size())
	_conversion_area = Rect2i()
	area = Rect2i()
	_conversion_changed()
	show_sources()
	_set_status("The reference copy was turned. The photo file stayed unchanged.")


func begin_layer_request(context: Dictionary, description: String, image: Image, label: String, protected_path: String, drawing_size: Vector2i) -> void:
	if _protect_result():
		return
	if not active.is_empty() or _work:
		_set_status("A picture is already in progress. Wait for it to finish before starting another layer.")
		return
	pose_context = {}
	_end_animation_request()
	_reset_instructions()
	layer_context = context
	layer_context.reference_id = image.get_instance_id() if image else 0
	_leave_layer.show()
	_reject_result()
	if image:
		set_source(image, label, protected_path)
	else:
		_clear_pictures()
	var action: String = context.action
	_set_mode(0 if not image else (4 if action == "ai_variation" else 2))
	_prompt.text = description
	_width.value = drawing_size.x
	_height.value = drawing_size.y
	_set_status("Creating “%s”. Only pictures listed under Pictures to work from can guide this request." % context.name)


func leave_layer_request() -> void:
	layer_context = {}
	pose_context = {}
	_leave_layer.hide()


func _end_animation_request() -> void:
	if animation_request:
		_remember_custom_size()
		animation_request = false
		_reset_instructions()
		_prompt.clear()
		_creation.reset_movement()
		animation_destination = {}
		approved_motion = null
		approved_reference = false
		if provider:
			_pick_provider(_provider_menu.selected)


func _reset_instructions() -> void:
	prompt_override = ""
	_override_context = ""
	reference_destination = {}
	character_preparation = {}


func start_directional(project: MotionProject, direction: String) -> bool:
	if not active.is_empty() or _work or _unarchived_result or direction not in project.directions:
		_set_status("Finish or save the current result before starting a new reference.")
		return false
	var image := project.master_picture()
	if not image:
		return false
	_end_animation_request()
	leave_layer_request()
	_reset_instructions()
	_reject_result()
	_set_mode(2)
	set_source(image, project.master.name, "", 0, 0, true)
	_width.set_value_no_signal(project.dimensions.x)
	_height.set_value_no_signal(project.dimensions.y)
	_finished_chosen = true
	_creation.style.select(0)
	_creation.detail.select(0)
	options = {}
	_display_size.text = project.preparation.get("display", "")
	character_preparation = project.preparation.duplicate(true)
	reference_destination = {"project": project.get_instance_id(), "revision": project.revision, "direction": direction,
		"character": project.character_name if not project.character_name.is_empty() else project.master.name, "guides": project.guides.duplicate(true)}
	_prompt.text = "Create one full-body standing reference of %s, facing %s. Match the approved character's identity, proportions, outfit, coloring, rendering style and apparent scale. Show the correct anatomy for this view and reconstruct hidden surfaces only as needed. Use a fixed camera and leave room around the figure." % [reference_destination.character, direction]
	_set_status("Finish this standing picture, then approve it for the %s view in Character Production." % direction)
	_update_price()
	return true


func _toggle_ai_animation() -> void:
	if animation_request:
		_end_animation_request()
		_set_status("The studio is ready for a still picture. Existing results remain in History.")
	else:
		start_animation()


func start_animation(finished_size := Vector2i.ZERO) -> void:
	if not active.is_empty() or _work:
		_set_status("Wait for the current artwork request before starting a movement.")
		return
	if _unarchived_result:
		_set_status("Save or open the result before starting another movement. The studio could not keep a copy in History.")
		return
	leave_layer_request()
	approved_motion = null
	_automatic_reference = ""
	_reject_result()
	_creation.reset_movement()
	_reset_instructions()
	_prompt.clear()
	animation_destination = {}
	var was_animation := animation_request
	_remember_custom_size()
	animation_request = true
	_set_mode(0)
	options.background = "auto"
	if not was_animation:
		_pick_provider(_provider_menu.selected)
	if finished_size == Vector2i.ZERO and not _finished_chosen and not pictures.is_empty():
		finished_size = pictures[0].get_size()
	if finished_size != Vector2i.ZERO:
		_width.set_value_no_signal(finished_size.x)
		_height.set_value_no_signal(finished_size.y)
		_finished_chosen = true
	elif not _finished_chosen and pictures.is_empty() and not was_animation:
		_width.set_value_no_signal(128)
		_height.set_value_no_signal(128)
	_set_status("Describe the whole movement. Add a picture if you want to keep a recognizable subject. Review locally before sending.")


func start_animation_from_result() -> void:
	if prepared:
		var picture := prepared
		var path: String = result_job.get("source_path", "")
		start_animation(picture.get_size())
		if animation_request:
			set_source(picture, "Approved starting artwork", path)
			approved_reference = true
	else:
		start_animation()


func begin_pose_request(context: Dictionary, description: String, image: Image, drawing_size: Vector2i) -> void:
	if _protect_result():
		return
	if not active.is_empty() or _work:
		_set_status("Wait for the current result before choosing a different pose.")
		return
	begin_layer_request({"target": {"selection": null}, "name": "New animation pose", "action": "ai_variation", "reference": 2 if image else 0}, description, image, "Current animation picture", "", drawing_size)
	layer_context = {}
	pose_context = context
	_set_status("This request is for %s. Enter a pose, then review the request." % context.destination)


func show_sources(clear_area := true) -> void:
	_before.show_picture(pictures[0] if not pictures.is_empty() else null)
	_before_label.text = "Original · %d × %d" % [pictures[0].get_width(), pictures[0].get_height()] if not pictures.is_empty() else "Original"
	_before.allow_selection = mode == 3 or (mode == 1 and _conversion.area_marking)
	if mode == 1:
		_before.selection = _conversion_area
		_before.queue_redraw()
	elif clear_area:
		_before.clear_selection()
	else:
		_before.selection = area
		_before.queue_redraw()
	_source_names.text = "No pictures selected." if names.is_empty() else ", ".join(names)
	_refresh_actions()
	_update_price()
	_update_inspection()


func _select_area(marked: Rect2i) -> void:
	if mode == 1:
		if marked != _conversion_area:
			_conversion_area = marked
			_conversion_changed()
		return
	area = marked
	if area.has_area():
		_set_status("Marked area is %d × %d pixels. The original stays safe until you accept a result." % [area.size.x, area.size.y])
	_update_price()


func _drawing_size() -> Vector2i:
	return Vector2i(int(_width.value), int(_height.value))


func _stale_conversion() -> bool:
	return result_job.get("provider") == "pixels" and result_job.get("conversion_revision", -1) != _conversion_revision


func _conversion_size_changed(_size_value: float) -> void:
	if mode == 1 or result_job.get("provider") == "pixels":
		_conversion_changed()


func _conversion_changed() -> void:
	_conversion_revision += 1
	if _stale_conversion():
		_compare_original = false
		_after.show_picture(prepared)
		_after_label.text = "Earlier preview · Update to apply these settings"
		_conversion.show_palette([])
		if not _conversion_task:
			_set_status("Settings changed. Preview local conversion again before using the result.")
	_refresh_actions()


func _reset_conversion() -> void:
	_width.set_value_no_signal(_conversion.source_size.x)
	_height.set_value_no_signal(_conversion.source_size.y)
	_fit.select(0)
	_conversion_area = Rect2i()
	_before.clear_selection()
	_before.allow_selection = false
	_before.pick_color = false
	_conversion_changed()


func _start_sample(background: bool) -> void:
	if pictures.is_empty():
		_set_status("Open a picture before picking its colors.")
		return
	_sample_background = background
	_before.pick_color = true
	_before.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_set_status("Click a color in the original picture.")


func _picked_conversion_color(color: Color) -> void:
	_before.pick_color = false
	_before.mouse_default_cursor_shape = Control.CURSOR_CROSS if _before.allow_selection else Control.CURSOR_ARROW
	if color.a == 0.0:
		_set_status("That pixel is clear. Pick a painted color in the original.")
		return
	if _sample_background:
		_conversion.background_color(color)
	else:
		_conversion.lock_color(color)
	_set_status("Picked #%s from the original. Preview again to see the change." % color.to_html(false))


func _start_protection(enabled: bool) -> void:
	_before.pick_color = false
	_before.allow_selection = enabled
	_before.mouse_default_cursor_shape = Control.CURSOR_CROSS if enabled else Control.CURSOR_ARROW
	if enabled:
		_set_status("Drag over the original to keep that area's colors. Drag with the middle or right button to move the view.")
	else:
		_before.clear_selection()


func _reset_inspection() -> void:
	_inspection_scale = 0.0
	_inspection_center = Vector2(0.5, 0.5)
	_update_inspection()


func _zoom_inspection(factor: float, fixed: float) -> void:
	var current := _inspection_scale if _inspection_scale > 0.0 else _shared_fit()
	_move_inspection(fixed if fixed > 0.0 else current * factor, _inspection_center)


func _move_inspection(scale: float, center: Vector2) -> void:
	_inspection_scale = clampf(scale, 0.025, 24.0)
	_inspection_center = center.clamp(Vector2.ZERO, Vector2.ONE)
	_update_inspection()


func _shared_fit() -> float:
	var fit := minf(_before.fit_scale(), _after.fit_scale())
	return fit if is_finite(fit) else 1.0


func _update_inspection() -> void:
	if not is_instance_valid(_inspection_note) or mode != 1:
		return
	var scale := _inspection_scale if _inspection_scale > 0.0 else _shared_fit()
	_before.camera(scale, _inspection_center)
	_after.camera(scale, _inspection_center)
	_inspection_note.text = "View %.0f%% · Scroll to zoom, drag to move both pictures." % (scale * 100.0)
	if _before.reduced_view() or _after.reduced_view():
		_inspection_note.text += " The fitted preview is reduced. Zoom in to see the actual pixels."


func _inspect_selection() -> void:
	if not _conversion_area.has_area() or pictures.is_empty():
		return
	var fraction := Vector2(_conversion_area.get_center()) / Vector2(pictures[0].get_size())
	var scale := (Vector2(_before.size) - Vector2(20, 20)) / Vector2(_conversion_area.size)
	_move_inspection(minf(scale.x, scale.y), fraction)


func _flip_comparison() -> void:
	if pictures.is_empty() or not prepared:
		return
	_compare_original = not _compare_original
	_compare.text = "Show converted picture" if _compare_original else "Show original in result"
	_after.show_picture(pictures[0] if _compare_original else prepared)
	_after_label.text = "Original shown for comparison" if _compare_original else _conversion_caption()
	_update_inspection()


func _job(use_override := true) -> Dictionary:
	var draft := _prompt.text.strip_edges().left(4000)
	if draft.is_empty() and animation_request and not _creation.movement_name.text.strip_edges().is_empty():
		draft = "Create this movement: " + _creation.movement_name.text.strip_edges()
	var prompt := draft
	if mode == 1:
		prompt = "Turn the first picture into pixel art. " + ("Reinterpret its composition artistically. " if options.get("reinterpret", false) else "Keep the original composition. ") + draft
	elif mode == 4:
		prompt = "Make a new variation of the first picture. " + draft
	if mode in [2, 4] and options.get("reinterpret", false) and not prompt.is_empty():
		prompt += "\nBigger changes to the source picture are welcome."
	if not prompt.is_empty():
		for label in OPTIONS:
			if label == "Details to avoid" and provider != null and not provider.online:
				continue
			if not str(options.get(label, "")).is_empty():
				prompt += "\n%s — %s" % [label, options[label]]
	if mode == 3 and area.has_area() and not prompt.is_empty():
		prompt += "\nChange the marked rectangle only. Preserve the original framing and alignment."
	var target := _generation_size()
	if not prompt.is_empty():
		var style := _creation.prompt_instructions(not pictures.is_empty(), options.get("background") == "transparent" and provider != null and provider.supports_transparency)
		if not style.is_empty():
			prompt += "\n" + style
		var preferences := Artwork.Preparation.instructions(character_preparation)
		if not preferences.is_empty():
			prompt += "\n" + preferences
	var job := {"prompt": prompt, "draft": draft, "images": pictures.duplicate(), "names": names.duplicate(), "size": target, "drawing_size": _drawing_size(),
		"quality": _quality.selected, "mode": mode, "background": options.get("background", "auto"), "area": area if mode == 3 else Rect2i(),
		"source_path": source_path, "source_id": source_id, "source_revision": source_revision, "fit": _fit.selected, "options": options.duplicate(),
		"protect": _protect.button_pressed, "provider": provider.provider_id if provider else "", "provider_label": provider.provider_title if provider else "", "model": provider.model_title if provider else ""}
	job.intended_display = _display_size.text
	job.pixel_art = _creation.style.selected in [1, 2, 3, 4] or character_preparation.get("pixel_art", false)
	job.generation_quality = _quality.get_item_text(_quality.selected) if _quality.selected >= 0 else "Provider default"
	if not character_preparation.is_empty():
		job.character_preparation = character_preparation.duplicate(true)
	if not reference_destination.is_empty():
		job.reference_destination = reference_destination.duplicate(true)
		job.direction = reference_destination.direction
		job.character_name = reference_destination.character + " · " + reference_destination.direction
	if provider and provider.provider_id in ["gemini", "stability", "comfyui"]:
		job.generation_caption = _size.get_item_text(_size.selected) if _size.selected >= 0 else "Provider chooses output size"
	if job.background == "transparent" and provider and not provider.supports_transparency and provider.online:
		job.background = "auto"
		job.background_note = "This provider cannot reliably return a transparent background for this request. You can finish the background locally."
	if provider is OpenAI:
		job.model_id = OpenAI.FLARE if _creation.model.selected == 1 else OpenAI.MODEL
		job.model = OpenAI.MODEL_NAMES[_creation.model.selected]
		job.complexity = ["", "low", "medium", "high"][_creation.complexity.selected]
	if animation_request:
		job.format = "gif"
		job.frame_count = int(_creation.count.value)
		job.frame_duration_ms = int(_creation.delay.value)
		job.direction = _creation.direction.text
		job.movement_name = _creation.movement_name.text.strip_edges()
		job.character_name = _creation.character_name.text.strip_edges()
		job.stage_plan = _creation.stages.text.left(3400)
		job.requested_loop = _creation.loop.button_pressed
		job.movement_settings = _creation.movement_settings()
		job.pixel_reference = _creation.enlarge_reference.button_pressed
		job.animation_destination = animation_destination.duplicate()
		job.approved_reference = approved_reference
		var notes := PackedStringArray()
		var selected: Dictionary = _creation.Plan.Data.TEMPLATES[_creation._preset_index]
		if job.frame_count < selected.count and _creation._preset_index > 0:
			notes.append("This movement suggests %d pictures. A shorter cycle can omit intermediate poses." % selected.count)
		if job.requested_loop != selected.loop and _creation._preset_index > 0:
			notes.append("The selected playback differs from this starting idea. Adjust the final stages if needed.")
		if not pictures.is_empty() and not _creation.reference_direction.text.is_empty() and _creation.Plan.direction_key(_creation.reference_direction.text) != _creation.Plan.direction_key(job.direction):
			notes.append("The requested view differs from the reference. The AI must reconstruct details it cannot see.")
		if not notes.is_empty():
			job.plan_note = " ".join(notes)
	if not drawing_target.is_empty():
		job.drawing_target = drawing_target
	elif current_drawing_target.is_valid():
		var current: Dictionary = current_drawing_target.call()
		if not current.is_empty():
			job.drawing_target = current
	if not layer_context.is_empty():
		job.layer_context = layer_context
		var marked: Selection = layer_context.target.selection
		if layer_context.action == "ai_selection" and provider and provider.supports_selection and marked and not pictures.is_empty() and pictures[0].get_instance_id() == layer_context.reference_id:
			if layer_context.reference == 3 and pictures[0].get_size() == marked.bounds.size:
				job.area = Rect2i(Vector2i.ZERO, marked.bounds.size)
				job.mask = marked.shifted(-marked.bounds.position, job.area)
			elif layer_context.reference in [1, 2]:
				job.area = marked.bounds
				job.mask = marked
		if not job.prompt.is_empty() and layer_context.action == "ai_new":
			job.prompt += "\nCreate the requested subject as an individual artwork piece."
	if not pose_context.is_empty():
		job.pose_context = pose_context.duplicate()
		if not job.prompt.is_empty() and not job.images.is_empty():
			job.prompt += "\nShow one complete pose. Keep the face, proportions, outfit, equipment, colors, lighting, and framing of the reference. Keep feet on the same ground line."
	if use_override and not prompt_override.is_empty():
		job.prompt = prompt_override
	return job


func _choice_key() -> String:
	return provider.provider_id + ("/gif" if animation_request else "/still") if provider else ""


func _remember_custom_size() -> void:
	if provider:
		_custom_sizes[_choice_key()] = Vector2i(int(_creation.width.value), int(_creation.height.value))


func _instruction_context() -> String:
	var current := _job(false)
	var sources: Array[int] = []
	for picture in pictures:
		sources.append(picture.get_instance_id())
	return str([current.prompt, current.get("format", "still"), current.provider, current.model, current.size,
		current.drawing_size, current.quality, current.area, sources, current.get("direction", "")]).sha256_text()


func _update_price_for_choice(_index: int) -> void:
	_update_price()


func _choose_generation_size(index: int) -> void:
	if provider:
		_size_choices[_choice_key()] = index
	_update_price()


func _choose_generation_quality(index: int) -> void:
	if provider:
		_quality_choices[_choice_key()] = index
	_update_price()


func _generation_size() -> Vector2i:
	if not provider or _size.selected < 0:
		return Vector2i.ZERO
	if _size.selected < provider.sizes.size():
		return provider.sizes[_size.selected]
	if _size.selected == provider.sizes.size():
		return Vector2i(int(_creation.width.value), int(_creation.height.value))
	return Vector2i.ZERO


func _update_price() -> void:
	if provider == null:
		return
	_creation.custom_panel.visible = provider is OpenAI and _size.selected == provider.sizes.size()
	if not provider.online:
		_price.text = "This model creates still pictures. Choose a GIF-capable provider yourself, or create poses individually." if animation_request and not provider.supports_animation else "No API charges. Pictures stay on this computer."
		return
	if _quality.selected < 0 or _size.selected < 0:
		return
	var job := _job()
	var issue := provider.request_problem(job)
	var cost := provider.request_output(job) if issue.is_empty() else 0
	if issue.is_empty() and cost < 0:
		_price.text = "The cost depends on this provider. Review the reservation and account terms before sending."
		return
	_price.text = issue if not issue.is_empty() else (("%s planning estimate across %d GIF pictures. Review the allowance before sending." % [Dialogs.money(cost), job.frame_count]) if animation_request else "%s estimated output. The description and references can add to the cost." % Dialogs.money(cost))


func _confirm_request() -> void:
	if _protect_result():
		return
	if not active.is_empty() or _work != null:
		return
	if practice_only:
		_set_status("This practice workspace can prepare descriptions and convert pictures locally. Open your regular Create Artwork workspace to choose whether to send an AI request.")
		return
	_sync_direction_reference()
	if not prompt_override.is_empty() and not _override_context.is_empty() and _override_context != _instruction_context():
		_open_instruction_tools(true)
		return
	var job := _job()
	if animation_request and not provider.supports_animation:
		_set_status("This provider creates still pictures. Choose a GIF-capable model explicitly, or add individual poses.")
		return
	if job.prompt.is_empty():
		_set_status("Describe the picture you want, or choose Help me describe it.")
		return
	if mode != 0 and pictures.is_empty():
		_set_status("Open a picture or use the current drawing first.")
		return
	if mode == 3 and not area.has_area():
		_set_status("Drag a rectangle on the original picture to select what you want to change.")
		return
	if (mode > 0 or not pictures.is_empty()) and not provider.supports_references:
		_set_status("This model creates from a description. Choose the description workflow and clear the pictures, or explicitly choose a model that supports references.")
		return
	if mode == 3 and not provider.supports_selection:
		_set_status("This model cannot change a selected area. Choose a compatible model or use the drawing tools.")
		return
	if mode == 5 and not provider.supports_style_reference:
		_set_status("This model can change one starting picture. It cannot match a separate style reference. Choose Improve existing artwork to use a picture with this model.")
		return
	if pictures.size() > provider.max_references:
		_set_status("This model supports up to %d reference picture(s). Remove extra pictures and try again." % provider.max_references)
		return
	if not provider.supports_transparency and job.background == "transparent":
		_set_status("This model creates a solid picture. Choose a solid background, or remove it in Draw Artwork after generation.")
		return
	if not provider.ready_to_create():
		if provider == cloud:
			_set_status("Connect your OpenAI API key in Manage AI Providers. Local editing remains available.")
		else:
			_set_status("Configure this service in Manage AI Providers first. Local editing remains available." if provider.online or provider == comfy else "Install and select a model before requesting a picture.")
		return
	var chosen := provider
	var invalid := chosen.request_problem(job)
	if not invalid.is_empty():
		_set_status(invalid)
		return
	if chosen.online:
		_review_online(job, chosen)
	else:
		_submit(job, chosen, 0)


func use_approved_motion(project: MotionProject) -> void:
	approved_motion = project
	approved_reference = true
	_automatic_reference = _creation.direction.text


func _sync_direction_reference() -> void:
	if not animation_request or not approved_motion or _creation.direction.text == _automatic_reference:
		return
	var requested := _creation.direction.text.strip_edges()
	var project := approved_motion
	var matching := requested if project.directional_masters.has(requested) else ""
	var reference := project.master_picture(matching)
	if not reference:
		return
	var entry: Dictionary = project.directional_masters.get(matching, project.master)
	set_source(reference, entry.name)
	approved_motion = project
	approved_reference = true
	_automatic_reference = requested
	_creation.reference_direction.text = matching if not matching.is_empty() else project.preparation.get("view", project.directions[0])


func _review_online(job: Dictionary, chosen: Provider) -> void:
	job.simulated = chosen.is_simulated()
	var estimate := chosen.allowance_estimate(job)
	var problem := store.spending_issue(estimate, chosen.provider_id)
	if problem.is_empty():
		problem = store.storage_issue()
	if not problem.is_empty():
		_set_status(problem)
		return
	_dialogs.confirm_online(job, chosen.destination, chosen.request_output(job), estimate, store, _submit.bind(job, chosen, estimate), _revise_online.bind(job, chosen))


func _revise_online(instructions: String, job: Dictionary, chosen: Provider) -> void:
	var revised := instructions
	if revised.strip_edges().is_empty() or revised.length() > 32000:
		_set_status("Enter between 1 and 32,000 characters in the request instructions and try again.")
		return
	var updated := job.merged({"prompt": revised}, true)
	var issue := chosen.request_problem(updated)
	if not issue.is_empty():
		_set_status(issue)
		return
	prompt_override = revised
	_override_context = _instruction_context()
	_review_online(updated, chosen)


func _submit(job: Dictionary, chosen: Provider, estimate: int) -> void:
	if _protect_result():
		return
	if not active.is_empty() or _work != null or not chosen.ready_to_create():
		return
	if chosen.online:
		_reservation = store.reserve(estimate, job.provider, job.model)
		if _reservation < 0:
			_set_status("The studio could not reserve this request in local spending history. Nothing was sent.")
			return
	active = job
	_active_provider = chosen
	var kind := "AI animation" if job.get("format") == "gif" else ("AI picture edit" if not job.images.is_empty() else "AI picture")
	if job.get("installation_test", false):
		kind = "Offline AI test"
	if chosen.is_simulated():
		kind = "Simulated " + kind
	activity.begin(kind, chosen.provider_title, chosen.online, chosen is ComfyProvider)
	_set_status("You can keep drawing. Follow the progress bar in any studio.")
	var problem := chosen.start(job)
	if not problem.is_empty():
		_receive({"error": problem, "unsent": true}, chosen)
	_refresh_actions()


func _provider_status(text: String, chosen: Provider) -> void:
	if chosen == _active_provider:
		activity.report(text, chosen.status_part, chosen.status_done, chosen.status_total)


func _receive(reply: Dictionary, chosen: Provider) -> void:
	if active.is_empty() or chosen != _active_provider:
		return
	var job := active
	_active_provider = null
	active = {}
	var saved := store.settle(_reservation, reply)
	_reservation = -1
	if reply.has("error"):
		_set_status(reply.error + ("" if saved else " The local spending estimate could not be updated."))
		activity.finish("Stopped" if activity.stopping else "Needs attention", _status.text)
		_refresh_actions()
		return
	var notice := "Compare the pictures before accepting the result." if saved else "Picture ready. The local spending estimate could not be updated."
	job.usage = reply.get("usage", {})
	job.cost = reply.get("cost", -1)
	if reply.has("gif"):
		_record_gif(reply.gif, job)
		return
	if not chosen.online:
		notice = "Offline picture ready. No picture was uploaded."
		job.device = reply.get("device", "")
		if reply.get("installation_test", false):
			notice = "Local test succeeded with %s. The picture is ready to open in Draw Artwork." % reply.get("device", "your computer")
	_record_result(reply.image, job, notice)


func _convert() -> void:
	if _protect_result():
		return
	if pictures.is_empty() or not active.is_empty() or _work != null:
		return
	var settings := _conversion.settings(_drawing_size(), _fit.selected, _conversion_area)
	if settings.has("error"):
		_set_status(settings.error)
		return
	var job := _job()
	job.local = true
	job.provider = "pixels"
	job.provider_label = "On this computer · Pixel conversion"
	job.model = ""
	job.size = job.drawing_size
	job.area = _conversion_area
	job.conversion_revision = _conversion_revision
	job.conversion_settings = settings
	job.detail = maxi(settings.detail.x, settings.detail.y)
	job.colors = settings.colors
	active = job
	activity.begin("Picture conversion", "On this computer", false)
	_conversion_task = ConversionTask.new()
	_set_status("Preparing a local conversion at the selected detail…")
	_run_work(Convert.convert.bind(job.images[0], settings, _conversion_task), _converted.bind(job))
	if not _work:
		_conversion_task = null
		_refresh_actions()


func _converted(outcome: Dictionary, job: Dictionary) -> void:
	var cancelled := _conversion_task != null and not _conversion_task.update()
	_conversion_task = null
	active = {}
	if cancelled or outcome.get("cancelled", false):
		_set_status("Local conversion stopped. Your drawing stays available.")
		activity.finish("Stopped", _status.text)
		return
	if job.conversion_revision != _conversion_revision:
		_set_status("Settings or source changed during conversion. Preview again to see the current choices.")
		activity.finish("Needs attention", _status.text)
		return
	if outcome.has("error") or not outcome.get("picture"):
		_set_status(outcome.get("error", Convert.SIZE_ERROR))
		activity.finish("Needs attention", _status.text)
		return
	job.conversion_count = outcome.count
	job.conversion_palette = outcome.palette
	job.conversion_detail = [outcome.detail_size.x, outcome.detail_size.y]
	_record_result(outcome.picture, job, "Local conversion ready. Compare the detail and colors before keeping it.")


func _record_result(picture: Image, job: Dictionary, notice: String) -> void:
	activity.report("Preparing the preview and saving to History", 3, 0, 0, false)
	animation_result.clear()
	job.history_id = Crypto.new().generate_random_bytes(12).hex_encode()
	_show_result(picture, job)
	_set_status(notice)
	var rectangle: Rect2i = job.area
	var metadata := {"draft": Artwork.Checklists.local_text(job.draft, 4000), "provider": job.provider, "provider_label": job.provider_label, "model": job.model, "mode": job.mode,
		"names": job.names, "quality": job.quality, "fit": job.fit, "drawing_size": [job.drawing_size.x, job.drawing_size.y],
		"area": [rectangle.position.x, rectangle.position.y, rectangle.size.x, rectangle.size.y], "options": job.options,
		"protect": job.protect, "simulated": job.get("simulated", false), "device": job.get("device", ""), "detail": job.get("detail", 96), "colors": job.get("colors", 16)}
	if job.has("conversion_settings"):
		metadata.conversion_settings = _stored_conversion(job.conversion_settings)
		metadata.conversion_detail = job.conversion_detail
		metadata.conversion_count = job.conversion_count
		metadata.conversion_palette = job.conversion_palette
		metadata.original_picture = job.source_path
	metadata.id = job.history_id
	metadata.destination = job.get("pose_context", {}).get("destination", "")
	metadata.animation_pose = job.has("pose_context")
	metadata.usage = job.get("usage", {})
	metadata.cost = job.get("cost", -1)
	if not job.get("local", false):
		metadata.instructions = str(job.prompt).left(32000)
	metadata.accepted = ""
	metadata.intended_display = job.get("intended_display", "")
	for key in ["direction", "character_name", "character_preparation", "pixel_art"]:
		if job.has(key):
			metadata[key] = job[key]
	_run_work(store.add_result.bind(picture, job.images, metadata), _history_saved)


func _record_gif(bytes: PackedByteArray, job: Dictionary) -> void:
	_reject_result()
	animation_result = bytes
	job.history_id = Crypto.new().generate_random_bytes(12).hex_encode()
	result_job = job
	var metadata := {"id": job.history_id, "draft": Artwork.Checklists.local_text(job.draft, 4000), "model": job.model, "provider": job.provider,
		"provider_label": job.provider_label, "names": job.names, "simulated": job.simulated, "usage": job.usage, "cost": job.cost,
		"direction": job.direction, "drawing_size": [job.drawing_size.x, job.drawing_size.y], "intended_display": job.intended_display, "accepted": ""}
	metadata.instructions = str(job.prompt).left(32000)
	for key in ["frame_count", "frame_duration_ms", "movement_name", "character_name", "stage_plan", "requested_loop", "pixel_reference", "approved_reference", "movement_settings", "character_preparation"]:
		if job.has(key):
			metadata[key] = job[key]
	_set_status("Opening the returned pictures locally…")
	activity.report("Opening the animation and saving to History", 3, 0, 0, false)
	_run_work(_archive_gif.bind(bytes, job.images, metadata), _gif_opened.bind(job.history_id, false))


func _archive_gif(bytes: PackedByteArray, references: Array, metadata: Dictionary) -> Dictionary:
	var issue := store.add_result(null, references, metadata, bytes)
	return {"preview": Sprites.Decoder.decode(bytes), "issue": issue}


func _gif_opened(receipt: Dictionary, id: String, from_history: bool) -> void:
	if result_job.get("history_id") != id:
		return
	var preview: Dictionary = receipt.preview
	var issue: String = receipt.get("issue", "")
	_unarchived_result = not issue.is_empty()
	if preview.has("error"):
		_set_status(preview.error + " You can still save the original GIF.")
		if not from_history:
			activity.finish("Needs attention", _status.text + (" " + issue if not issue.is_empty() else ""))
		return
	animation_preview = preview
	_gif_seek.max_value = preview.frames.size() - 1
	_gif_seek.set_value_no_signal(0)
	var references: Array = result_job.get("images", [])
	if not references.is_empty():
		_before.show_picture(references[0])
		_before_label.text = "Reference used for this animation"
	_after_label.text = "Animation received" + (" · Simulated" if result_job.get("simulated", false) else "")
	_show_gif_frame(0)
	if not from_history:
		activity.finish("Ready" if issue.is_empty() else "Needs attention", "Animation saved to History" if issue.is_empty() else issue)
	_set_status(issue if not issue.is_empty() else ("Opened from local History. No request was sent." if from_history else "Play the returned pictures or continue to local finishing. No new request is needed."))
	_refresh_actions()


func _show_gif_frame(index: int) -> void:
	if animation_preview.is_empty() or index >= animation_preview.frames.size():
		return
	var frame: Dictionary = animation_preview.frames[index]
	var extent: Vector2i = animation_preview.size
	var plays: int = animation_preview.plays
	_after.show_picture(frame.image)
	var timing := "Picture %d of %d · %d × %d returned pixels · %d ms · %s" % [index + 1, animation_preview.frames.size(), extent.x, extent.y, frame.ms, "Repeats" if plays == 0 else ("Plays once" if plays == 1 else "Plays %d times" % plays)]
	if result_job.has("frame_count"):
		timing += "\nRequested %d pictures at %d ms · Finished %d × %d · %s" % [result_job.frame_count, result_job.frame_duration_ms, result_job.drawing_size.x, result_job.drawing_size.y, "Repeat" if result_job.get("requested_loop", true) else "Play once"]
	_gif_info.text = timing


func _play_gif(playing: bool) -> void:
	_gif_playing = playing and not animation_preview.is_empty()
	_gif_play.text = "Pause" if _gif_playing else "Play"
	_gif_elapsed = 0.0
	if _gif_playing:
		_gif_plays = animation_preview.plays
		if _gif_seek.value == _gif_seek.max_value:
			_gif_seek.value = 0
	set_process(_gif_playing or _work != null)


func _review_gif() -> void:
	if not animation_preview.is_empty():
		_play_gif(false)
		gif_requested.emit(animation_result, result_job.merged({"decoded": animation_preview}, true))


func _history_saved(issue: String) -> void:
	_unarchived_result = not issue.is_empty()
	if not issue.is_empty() and not _stale_conversion():
		_set_status(issue)
	if not issue.is_empty():
		activity.finish("Needs attention", issue)
	elif _stale_conversion():
		activity.finish("Needs attention", "Conversion settings changed. Update the preview to use the new settings.")
	elif not prepared:
		activity.finish("Needs attention", "Picture saved to History. Try a smaller drawing size for the preview.")
	else:
		activity.finish("Ready", "Picture saved to History")


func _run_work(work: Callable, done: Callable) -> void:
	_work = Thread.new()
	if _work.start(work) != OK:
		_work = null
		active = {}
		_set_status("The studio could not start this task. Try closing another app.")
		if activity.running:
			_unarchived_result = (result != null or not animation_result.is_empty()) and not _conversion_task
			activity.finish("Needs attention", _status.text + (" Save the returned artwork separately." if _unarchived_result else ""))
	else:
		_work_done = done
		set_process(true)
	_refresh_actions()


func _process(delta: float) -> void:
	if _gif_playing:
		var index := int(_gif_seek.value)
		_gif_elapsed += delta * 1000.0
		if not is_visible_in_tree():
			_play_gif(false)
		elif _gif_elapsed >= maxi(10, animation_preview.frames[index].ms):
			_gif_elapsed = 0.0
			if _gif_seek.value < _gif_seek.max_value:
				_gif_seek.value += 1
			elif _gif_plays == 1:
				_play_gif(false)
			else:
				_gif_plays = maxi(0, _gif_plays - 1)
				_gif_seek.value = 0
	if not _work:
		return
	if _work.is_alive():
		if _conversion_task:
			var progress := _conversion_task.status()
			if not progress.is_empty() and progress != _status.text:
				_set_status(progress)
				activity.report(progress, 2)
		return
	var outcome: Variant = _work.wait_to_finish()
	var done := _work_done
	_work = null
	_work_done = Callable()
	set_process(_gif_playing)
	done.call(outcome)
	_refresh_actions()


func _exit_tree() -> void:
	if _conversion_task:
		_conversion_task.cancel()
	if _work:
		_work.wait_to_finish()


func _show_result(picture: Image, job: Dictionary) -> void:
	result = picture
	result_job = job
	_protect.set_pressed_no_signal(job.protect)
	_width.set_value_no_signal(job.drawing_size.x)
	_height.set_value_no_signal(job.drawing_size.y)
	_fit.select(job.fit)
	if not job.images.is_empty():
		var source: Image = job.images[0]
		_before.show_picture(source)
		_before_label.text = "Original · %d × %d" % [source.get_width(), source.get_height()]
	else:
		_before.show_picture(null)
		_before_label.text = "Original"
	_before.selection = _conversion_area if job.provider == "pixels" else job.area
	_refresh_result()


func _protected_result() -> bool:
	return not result_job.is_empty() and not result_job.has("layer_context") and result_job.get("mode") == 3 and not result_job.images.is_empty() and _protect.button_pressed


func _refresh_result() -> void:
	if result == null:
		return
	if result_job.get("provider") == "pixels":
		prepared = result
		_compare_original = false
		_compare.text = "Show original in result"
		_after.show_picture(prepared)
		_after_label.text = "Earlier preview · Update to apply these settings" if _stale_conversion() else _conversion_caption()
		if not _stale_conversion():
			_conversion.show_palette(result_job.get("conversion_palette", []))
		_update_inspection()
		_refresh_actions()
		return
	if _protected_result():
		var original: Image = result_job.images[0]
		prepared = Art.protected_preview(original, result, result_job.area)
		_width.value = original.get_width()
		_height.value = original.get_height()
	else:
		prepared = Art.fit_picture(result, _drawing_size(), _fit.selected)
	_after.show_picture(prepared)
	_after_label.text = ("Simulated result" if result_job.get("simulated", false) else "Result") + " · %d × %d" % [result.get_width(), result.get_height()]
	if prepared and prepared.get_size() != result.get_size():
		_after_label.text += " → %d × %d drawing" % [prepared.get_width(), prepared.get_height()]
	if prepared == null:
		_set_status("This picture needs more room in memory. Try a smaller drawing size.")
	_update_inspection()
	_refresh_actions()


func _conversion_caption() -> String:
	if _stale_conversion():
		return "Earlier preview · Update to apply these settings"
	var size := prepared.get_size()
	var caption := "Finished · %d × %d" % [size.x, size.y]
	var used: Array = result_job.get("conversion_detail", [])
	if used.size() == 2:
		caption += "  |  Detail %d × %d" % [int(used[0]), int(used[1])]
	if result_job.has("conversion_count"):
		var count: int = int(result_job.conversion_count)
		caption += "  |  %s colors" % (str(count) if count <= Convert.COUNT_LIMIT else "Over " + str(Convert.COUNT_LIMIT))
	if not result_job.get("conversion_settings", {}).is_empty() and result_job.get("area", Rect2i()).has_area():
		caption += " · Marked colors kept"
	return caption


func _open_new() -> void:
	if prepared and not _stale_conversion():
		if result_job.has("pose_context"):
			_preview_placement()
		else:
			open_drawing_requested.emit(prepared, result_job.get("source_path", ""))


func _add_layer() -> void:
	if prepared == null or _stale_conversion():
		return
	if _protected_result():
		var region: Rect2i = result_job.area
		add_layer_requested.emit(prepared.get_region(region), region, result_job.source_id, result_job.source_revision)
	else:
		add_layer_requested.emit(prepared, Rect2i(), result_job.get("source_id", 0), result_job.get("source_revision", 0))


func _preview_placement() -> void:
	if result and not _stale_conversion():
		if result_job.has("pose_context"):
			pose_requested.emit(result, result_job)
		else:
			placement_requested.emit(result, result_job)


func mark_accepted(job: Dictionary, destination: String, finished := Vector2i.ZERO) -> void:
	var id: String = job.get("history_id", "")
	if not id.is_empty():
		store.accept_result(id, destination, finished)
		if result_job.get("history_id") == id:
			activity.clear()


func _edit_reusable() -> void:
	if result and not _stale_conversion():
		reusable_requested.emit(result, result_job)


func _protect_result() -> bool:
	if not _unarchived_result:
		return false
	_set_status("History could not save the last result. Make a separate copy before continuing, or choose Reject to give it up.")
	return true


func _request_rejection() -> void:
	if not _protect_result():
		_reject_result()
		return
	var confirm := ConfirmationDialog.new()
	confirm.title = "Give up this result?"
	confirm.dialog_text = "History could not save this result. If you have no separate copy, you will lose it."
	confirm.ok_button_text = "Give up result"
	confirm.confirmed.connect(_reject_result)
	confirm.confirmed.connect(confirm.queue_free)
	confirm.canceled.connect(confirm.queue_free)
	add_child(confirm)
	confirm.popup_centered()


func _reject_result() -> void:
	activity.clear()
	_unarchived_result = false
	_play_gif(false)
	animation_preview = {}
	animation_result.clear()
	result = null
	prepared = null
	result_job = {}
	_compare_original = false
	_compare.text = "Show original in result"
	_conversion.show_palette([])
	_after.show_picture(null)
	_after_label.text = "Result"
	show_sources(false)
	_set_status("Preview dismissed. Your existing artwork is unchanged.")


func _variation_from_result() -> void:
	_use_result_as_source(4, "Previous result selected. Describe what you want to vary.")


func _convert_result() -> void:
	_use_result_as_source(1, "Previous result selected. Adjust pixel detail and colors, then preview the local conversion.")


func _use_result_as_source(next_mode: int, notice: String) -> void:
	if _protect_result():
		return
	if _stale_conversion():
		return
	var next := prepared if prepared else result
	if next == null:
		return
	var original_path := str(result_job.get("source_path", ""))
	_prompt.text = result_job.draft
	_reject_result()
	set_source(next, "Previous result", original_path)
	_set_mode(next_mode)
	_set_status(notice)


func _cancel() -> void:
	if active.is_empty() or activity.stopping:
		return
	activity.request_stopping()
	if _conversion_task:
		_conversion_task.cancel()
	elif _active_provider:
		_active_provider.cancel()


func _open_guide() -> void:
	var guide := Guide.new()
	guide.set_idea(_prompt.text)
	guide.description_built.connect(func(text: String) -> void:
		_prompt.text = text
		_update_price()
	)
	add_child(guide)
	guide.popup_centered()


func _open_instruction_tools(stale := false) -> void:
	_sync_direction_reference()
	var ui := _dialogs._panel("Full artwork instructions", 690, 440, "Keep these instructions", true)
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	var label := UI.wrapped("Settings or reference pictures changed since you edited these instructions. Read them again before keeping them, or compare them with the current suggestions." if stale else "These are the full instructions for this request. You can edit them, compare suggestions, or use a saved template.", 13)
	column.add_child(label)
	var editor := TextEdit.new()
	editor.text = _job().prompt
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.custom_minimum_size.y = 245
	column.add_child(editor)
	var tools := HFlowContainer.new()
	column.add_child(tools)
	var draft := {"restored": false, "recommended": ""}
	tools.add_child(UI.button("Restore recommended", "Rebuild the instructions from the current controls.", func() -> void:
		editor.text = _job(false).prompt
		draft.restored = true
		draft.recommended = editor.text
	))
	tools.add_child(UI.button("Compare with recommended", "Read the current suggestions without changing your draft.", func() -> void:
		_dialogs.read_instructions("Recommended instructions", _job(false).prompt, dialog)
	))
	tools.add_child(UI.button("Copy instructions", "Copy these instructions to the clipboard.", func() -> void: DisplayServer.clipboard_set(editor.text)))
	tools.add_child(UI.button("Saved templates", "Name, find, copy, or reuse instructions stored on this computer.", _prompt_library.bind(editor)))
	tools.add_child(UI.button("Last submitted instructions", "Read the most recent actual request held in local History.", func() -> void:
		for entry in store.results:
			if entry.get("instructions", "") != "":
				editor.text = entry.instructions
				break
	))
	dialog.confirmed.connect(func() -> void:
		prompt_override = "" if draft.restored and editor.text == draft.recommended else editor.text.left(32000)
		_override_context = _instruction_context()
		_set_status("Saved custom instructions for this request." if not prompt_override.is_empty() else "The next request will use recommended instructions.")
		if stale:
			_confirm_request.call_deferred()
	)
	dialog.popup_centered_clamped(Vector2i(650, 496))


func _prompt_library(editor: TextEdit) -> void:
	var ui := _dialogs._panel("Saved artwork instruction templates", 660, 434, "Close", false, editor.get_window())
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	var purposes := ["General artwork", "Character identity", "Directional reference", "Movement"]
	var entries: Array = provider_preferences.get_value("prompt", "templates", [])
	entries = entries.duplicate(true)
	var legacy: String = provider_preferences.get_value("prompt", "custom", "")
	if not legacy.is_empty():
		entries.append({"name": "Custom instructions from 1.5", "purpose": 0, "description": "", "text": legacy})
		provider_preferences.erase_section_key("prompt", "custom")
		provider_preferences.set_value("prompt", "templates", entries)
		save_providers()
	var search := LineEdit.new()
	search.placeholder_text = "Search by name or description"
	column.add_child(search)
	var filter := _choice(column, ["All purposes"] + purposes, "PromptTemplatePurposeFilter", func(_index: int) -> void: pass)
	var list := ItemList.new()
	list.custom_minimum_size.y = 82
	column.add_child(list)
	var label := LineEdit.new()
	label.placeholder_text = "Template name"
	label.max_length = 100
	column.add_child(label)
	var purpose := _choice(column, purposes, "PromptTemplatePurpose", func(_index: int) -> void: pass)
	var description := LineEdit.new()
	description.placeholder_text = "Short description (optional)"
	description.max_length = 240
	column.add_child(description)
	var content := TextEdit.new()
	content.text = editor.text
	content.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	content.custom_minimum_size.y = 124
	column.add_child(content)
	var status := UI.wrapped("Save the current request as a template or choose an existing template.", 12)
	column.add_child(status)
	var selection := {"index": -1}
	var refresh := func() -> void:
		list.clear()
		for index in entries.size():
			var item: Dictionary = entries[index]
			if filter.selected > 0 and int(item.purpose) != filter.selected - 1:
				continue
			if not search.text.strip_edges().is_empty() and (item.name + " " + item.description).findn(search.text.strip_edges()) < 0:
				continue
			list.add_item(item.name + " · " + purposes[int(item.purpose)])
			list.set_item_metadata(list.item_count - 1, index)
			if index == selection.index:
				list.select(list.item_count - 1)
	list.item_selected.connect(func(index: int) -> void:
		selection.index = list.get_item_metadata(index)
		var item: Dictionary = entries[selection.index]
		label.text = item.name
		purpose.select(item.purpose)
		description.text = item.description
		content.text = item.text
	)
	search.text_changed.connect(func(_value: String) -> void: refresh.call())
	filter.item_selected.connect(func(_index: int) -> void: refresh.call())
	var save := func() -> void:
		provider_preferences.set_value("prompt", "templates", entries)
		save_providers()
		refresh.call()
	var actions := HFlowContainer.new()
	column.add_child(actions)
	actions.add_child(UI.button("New from request", "Set up a new template with the current request.", func() -> void:
		selection.index = -1
		label.clear()
		description.clear()
		content.text = editor.text
		refresh.call()
	))
	actions.add_child(UI.button("Save template", "Save the name, purpose, description, and exact text on this computer.", func() -> void:
		if label.text.strip_edges().is_empty() or content.text.strip_edges().is_empty() or content.text.length() > 32000:
			status.text = "Enter a name and between 1 and 32,000 characters of instructions."
			return
		var record := {"name": label.text.strip_edges(), "description": description.text, "purpose": purpose.selected, "text": content.text}
		if selection.index < 0:
			if entries.size() >= 100:
				status.text = "Remove a template before saving another. The library holds up to 100 templates."
				return
			selection.index = entries.size()
			entries.append(record)
		else:
			entries[selection.index] = record
		save.call()
		status.text = "Template saved."
	))
	actions.add_child(UI.button("Duplicate", "Give the displayed instructions a new name, then save a copy.", func() -> void:
		selection.index = -1
		label.text = (label.text + " copy").left(100)
		refresh.call()
	))
	actions.add_child(UI.button("Remove", "Confirm before deleting this template.", func() -> void:
		if selection.index < 0:
			return
		var index: int = selection.index
		var confirm := ConfirmationDialog.new()
		confirm.title = "Remove this template?"
		confirm.dialog_text = "Remove “" + entries[index].name + "” from the local template library?"
		dialog.add_child(confirm)
		confirm.canceled.connect(confirm.queue_free)
		confirm.confirmed.connect(func() -> void:
			entries.remove_at(index)
			selection.index = -1
			save.call()
			confirm.queue_free()
		)
		confirm.popup_centered()
	))
	actions.add_child(UI.button("Copy", "Copy the displayed instructions to the clipboard.", func() -> void: DisplayServer.clipboard_set(content.text)))
	actions.add_child(UI.button("Use in this request", "Copy the displayed instructions into the request editor for review.", func() -> void:
		editor.text = content.text
		dialog.queue_free()
	))
	refresh.call()
	dialog.popup_centered()


func _open_options() -> void:
	_dialogs.art_options(OPTIONS, options, mode, func(updated: Dictionary) -> void:
		options = updated
		_update_price()
	)


func _open_setup() -> void:
	if practice_only:
		help_requested.emit("Online AI setup", self)
		return
	_dialogs.setup(cloud, store, _set_status, _vault, func(topic: String, parent: Node) -> void: help_requested.emit(topic, parent))


func _open_offline_setup() -> void:
	if practice_only:
		help_requested.emit("Offline AI setup", self)
		return
	var setup := OfflineSetup.new()
	setup.install = offline_install
	setup.file_chooser = file_chooser
	setup.help_requested.connect(func(parent: Node) -> void: help_requested.emit("Offline AI setup", parent))
	setup.model_selected.connect(_select_offline_model)
	setup.test_requested.connect(_test_offline_model)
	add_child(setup)
	setup.popup_centered()


func _select_offline_model(id: String) -> void:
	for index in range(_providers.size()):
		if _providers[index].provider_id == id:
			_pick_provider(index)
			return


func _test_offline_model(id: String) -> void:
	if provider == null or provider.provider_id != id or not active.is_empty() or _work != null:
		_set_status("Wait for the current artwork task before testing the local model.")
		return
	var job := _job()
	job.mode = 0
	job.prompt = "Pixel art illustration of a little terracotta plant pot beside a book on a sunny windowsill"
	job.draft = job.prompt
	job.images = []
	job.names = []
	job.area = Rect2i()
	job.background = "auto"
	job.options = {}
	job.size = provider.sizes[0]
	job.drawing_size = job.size
	job.quality = 0
	job.source_path = ""
	job.source_id = 0
	job.source_revision = 0
	job.installation_test = true
	_submit(job, provider, 0)


func _open_history() -> void:
	if _work == null and active.is_empty():
		_dialogs.show_history(store, _restore_result, _compare_history)


func _restore_result(entry: Dictionary) -> void:
	if _protect_result():
		return
	activity.clear()
	_end_animation_request()
	_reset_instructions()
	if entry.has("gif"):
		var bytes := store.open_gif(entry.gif)
		if bytes.is_empty():
			_set_status("This stored animation could not be opened. Look for the saved original GIF.")
			return
		_reject_result()
		result_job = entry.duplicate(true)
		result_job.history_id = entry.id
		var dimensions: Array = entry.get("finished_size", entry.get("drawing_size", [128, 128]))
		result_job.drawing_size = Vector2i(int(dimensions[0]), int(dimensions[1]))
		var references: Array[Image] = []
		for key: String in entry.get("sources", []):
			var reference := store.open_image(key)
			if reference:
				references.append(reference)
		result_job.images = references
		animation_result = bytes
		_set_status("Opening the saved GIF locally…")
		_run_work(func() -> Dictionary: return {"preview": Sprites.Decoder.decode(bytes)}, _gif_opened.bind(entry.id, true))
		return
	var picture := store.open_image(entry.picture)
	if picture == null:
		_set_status("This stored picture could not be opened. It might have been moved or deleted.")
		return
	var sources: Array[Image] = []
	for key: String in entry.get("sources", []):
		var source := store.open_image(key)
		if source:
			sources.append(source)
	var saved_size: Array = entry.get("drawing_size", [picture.get_width(), picture.get_height()])
	var rectangle: Array = entry.get("area", [0, 0, 0, 0])
	var job := entry.duplicate(true)
	job.history_id = entry.id
	if entry.get("animation_pose", false):
		job.pose_context = {"destination": entry.get("destination", "")}
	job.images = sources
	job.drawing_size = Vector2i(int(saved_size[0]), int(saved_size[1]))
	job.area = Rect2i(int(rectangle[0]), int(rectangle[1]), int(rectangle[2]), int(rectangle[3]))
	job.source_id = 0
	job.source_revision = 0
	var original_path: String = str(entry.get("original_picture", ""))
	job.source_path = original_path if original_path.is_absolute_path() and original_path.length() <= 4096 else ""
	_prompt.text = entry.draft
	options = entry.get("options", {})
	pictures = sources
	names.assign(entry.get("names", []))
	source_path = job.source_path
	source_id = 0
	source_revision = 0
	_set_mode(int(entry.mode))
	if job.get("provider") == "pixels":
		var extent := sources[0].get_size() if not sources.is_empty() else picture.get_size()
		var settings := _read_conversion(entry.get("conversion_settings", {}), extent)
		_conversion.apply_history(settings, extent)
		_conversion_area = job.area
		_conversion.area_marking = _conversion_area.has_area()
		job.conversion_revision = _conversion_revision
	show_sources()
	area = job.area
	_show_result(picture, job)
	_set_status("Opened from local history. No request was sent.")


func _stored_conversion(settings: Dictionary) -> Dictionary:
	var stored := settings.duplicate()
	var size: Vector2i = settings.detail
	stored.detail = [size.x, size.y]
	stored.erase("size")
	stored.erase("area")
	for key in ["outline_color", "background_color"]:
		stored[key] = settings[key].to_html()
	return stored


func _read_conversion(data: Dictionary, source: Vector2i) -> Dictionary:
	if data.is_empty():
		return {}
	var recovered := Convert.defaults(source)
	for key in ["fit", "method", "colors", "thickness", "families", "background"]:
		if data.get(key) is float or data.get(key) is int:
			recovered[key] = int(data[key])
	for key in ["accuracy", "brightness", "contrast", "intensity", "hue", "edges", "texture", "tolerance"]:
		if (data.get(key) is float or data.get(key) is int) and is_finite(float(data[key])):
			recovered[key] = clampf(float(data[key]), -2.0, 2.5)
	for key in ["dither", "cleanup", "outline"]:
		recovered[key] = data.get(key) == true
	for key in ["outline_color", "background_color"]:
		if data.get(key) is String and Color.html_is_valid(data[key]):
			recovered[key] = Color.html(data[key])
	for key in ["custom", "locked"]:
		if data.get(key) is Array and data[key].size() <= 1024:
			for value: Variant in data[key]:
				if (value is int or value is float) and value >= 0 and value <= 16777215:
					recovered[key].append(int(value))
	if data.get("detail") is Array and data.detail.size() == 2 and (data.detail[0] is float or data.detail[0] is int) and (data.detail[1] is float or data.detail[1] is int):
		var dimensions := Vector2i(int(data.detail[0]), int(data.detail[1]))
		if Artwork.valid_size(dimensions):
			recovered.detail = dimensions
	recovered.fit = clampi(recovered.fit, 0, 2)
	recovered.method = clampi(recovered.method, 0, 1)
	recovered.colors = clampi(recovered.colors, 0, 1024)
	recovered.background = clampi(recovered.background, 0, 2)
	return recovered


func _compare_history(entry: Dictionary) -> void:
	var picture := store.open_image(entry.picture)
	if picture:
		_before.show_picture(picture)
		_before_label.text = "Earlier result · %d × %d" % [picture.get_width(), picture.get_height()]
		_before.allow_selection = false
		_set_status("Reviewing an earlier result alongside the current preview.")


func _set_status(message: String) -> void:
	_status.text = message
