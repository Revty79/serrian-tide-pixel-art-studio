extends Node

signal changed
signal finished(message: String, okay: bool)

const Catalog = preload("res://src/offline_catalog.gd")
const Hardware = preload("res://src/offline_hardware.gd")
const Artwork = preload("res://src/artwork.gd")

var directory := "user://offline-ai"
var hardware: Dictionary = {}
var backend := "vulkan"
var selected_model := "sd15"
var busy := false
var generating := false
var message := ""
var _download_pid := -1
var _queue: Array[Dictionary] = []
var _package: Dictionary = {}
var _temporary := ""
var _task: Thread
var _task_kind := ""
var _last_update := 0
var _stop_queue := false


func _ready() -> void:
	directory = ProjectSettings.globalize_path(directory)
	_read_choices()
	set_process(false)


func inspect() -> void:
	if not busy:
		busy = true
		message = "Checking this computer…"
		_work("hardware", Hardware.inspect.bind(directory))
		changed.emit()


func _read_choices() -> void:
	var file := ConfigFile.new()
	if file.load(directory.path_join("settings.cfg")) == OK:
		var model := str(file.get_value("models", "selected", "sd15"))
		var device := str(file.get_value("models", "backend", "vulkan"))
		if Catalog.MODELS.has(model):
			selected_model = model
		if Catalog.RUNTIMES.has(device):
			backend = device
	elif not FileAccess.file_exists(OS.get_environment("SystemRoot").path_join("System32/vulkan-1.dll")):
		backend = "cpu"


func choose(model: String, device: String) -> bool:
	if busy or generating or not Catalog.MODELS.has(model) or not Catalog.RUNTIMES.has(device):
		return false
	var data := ConfigFile.new()
	data.set_value("models", "selected", model)
	data.set_value("models", "backend", device)
	if DirAccess.make_dir_recursive_absolute(directory) != OK or Artwork.write_local(directory.path_join("settings.cfg"), data.encode_to_text().to_utf8_buffer()) != OK:
		return false
	selected_model = model
	backend = device
	changed.emit()
	return true


func model_file(id: String) -> String:
	return directory.path_join("models").path_join(Catalog.MODELS[id].file)


func runtime_folder(device: String) -> String:
	return directory.path_join("runtime").path_join(Catalog.RELEASE + "-" + device)


func executable(device: String) -> String:
	return runtime_folder(device).path_join("sd-cli.exe")


func model_ready(id: String) -> bool:
	var path := model_file(id)
	var expected: Dictionary = Catalog.MODELS[id]
	var entry := FileAccess.open(path, FileAccess.READ)
	if entry == null or entry.get_length() != expected.bytes:
		return false
	return FileAccess.get_file_as_string(path + ".verified") == _stamp(path, expected.sha256)


func runtime_ready(device: String) -> bool:
	return _runtime_present(runtime_folder(device), device, Catalog.RUNTIMES[device].sha256)


func required_downloads(id: String, device: String) -> Array[Dictionary]:
	var packages: Array[Dictionary] = []
	if not runtime_ready(device):
		packages.append(Catalog.runtime_package(device))
	if not model_ready(id):
		packages.append(Catalog.model_package(id))
	return packages


func install(id: String, device: String) -> void:
	if busy or generating or not Hardware.windows_supported():
		return
	_queue = required_downloads(id, device)
	if _queue.is_empty():
		finished.emit("This model and its runtime are already installed.", true)
		return
	var needed := 128 * 1024 * 1024
	for package in _queue:
		needed += int(package.bytes) + int(package.get("installed_bytes", 0))
	var free := Hardware.free_space(directory)
	if free >= 0 and free < needed:
		finished.emit("There is not enough storage to install this model. Free about %s on this drive." % Catalog.gib(needed - free), false)
		return
	if DirAccess.make_dir_recursive_absolute(directory.path_join("downloads")) != OK:
		finished.emit("The studio could not open its model storage folder.", false)
		return
	busy = true
	_next_download()


func _next_download() -> void:
	if _queue.is_empty():
		_done("Installation ready. Select the model and try a test picture.", true)
		return
	_package = _queue.pop_front()
	var suffix := Crypto.new().generate_random_bytes(8).hex_encode()
	_temporary = directory.path_join("downloads").path_join(_package.file + "." + suffix + ".part")
	message = "Starting download of %s…" % _package.title
	var curl := OS.get_environment("SystemRoot").path_join("System32/curl.exe")
	var args := PackedStringArray(["--disable", "--fail", "--location", "--max-redirs", "5", "--proto", "=https", "--proto-redir", "=https", "--silent",
		"--connect-timeout", "20", "--max-time", "7200", "--speed-time", "90", "--speed-limit", "1024", "--max-filesize", str(_package.bytes),
		"--output", _temporary, _package.url])
	_download_pid = OS.create_process(curl, args, false) if FileAccess.file_exists(curl) else -1
	if _download_pid < 0:
		_done("Windows could not start its download tool. You can use Install from a file with a download from the publisher.", false)
		return
	set_process(true)
	changed.emit()


