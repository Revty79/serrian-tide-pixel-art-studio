extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Catalog = preload("res://src/offline_catalog.gd")
const Offline = preload("res://src/offline_image_provider.gd")
const Hardware = preload("res://src/offline_hardware.gd")
const Install = preload("res://src/offline_install.gd")
const LIGHT := "Pixel art landscape, a small windmill among golden fields under a blue sky, wide clean color areas, crisp pixel edges"
const SECOND := "Pixel art illustration of a red and cream retro spaceship with wing fins flying past Saturn, deep indigo sky, colorful game artwork"

var _checks := 0
var _failures := 0
var _frames := 0
var _folder: String
var _desktop := false
var _studio: Control
var _view: Control


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	_desktop = args.has("--desktop")
	var location := _argument(args, "--output-dir")
	if location.is_empty():
		location = ProjectSettings.globalize_path("res://build")
	_folder = location.path_join("pass-4b-%s" % Crypto.new().generate_random_bytes(5).hex_encode())
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		printerr("Could not prepare Pass 4B test output.")
		quit(1)
		return
	print("Pass 4B output folder: %s" % _folder)
	_studio = Studio.instantiate()
	_studio.personal_folder = _folder.path_join("test-profile")
	_studio.preferences_path = ""
	_studio.creation_history_path = _folder.path_join("history")
	var installed_path := _argument(args, "--model-dir")
	_studio.offline_ai_path = installed_path if not installed_path.is_empty() else _folder.path_join("offline")
	root.add_child(_studio)
	await process_frame
	_view = _studio._assisted
	_studio._show_workspace("Create Artwork")
	await _preflight(installed_path.is_empty() and not args.has("--real"))
	if args.has("--runtime-download-only"):
		await _download_runtime()
	var transferred := _argument(args, "--verify-runtime-file")
	if not transferred.is_empty():
		await _verify_transferred_runtime(transferred)
	if args.has("--real"):
		await _real(args)
	_studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 4B: %d checks, %d failures. Godot tracked allocation peak: %.1f MiB." % [_checks, _failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(0 if _failures == 0 else 1)


func _preflight(temporary_only: bool) -> void:
	_check(Catalog.model_package("sd15").sha256.length() == 64 and Catalog.runtime_package("vulkan").sha256.length() == 64, "approved package checksums are pinned")
	var listing := "Vulkan0\tIntegrated Graphics\nVulkan1\tDedicated Graphics\nCPU\tProcessor\n"
	_check(Offline._choose_vulkan(listing, [{"name": "Integrated Graphics", "dedicated": 0}, {"name": "Dedicated Graphics", "dedicated": 8192}]) == "Vulkan1", "runtime selects the available card with the most dedicated memory")
	var manual := Artwork.new(Vector2i(32, 24))
	manual.mark_clean()
	_studio._install_document(manual)
	_studio._show_workspace("Create Artwork")
	await _press(_view, "AssistOfflineSetup")
	var dialog := _dialog("Offline AI")
	_check(dialog != null, "Offline AI management opens in the studio")
	await _until(func() -> bool: return not _view.offline_install.busy, 15000)
	var hardware: Dictionary = _view.offline_install.hardware
	_check(not hardware.is_empty(), "hardware probe reports system capabilities")
	if Hardware.windows_supported():
		_check(hardware.ram > 0 and hardware.storage > 0 and not hardware.cpu.is_empty(), "hardware probe includes memory, processor, and free storage")
		print("Hardware: %s · %.1f GiB RAM · %.1f GiB dedicated graphics · Vulkan driver %s" % [hardware.cpu,
			hardware.ram / float(Catalog.GIB), hardware.dedicated / float(Catalog.GIB), str(hardware.vulkan)])
	if temporary_only:
		var manager = _view.offline_install
		var invalid := _folder.path_join("invalid.safetensors")
		var fixture := "invalid fixture".to_utf8_buffer()
		Artwork.write_local(invalid, fixture)
		var wrong := {"bytes": fixture.size(), "sha256": "0".repeat(64)}
		_check("checksum" in Install._install_verified(invalid, wrong, _folder), "correct length with the wrong checksum is rejected before installation")
		manager.import_verified_package(invalid, Catalog.model_package("sd15"))
		await _until(func() -> bool: return not manager.busy, 10000)
		_check(not manager.model_ready("sd15") and "size" in manager.message, "an unverified package cannot install")
		if dialog:
			var select := dialog.find_child("OfflineChooseModel", true, false) as Button
			_check(select != null and select.disabled, "uninstalled models cannot be selected from management")
		var attempted := []
		_view.cloud.simulated_transport = func(endpoint: String, _body: PackedByteArray) -> Dictionary:
			attempted.append(endpoint)
			return {"code": HTTPRequest.RESULT_SUCCESS, "http": 500, "body": PackedByteArray()}
		_view.cloud.connect_key("offline-test-placeholder-only")
		_view.store.set_allowance(1000000)
		_view._select_offline_model("sd15")
		_view._prompt.text = LIGHT
		_view._confirm_request()
		_check(_view.active.is_empty() and "Install" in _view._status.text and _studio.document == manual, "missing offline model never falls back to online or changes the drawing")
		_check(attempted.is_empty() and _view.store.calls.is_empty(), "offline failure sends no request even with online access and an allowance configured")
		_view.cloud.disconnect_key()
		_view.cloud.simulated_transport = Callable()
	if dialog:
		dialog.confirmed.emit()
		await process_frame


