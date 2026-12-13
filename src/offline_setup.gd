extends AcceptDialog

const UI = preload("res://src/studio_style.gd")
const Catalog = preload("res://src/offline_catalog.gd")
const Hardware = preload("res://src/offline_hardware.gd")
const Installation = preload("res://src/offline_install.gd")

signal model_selected(id: String)
signal test_requested(id: String)
signal help_requested(parent: Node)

var install: Installation
var _computer: Label
var _availability: Label
var _choice_info: Label
var _status: Label
var _backend: OptionButton
var _model: OptionButton
var _download: Button
var _import: Button
var _cancel: Button
var _choose: Button
var _test: Button
var _remove: Button
var _remove_engine: Button


func _ready() -> void:
	title = "Offline AI"
	ok_button_text = "Done"
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(625, 476)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var column := UI.column(scroll, 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UI.label("Create artwork on this computer", 20, UI.TEXT, "heading"))
	column.add_child(UI.wrapped("Once the model is installed, artwork stays on this computer. Offline creation needs no internet, account, or API credits."))
	var system_row := UI.row(column, 6)
	system_row.add_child(UI.button("Help me use this screen", "Explain checking hardware, installing, and running the offline model.", func() -> void: help_requested.emit(self)))
	var check := UI.button("Check this computer", "Read the graphics card, system memory, and available storage.", install.inspect)
	check.name = "OfflineHardwareCheck"
	system_row.add_child(check)
	_computer = UI.wrapped("", 13)
	column.add_child(_computer)
	column.add_child(HSeparator.new())
	var row := UI.row(column, 7)
	row.add_child(UI.label("Model"))
	_model = OptionButton.new()
	_model.name = "OfflineModel"
	for id: String in Catalog.SUPPORTED_MODELS:
		_model.add_item(Catalog.MODELS[id].title)
	_model.select(maxi(0, Catalog.SUPPORTED_MODELS.find(install.selected_model)))
	_model.item_selected.connect(_choice_changed)
	row.add_child(_model)
	row.add_child(UI.label("Use"))
	_backend = OptionButton.new()
	_backend.name = "OfflineBackend"
	for id: String in Catalog.RUNTIMES:
		_backend.add_item(Catalog.RUNTIMES[id].title)
	_backend.select(maxi(0, Catalog.RUNTIMES.keys().find(install.backend)))
	_backend.item_selected.connect(_choice_changed)
	row.add_child(_backend)
	_choice_info = UI.wrapped("")
	column.add_child(_choice_info)
	_availability = UI.wrapped("", 13, UI.ACCENT)
	column.add_child(_availability)
	var actions := UI.row(column, 6)
	_download = UI.button("Download and install", "Review package sizes and licensing before starting the download.", _confirm_install, "primary")
	_download.name = "OfflineInstall"
	actions.add_child(_download)
	_cancel = UI.button("Cancel download", "Stop the current download.", install.cancel_download)
	actions.add_child(_cancel)
	_choose = UI.button("Use this model", "Make the installed model the active offline provider.", _use_model.bind(false))
	_choose.name = "OfflineChooseModel"
	actions.add_child(_choose)
	_test = UI.button("Make a test picture", "Try an actual picture using this model and processing option.", _use_model.bind(true))
	_test.name = "OfflineTestModel"
	actions.add_child(_test)
	var removal := UI.row(column, 6)
	_import = UI.button("Install from a file", "Verify and install a package you already downloaded on this or another computer.", _choose_existing, "ghost")
	_import.name = "OfflineImport"
	removal.add_child(_import)
	_remove = UI.button("Remove model", "Delete the model from this computer. Artwork files stay available.", _confirm_remove.bind(false), "ghost")
	_remove.name = "OfflineRemoveModel"
	removal.add_child(_remove)
	_remove_engine = UI.button("Remove processing files", "Remove the selected runtime shared by the installed models.", _confirm_remove.bind(true), "ghost")
	_remove_engine.name = "OfflineRemoveRuntime"
	removal.add_child(_remove_engine)
	_status = UI.wrapped("", 13)
	column.add_child(_status)
	install.changed.connect(_refresh)
	_refresh()
	if install.hardware.is_empty():
		install.inspect()


func _model_id() -> String:
	return Catalog.SUPPORTED_MODELS[_model.selected]


func _backend_id() -> String:
	return Catalog.RUNTIMES.keys()[_backend.selected]


func _choice_changed(_index: int) -> void:
	_refresh()