func _download_finished(code: int) -> void:
	if code != 0:
		var hint := "The download stopped before the complete package arrived. Check your connection and available storage, then try again."
		if code == 23:
			hint = "The download could not be written. Check available storage and folder permissions."
		elif code == 60:
			hint = "Windows could not confirm the publisher's secure connection. Check your Windows updates or network settings."
		_done(hint, false)
		return
	message = "Checking the downloaded files…"
	_work("install", _install_verified.bind(_temporary, _package, directory))
	changed.emit()


func import_verified_package(path: String, package: Dictionary) -> void:
	if busy or generating:
		return
	var expected := Catalog.model_package(package.id) if package.kind == "model" else Catalog.runtime_package(package.id)
	if not FileAccess.file_exists(path):
		finished.emit("The selected package could not be opened.", false)
		return
	var needed: int = expected.bytes + int(expected.get("installed_bytes", 0))
	var available := Hardware.free_space(directory)
	if available >= 0 and available < needed:
		finished.emit("There is not enough space to copy and install this package. Free about %s." % Catalog.gib(needed - available), false)
		return
	if DirAccess.make_dir_recursive_absolute(directory.path_join("downloads")) != OK:
		finished.emit("The studio could not open its model storage folder.", false)
		return
	busy = true
	_package = expected
	_queue.clear()
	_temporary = directory.path_join("downloads").path_join(expected.file + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".part")
	message = "Checking the selected package…"
	_work("install", _copy_and_install.bind(path, _temporary, expected, directory))
	changed.emit()


func stop_after_current_step() -> void:
	if busy:
		_queue.clear()
		cancel_download()


func cancel_download() -> void:
	if busy and _download_pid >= 0:
		_queue.clear()
		if OS.is_process_running(_download_pid) and OS.kill(_download_pid) != OK and OS.is_process_running(_download_pid):
			message = "Windows could not stop the download. Wait for it to finish or try Cancel again."
			changed.emit()
			return
		_stop_queue = true
		if not OS.is_process_running(_download_pid):
			_finish_cancel()


func _finish_cancel() -> void:
	_stop_queue = false
	_download_pid = -1
	_done("Download cancelled. Installed models remain available.", false)


func _work(kind: String, task: Callable) -> void:
	_task = Thread.new()
	_task_kind = kind
	if _task.start(task) != OK:
		_task = null
		_done("The studio could not start the system check or installation. Close another app and try again.", false)
		return
	set_process(true)


func _process(_delta: float) -> void:
	if _task != null:
		if _task.is_alive():
			return
		var result: Variant = _task.wait_to_finish()
		_task = null
		if _task_kind == "hardware":
			hardware = result
			_done("Hardware check complete. Test an installed model to verify this setup.", true)
		elif not str(result).is_empty():
			_done(result, false)
		else:
			_remove_temporary()
			_next_download()
	elif _download_pid >= 0:
		if not OS.is_process_running(_download_pid):
			if _stop_queue:
				_finish_cancel()
				return
			var code := OS.get_process_exit_code(_download_pid)
			_download_pid = -1
			_download_finished(code)
		elif Time.get_ticks_msec() - _last_update >= 400:
			_last_update = Time.get_ticks_msec()
			var file := FileAccess.open(_temporary, FileAccess.READ) if FileAccess.file_exists(_temporary) else null
			var count := file.get_length() if file else 0
			message = "Downloading %s · %s of %s" % [_package.title, Catalog.package_size(count), Catalog.package_size(_package.bytes)]
			changed.emit()


func _exit_tree() -> void:
	if _task:
		_task.wait_to_finish()
	elif _download_pid >= 0:
		OS.kill(_download_pid)
	_remove_temporary()


func _done(notice: String, okay: bool) -> void:
	busy = false
	_queue.clear()
	_remove_temporary()
	set_process(false)
	message = notice
	changed.emit()
	finished.emit(notice, okay)


func _remove_temporary() -> void:
	if not _temporary.is_empty() and FileAccess.file_exists(_temporary):
		DirAccess.remove_absolute(_temporary)
	_temporary = ""