func _download_runtime() -> void:
	var manager = _view.offline_install
	var cancel_after_install := func() -> void:
		if manager.runtime_ready("vulkan") and manager.message.begins_with("Starting download"):
			manager.cancel_download()
	manager.changed.connect(cancel_after_install)
	manager.install("sd15", "vulkan")
	await _until(func() -> bool: return not manager.busy, 420000)
	manager.changed.disconnect(cancel_after_install)
	_check(manager.runtime_ready("vulkan") and not manager.model_ready("sd15"), "the integrated download installs a verified Vulkan runtime and cancels the subsequent model transfer")


func _verify_transferred_runtime(transferred: String) -> void:
	var manager = _view.offline_install
	await _press(_view, "AssistOfflineSetup")
	var setup := _dialog("Offline AI")
	if setup == null:
		_check(false, "find the offline installation screen")
		return
	await _press(setup, "OfflineImport")
	var picker := setup.find_child("OfflinePackagePicker", true, false) as FileDialog
	_check(picker != null, "package transfer asks which file to install")
	if picker:
		picker.file_selected.emit(transferred)
	await _until(func() -> bool: return not manager.busy, 45000)
	_check(manager.runtime_ready("vulkan"), "transferred Vulkan package installs and verifies from the offline screen")
	await _capture("01-transferred-runtime")
	var before = _studio.document
	await _press(setup, "OfflineRemoveRuntime")
	for child in setup.get_children():
		if child is AcceptDialog and child.title.begins_with("Remove "):
			child.confirmed.emit()
			break
	await process_frame
	_check(not manager.runtime_ready("vulkan") and _studio.document == before, "confirmed removal frees processing files without removing any drawings")
	setup.confirmed.emit()
	await process_frame