func _refresh() -> void:
	var id := _model_id()
	var backend := _backend_id()
	var model: Dictionary = Catalog.MODELS[id]
	var hardware := install.hardware
	var windows := Hardware.windows_supported()
	var ready_model := install.model_ready(id)
	var ready_runtime := install.runtime_ready(backend)
	var locked := install.busy or install.generating
	var issue := Hardware.model_problem(id, hardware, backend) if not hardware.is_empty() else ""
	var free := Hardware.free_space(install.directory)
	if hardware.is_empty():
		_computer.text = "Windows hardware check pending." if windows else "The offline model installer supports Windows on 64-bit Intel and AMD computers."
	else:
		var adapters := PackedStringArray()
		for adapter: Dictionary in hardware.graphics:
			var label: String = adapter.name + (" · " + Catalog.gib(int(adapter.dedicated)) + " dedicated" if int(adapter.dedicated) > 0 else " · shared memory or unreported")
			adapters.append(label)
		var graphics := ", ".join(adapters) if not adapters.is_empty() else "Graphics memory could not be determined"
		var space := Catalog.gib(free) + " storage free" if free >= 0 else "Storage space unavailable"
		_computer.text = "%s\n%s memory · %s free now · %s\n%s" % [hardware.cpu, Catalog.gib(int(hardware.ram)), Catalog.gib(int(OS.get_memory_info().get("free", hardware.available))), space, graphics]
		if hardware.vulkan:
			_computer.text += "\nVulkan graphics software found. Make a test picture to check acceleration."
	_choice_info.text = "%s\nModel storage %s. %s\n%s" % [model.description, Catalog.package_size(model.bytes),
		"The graphics card usually works faster." if backend == "vulkan" else "The processor works without a separate graphics card. A picture can take several minutes or longer.",
		"Try Stable Diffusion 1.5 first if this is your first installation." if id == "sdxl" else "Recommended first model."]
	_choice_info.text += "\nPlan for %d GB of memory and %d GB of graphics memory if using a card. One picture can guide a change. Expect a solid background and changes throughout the picture. Check hands and matching details." % [model.ram_gib,model.vram_gib]
	_choice_info.text += "\n%s allows commercial art with conditions. Respect privacy and rights. Harmful uses are restricted. Read the terms before sharing the model." % model.license
	var parts := "%s · %s" % ["Model installed" if ready_model else "Model download needed", "Processing files installed" if ready_runtime else "Processing files download needed"]
	_availability.text = parts if issue.is_empty() else parts + "\n" + issue
	_status.text = install.message
	_model.disabled = locked
	_backend.disabled = locked
	_download.disabled = locked or not windows or (ready_model and ready_runtime) or not issue.is_empty()
	_import.disabled = locked or not windows
	_cancel.visible = install.busy and install.message.begins_with("Downloading")
	_choose.disabled = locked or not windows or not ready_model or not ready_runtime or not issue.is_empty()
	_test.disabled = _choose.disabled
	_remove.disabled = locked or not FileAccess.file_exists(install.model_file(id))
	_remove_engine.disabled = locked or not DirAccess.dir_exists_absolute(install.runtime_folder(backend))


func _confirm_install() -> void:
	var model := _model_id()
	var backend := _backend_id()
	var info: Dictionary = Catalog.MODELS[model]
	var bullets := PackedStringArray()
	var size := 0
	for package in install.required_downloads(model, backend):
		size += int(package.bytes)
		bullets.append("%s · %s" % [package.title, Catalog.package_size(package.bytes)])
	var dialog := _dialog("Install %s?" % info.title, "Download and install", 510, 190)
	var panel: VBoxContainer = dialog.get_node("Body/Details")
	panel.add_child(UI.wrapped("Download %s from the runtime and model publishers. The studio checks the files before installing them." % Catalog.package_size(size)))
	panel.add_child(UI.wrapped("\n".join(bullets), 13, UI.TEXT))
	panel.add_child(UI.wrapped("The model uses the %s license, which includes use restrictions." % info.license, 13))
	panel.add_child(UI.button("Read model license", "Open the model publisher's license in your browser.", func() -> void: OS.shell_open(info.license_url), "ghost"))
	dialog.confirmed.connect(install.install.bind(model, backend), CONNECT_ONE_SHOT)
	dialog.popup_centered()


func _use_model(as_test: bool) -> void:
	var id := _model_id()
	if not install.choose(id, _backend_id()):
		_status.text = "The studio could not save this choice. Check the storage folder."
		return
	model_selected.emit(id)
	if as_test:
		test_requested.emit(id)
	queue_free()


func _choose_existing() -> void:
	var id := _model_id()
	var device := _backend_id()
	var model := Catalog.model_package(id)
	var runtime := Catalog.runtime_package(device)
	var picker := FileDialog.new()
	picker.name = "OfflinePackagePicker"
	picker.title = "Choose a downloaded offline package"
	picker.theme = theme
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.safetensors, *.gguf, *.zip ; Model or processing package"])
	picker.file_selected.connect(func(path: String) -> void:
		picker.queue_free()
		if path.get_extension().to_lower() in ["safetensors", "gguf"]:
			install.import_verified_package(path, model)
		elif path.get_extension().to_lower() == "zip":
			install.import_verified_package(path, runtime)
		else:
			_status.text = "Choose the model or processing package for these settings."
	)
	picker.canceled.connect(picker.queue_free)
	add_child(picker)
	picker.popup_centered(Vector2i(700, 435))


func _confirm_remove(runtime: bool) -> void:
	var id := _backend_id() if runtime else _model_id()
	var caption: String = Catalog.RUNTIMES[id].title if runtime else Catalog.MODELS[id].title
	var needed := "The selected processing files are shared by your models. Install them again to use this processing option." if runtime else "This frees the model's storage. You can download it again later."
	var dialog := _dialog("Remove %s?" % caption, "Remove files", 490, 120)
	var panel: VBoxContainer = dialog.get_node("Body/Details")
	panel.add_child(UI.wrapped(needed + " Your saved artwork and history stay on this computer."))
	dialog.confirmed.connect(func() -> void:
		var removed := install.remove_runtime(id) if runtime else install.remove_model(id)
		_status.text = "Files removed." if removed else "The files could not be removed. Close local generation and try again."
	)
	dialog.popup_centered()


func _dialog(heading: String, button: String, width: int, height: int) -> AcceptDialog:
	var dialog := AcceptDialog.new()
	dialog.title = heading
	dialog.theme = theme
	dialog.ok_button_text = button
	dialog.add_cancel_button("Cancel")
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	var body := ScrollContainer.new()
	body.name = "Body"
	body.custom_minimum_size = Vector2(width, height)
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(body)
	var details := UI.column(body, 7)
	details.name = "Details"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(dialog)
	return dialog