func remove_model(id: String) -> bool:
	if busy or generating or not Catalog.MODELS.has(id):
		return false
	var path := model_file(id)
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
		return false
	if FileAccess.file_exists(path + ".verified"):
		DirAccess.remove_absolute(path + ".verified")
	changed.emit()
	return true


func remove_runtime(device: String) -> bool:
	if busy or generating or not Catalog.RUNTIMES.has(device):
		return false
	var folder := runtime_folder(device)
	if not _remove_runtime_files(folder):
		return false
	changed.emit()
	return true


static func _copy_and_install(source: String, target: String, package: Dictionary, folder: String) -> String:
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null or file.get_length() != package.bytes:
		return "This is not the expected package. Check its name and size."
	if DirAccess.copy_absolute(source, target) != OK:
		return "The studio could not copy the package. Check available storage."
	return _install_verified(target, package, folder)


static func _install_verified(path: String, package: Dictionary, base: String) -> String:
	var check := FileAccess.open(path, FileAccess.READ)
	if check == null or check.get_length() != package.bytes:
		return "This package has the wrong size. Download it again."
	check.close()
	if FileAccess.get_sha256(path) != package.sha256:
		return "This download did not match the publisher's checksum. The studio will not install it."
	if package.kind == "model":
		var models := base.path_join("models")
		if DirAccess.make_dir_recursive_absolute(models) != OK:
			return "The studio could not open the models folder."
		var final := models.path_join(package.file)
		if DirAccess.rename_absolute(path, final) != OK or Artwork.write_local(final + ".verified", _stamp(final, package.sha256).to_utf8_buffer()) != OK:
			return "The studio could not finish installing the model. Check permissions and storage."
		return ""
	var root := base.path_join("runtime")
	var final := root.path_join(Catalog.RELEASE + "-" + package.id)
	var stage := final + "." + Crypto.new().generate_random_bytes(8).hex_encode()
	if DirAccess.make_dir_recursive_absolute(stage) != OK:
		return "The studio could not open a folder for the local runtime."
	var result := _unpack_runtime(path, stage, package)
	if result.is_empty():
		if _runtime_present(final, package.id, package.sha256):
			_remove_runtime_files(stage)
			return ""
		if DirAccess.dir_exists_absolute(final) and not _remove_runtime_files(final):
			result = "The existing runtime could not be replaced. Close any active model test and try again."
		elif DirAccess.rename_absolute(stage, final) != OK:
			result = "The studio could not finish installing the runtime."
	if not result.is_empty():
		_remove_runtime_files(stage)
	return result


static func _unpack_runtime(path: String, destination: String, package: Dictionary) -> String:
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return "The runtime archive could not be read."
	var installed := PackedStringArray()
	for entry in zip.get_files():
		if entry != entry.get_file() or entry in [".", ".."] or "\\" in entry or ":" in entry:
			return "This runtime archive has an unexpected folder layout."
		if entry != "sd-cli.exe" and entry.get_extension() not in ["dll", "txt"]:
			continue
		var bytes := zip.read_file(entry)
		if bytes.is_empty() or Artwork.write_local(destination.path_join(entry), bytes) != OK:
			return "The studio could not extract the local runtime. Check available storage."
		installed.append(entry)
	zip.close()
	for entry: String in _runtime_files(package.id):
		if entry not in installed:
			return "This runtime archive is missing a required file."
	if Artwork.write_local(destination.path_join("release-verified.txt"), package.sha256.to_utf8_buffer()) != OK:
		return "The studio could not record the verified runtime installation."
	return ""


static func _runtime_files(device: String) -> Array[String]:
	var required: Array[String] = ["sd-cli.exe", "stable-diffusion.dll", "ggml.dll", "ggml-base.dll"]
	if device == "vulkan":
		required.append("ggml-vulkan.dll")
	return required


static func _runtime_present(folder: String, device: String, digest: String) -> bool:
	if FileAccess.get_file_as_string(folder.path_join("release-verified.txt")) != digest:
		return false
	for file in _runtime_files(device):
		if not FileAccess.file_exists(folder.path_join(file)):
			return false
	return true


static func _remove_runtime_files(folder: String) -> bool:
	if not DirAccess.dir_exists_absolute(folder):
		return true
	if not DirAccess.get_directories_at(folder).is_empty():
		return false
	for name in DirAccess.get_files_at(folder):
		if DirAccess.remove_absolute(folder.path_join(name)) != OK:
			return false
	return DirAccess.remove_absolute(folder) == OK


static func _stamp(path: String, checksum: String) -> String:
	return checksum + ":" + str(FileAccess.get_modified_time(path))