func _real(args: Array) -> void:
	var id := _argument(args, "--model")
	if id.is_empty():
		id = "sd15"
	var backend := _argument(args, "--backend")
	if backend.is_empty():
		backend = "vulkan"
	var assets := _argument(args, "--install-from")
	var manager = _view.offline_install
	var test_location := _folder.path_join("renderer-work")
	if not assets.is_empty():
		if not manager.model_ready(id):
			manager.import_verified_package(assets.path_join(Catalog.MODELS[id].file), Catalog.model_package(id))
			await _until(func() -> bool: return not manager.busy, 360000)
		if not manager.runtime_ready(backend):
			if args.has("--download-runtime"):
				_check(manager.model_ready(id), "real model is already installed before runtime-only download")
				manager.install(id, backend)
			else:
				manager.import_verified_package(assets.path_join(Catalog.RUNTIMES[backend].file), Catalog.runtime_package(backend))
			await _until(func() -> bool: return not manager.busy, 420000)
	_check(manager.model_ready(id) and manager.runtime_ready(backend), "checksummed model and runtime are installed")
	if not manager.model_ready(id) or not manager.runtime_ready(backend):
		printerr(manager.message)
		return
	if args.has("--read-only-model-dir"):
		manager.selected_model = id
		manager.backend = backend
	else:
		_check(manager.choose(id, backend), "chosen model and processing option can be saved")
	_view._select_offline_model(id)
	var provider: Offline = _view.provider
	_check(provider.model_id == id and provider.ready_to_create(), "selected model is ready through the shared provider interface")
	provider.working_directory = test_location
	await _press(_view, "AssistOfflineSetup")
	var management := _dialog("Offline AI")
	await _capture("01-offline-setup")
	if management and _desktop and not args.has("--install-only"):
		var test_button := management.find_child("OfflineTestModel", true, false) as Button
		_check(test_button != null and not test_button.disabled, "installed model exposes a usable test button")
		if test_button and not test_button.disabled:
			test_button.pressed.emit()
			await _active_result()
			_check(_view.result != null and "Local test succeeded" in _view._status.text, "installation test renders a real picture through the shared preview")
	if management:
		if is_instance_valid(management) and not management.is_queued_for_deletion():
			management.confirmed.emit()
		await process_frame
	if args.has("--install-only"):
		return
	var selection_before: Artwork = _studio.document
	_view._set_mode(0)
	_view._prompt.text = LIGHT
	_view.options = {"Details to avoid": "watermark, signature, logo, frame, pixel text"}
	var first_job: Dictionary = _view._job()
	first_job.seed = 841991
	first_job.quality = 0 if backend == "cpu" else 1
	first_job.drawing_size = first_job.size
	var starting_frames := _frames
	_view._submit(first_job, provider, 0)
	_studio._show_workspace("Draw Artwork")
	await process_frame
	_check(_studio._editor.visible and not _view.active.is_empty(), "the drawing workspace remains usable during local generation")
	_studio._editor.canvas.step_zoom(1)
	_studio._show_workspace("Create Artwork")
	await _active_result()
	_check(_view.result != null and _view.result.get_size() == first_job.size, "real offline prompt generated a picture")
	if _view.result == null:
		printerr(_view._status.text)
		return
	_check(_frames > starting_frames + 2, "the studio continued to process frames while the model ran")
	_check(_view.store.calls.is_empty() and _studio.document == selection_before, "real local generation does not touch the online ledger or replace a drawing")
	print("Offline %s via %s: landscape in %.2f s, %d × %d" % [id, provider.last_device, provider.last_elapsed_ms / 1000.0, first_job.size.x, first_job.size.y])
	var first: Image = _view.result
	first.save_png(_folder.path_join("landscape.png"))
	await _capture("02-offline-landscape")
	if not args.has("--one-picture"):
		_view._prompt.text = SECOND
		var second_job: Dictionary = _view._job()
		second_job.seed = first_job.seed
		second_job.quality = first_job.quality
		second_job.drawing_size = second_job.size
		_view._submit(second_job, provider, 0)
		await _active_result()
		_check(_view.result != null and _view.result.get_data() != first.get_data(), "a different subject generated different artwork with the same seed")
		print("Offline %s via %s: spacecraft in %.2f s" % [id, provider.last_device, provider.last_elapsed_ms / 1000.0])
		_view.result.save_png(_folder.path_join("spacecraft.png"))
		await _capture("03-offline-spacecraft")
		if not args.has("--without-reference"):
			await _reference(provider, first)
	if not args.has("--one-picture"):
		var retained: Image = _view.result
		var stop_job: Dictionary = _view._job()
		_view._submit(stop_job, provider, 0)
		await _until(func() -> bool: return provider._pid >= 0, 10000)
		_view._cancel()
		await _active_result()
		_check(_view.result == retained and _studio.document == selection_before, "cancelling local processing preserves artwork and the last preview")
	_view._open_new()
	await process_frame
	var doc: Artwork = _studio.document
	_check(doc != selection_before and _studio._workspace == "Draw Artwork", "real generated artwork opens in the shared drawing editor")
	if doc == selection_before:
		return
	doc.begin_pixels()
	doc.paint_line(Vector2i.ZERO, Vector2i.ZERO, Color.MAGENTA)
	doc.finish_pixels()
	var save := _folder.path_join("offline.pixelstudio")
	_studio._save_to(save, Callable())
	var saved := Artwork.load_project(save)
	_check(saved.has("document") and saved.document.sample_color(Vector2i.ZERO).to_rgba32() == Color.MAGENTA.to_rgba32(), "manual edit persisted through project save and reopen")
	var png := doc.composite().save_png_to_buffer()
	_check(Artwork.write_local(_folder.path_join("offline-export.png"), png) == OK and Artwork.decode_png(png).get_size() == doc.dimensions, "offline result can export through the ordinary picture format")
	_check(_view.store.calls.is_empty() and not _view.cloud.ready_to_create(), "offline work finished without an OpenAI key or usage entry")
	await _capture("04-offline-drawing")
	var reference: Image = _view.prepared
	_view._convert_result()
	_check(_view.mode == 1 and _view.pictures[0] == reference and _studio.document == doc, "a generated result can start a separate local conversion without changing the drawing")


func _reference(provider: Offline, first: Image) -> void:
	_view.set_source(first, "Offline landscape")
	_view._set_mode(2)
	_view._prompt.text = "Pixel art windmill in fresh green fields at sunset, warm orange light, deep blue cloud shapes"
	_view.options["reinterpret"] = true
	var job: Dictionary = _view._job()
	job.quality = 0
	job.seed = 17752
	var history: int = _view.store.results.size()
	_view._submit(job, provider, 0)
	await _active_result()
	_check(_view.store.results.size() == history + 1 and not _view.result_job.images.is_empty(), "real reference-based whole-picture edit returns to shared history")
	print("Offline %s via %s: starting-picture edit in %.2f s" % [provider.model_id, provider.last_device, provider.last_elapsed_ms / 1000.0])
	await _capture("05-offline-reference")


func _active_result() -> void:
	await _until(func() -> bool: return _view.active.is_empty() and _view._work == null, 1200000)


func _until(check: Callable, limit_ms: int) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	var okay: bool = check.call()
	while not okay and Time.get_ticks_msec() < deadline:
		await process_frame
		_frames += 1
		okay = check.call()
	_check(okay, "background task completed within its time allowance")


func _argument(arguments: Array, flag: String) -> String:
	var at := arguments.find(flag)
	return str(arguments[at + 1]) if at >= 0 and at + 1 < arguments.size() else ""


func _dialog(heading: String) -> AcceptDialog:
	for child in _view.get_children():
		if child is AcceptDialog and child.title == heading and not child.is_queued_for_deletion():
			return child
	return null


func _press(parent: Node, name: String) -> void:
	var button := parent.find_child(name, true, false) as Button
	_check(button != null, "find " + name)
	if button == null:
		return
	if not _desktop or parent is Window:
		button.pressed.emit()
		await process_frame
		return
	await process_frame
	var at := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.pressed = down
		event.button_index = MOUSE_BUTTON_LEFT
		Input.parse_input_event(event)
		await process_frame


func _capture(caption: String) -> void:
	if _desktop:
		await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		_check(picture != null and picture.save_jpg(_folder.path_join(caption + ".jpg"), 0.92) == OK, "capture " + caption)


func _check(passed: bool, detail: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FAIL: " + detail)
